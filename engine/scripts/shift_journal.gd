extends RefCounted
## Environment- & account-isolated durable local journal for auth, pending ops, and active shifts.
## Uses LocalStore atomic temp-write + flush + rename so cold restarts never lose submitted keys/events.

const Store := preload("res://scripts/local_store.gd")
const Dto := preload("res://scripts/api_dto.gd")

var env_tag := "local"
var auth_store: RefCounted
var _account_id := "anon"
var _ops_store: RefCounted
var _shift_store: RefCounted
var _cache_store: RefCounted


func _init(p_env_tag := "local") -> void:
	env_tag = _sanitize(p_env_tag)
	auth_store = Store.new("user://auth_%s.json" % env_tag)
	set_account("anon")


static func _sanitize(raw: String) -> String:
	var out := ""
	for ch in raw:
		if ("a" <= ch and ch <= "z") or ("A" <= ch and ch <= "Z") or ("0" <= ch and ch <= "9") or ch in ["_", "-"]:
			out += ch
		else:
			out += "_"
	return out if not out.is_empty() else "default"


func set_account(account_id: String) -> void:
	_account_id = _sanitize(account_id if not account_id.is_empty() else "anon")
	_ops_store = Store.new("user://ops_%s_%s.json" % [env_tag, _account_id])
	_shift_store = Store.new("user://shift_%s_%s.json" % [env_tag, _account_id])
	_cache_store = Store.new("user://cache_%s_%s.json" % [env_tag, _account_id])


# --- Auth & Credential (isolated per environment) ---

func get_or_create_credential() -> Dictionary:
	var data: Dictionary = auth_store.read_data()
	var cred := str(data.get("credential", ""))
	if cred.length() != 43:
		cred = Dto.guest_credential()
		data["credential"] = cred
		data["auth_key"] = Dto.uuid_v4()
		if not auth_store.write_data(data):
			return {"error": "storage"}
	if str(data.get("auth_key", "")).is_empty():
		data["auth_key"] = Dto.uuid_v4()
		auth_store.write_data(data)
	return data


func read_auth() -> Dictionary:
	return auth_store.read_data()


func save_session(access_token: String, expires_at: String, player_id := "") -> bool:
	var data: Dictionary = auth_store.read_data()
	data["access_token"] = access_token
	data["expires_at"] = expires_at
	if not player_id.is_empty():
		data["player_id"] = player_id
		set_account(player_id)
	# Clear login retry key once a session is confirmed
	data["auth_key"] = Dto.uuid_v4()
	return auth_store.write_data(data)


func clear_session_token() -> bool:
	var data: Dictionary = auth_store.read_data()
	data["access_token"] = ""
	data["expires_at"] = ""
	data["auth_key"] = Dto.uuid_v4()
	return auth_store.write_data(data)


func clear_all_for_delete() -> void:
	for s in [auth_store, _ops_store, _shift_store, _cache_store]:
		if s and FileAccess.file_exists(s.path):
			DirAccess.remove_absolute(s.path)
	set_account("anon")


# --- Pending Operations Outbox (durable before POST) ---

func read_pending_op(op_name: String) -> Dictionary:
	var all: Dictionary = _ops_store.read_data()
	var entry: Variant = all.get(op_name, {})
	return entry.duplicate(true) if entry is Dictionary else {}


func list_pending_ops() -> Dictionary:
	var all: Dictionary = _ops_store.read_data()
	all.erase("version")
	return all


func save_pending_op(op_name: String, key: String, path: String, body: Dictionary) -> bool:
	var all: Dictionary = _ops_store.read_data()
	all[op_name] = {
		"key": key,
		"path": path,
		"body": body.duplicate(true),
		"created_at": Time.get_unix_time_from_system(),
	}
	return _ops_store.write_data(all)


func clear_pending_op(op_name: String) -> bool:
	var all: Dictionary = _ops_store.read_data()
	if not all.has(op_name):
		return true
	all.erase(op_name)
	return _ops_store.write_data(all)


# --- Active Shift Journal (durable per-event & terminal request) ---

func read_shift() -> Dictionary:
	var data: Dictionary = _shift_store.read_data()
	data.erase("version")
	return data


func save_shift(state: Dictionary) -> bool:
	return _shift_store.write_data(state.duplicate(true))


func begin_shift(shift_id: String, prepare_token: String, mode: String, config: Dictionary, shift_dto: Dictionary) -> bool:
	return save_shift({
		"shift_id": shift_id,
		"prepare_token": prepare_token,
		"mode": mode,
		"status": "prepared",
		"config": config.duplicate(true),
		"shift_dto": shift_dto.duplicate(true),
		"accepted_seq": 0,
		"events": [],
		"terminal_request": {},
		"last_settled_shift_id": str(read_shift().get("last_settled_shift_id", "")),
	})


func mark_shift_active(shift_id: String, shift_dto: Dictionary, started_at: String) -> bool:
	var cur := read_shift()
	if str(cur.get("shift_id", "")) != shift_id:
		cur["shift_id"] = shift_id
	cur["status"] = "active"
	cur["started_at"] = started_at
	cur["shift_dto"] = shift_dto.duplicate(true)
	cur["accepted_seq"] = int(shift_dto.get("accepted_seq", 0))
	if not cur.has("events"):
		cur["events"] = []
	return save_shift(cur)


func append_shift_event(shift_id: String, ev: Dictionary) -> bool:
	var cur := read_shift()
	if str(cur.get("shift_id", "")) != shift_id:
		return false
	var evs: Array = cur.get("events", [])
	evs.append(ev.duplicate(true))
	cur["events"] = evs
	return save_shift(cur)


func mark_events_acked(shift_id: String, accepted_seq: int) -> bool:
	var cur := read_shift()
	if str(cur.get("shift_id", "")) != shift_id:
		return false
	cur["accepted_seq"] = maxi(int(cur.get("accepted_seq", 0)), accepted_seq)
	var kept: Array = []
	for ev: Variant in cur.get("events", []):
		if ev is Dictionary and int(ev.get("seq", 0)) > int(cur["accepted_seq"]):
			kept.append(ev)
	cur["events"] = kept
	return save_shift(cur)


func save_terminal_request(shift_id: String, req_type: String, key: String, body: Dictionary) -> bool:
	var cur := read_shift()
	cur["shift_id"] = shift_id
	cur["status"] = "settling" if req_type == "finish" else "giving_up"
	cur["terminal_request"] = {
		"type": req_type,
		"key": key,
		"body": body.duplicate(true),
	}
	return save_shift(cur)


func mark_shift_settled(shift_id: String) -> bool:
	return save_shift({
		"shift_id": "",
		"status": "",
		"events": [],
		"terminal_request": {},
		"last_settled_shift_id": shift_id,
	})


func clear_active_shift() -> bool:
	var last_id := str(read_shift().get("last_settled_shift_id", ""))
	return save_shift({
		"shift_id": "",
		"status": "",
		"events": [],
		"terminal_request": {},
		"last_settled_shift_id": last_id,
	})


# --- Player Snapshot Cache ---

func save_player_cache(player: Dictionary) -> bool:
	return _cache_store.write_data({"player": player.duplicate(true)})


func read_player_cache() -> Dictionary:
	var data: Dictionary = _cache_store.read_data()
	var p: Variant = data.get("player", {})
	return p.duplicate(true) if p is Dictionary else {}
