extends RefCounted

const Rules := preload("res://scripts/rules.gd")
const Store := preload("res://scripts/local_store.gd")
const Data := preload("res://data/mock_catalog.gd")
const Gear := preload("res://scripts/equipment.gd")
const Rankings := preload("res://scripts/rankings.gd")
const DUPLICATES := ["김반장", "물류왕", "몽듀"]
const BLOCKED := ["금칙어"] # QA 전용
var store := Store.new("user://mock_player.json")
var scenario := ""
var health := -1
var level := 1
var profile := {}
var receipts := {}
var query_count := 0


func bootstrap() -> Dictionary:
	if scenario in ["update", "offline", "expired"]:
		return {"error": scenario}
	var local := store.read_data()
	var saved: Variant = local.get("name", "")
	var nickname: String = saved if saved is String and Rules.valid_name(saved) else ""
	profile = _snapshot(nickname)
	var equipped: Variant = local.get("equipped_ids", [])
	if equipped is Array and Gear.valid(equipped, level):
		profile.equipped_ids = equipped
	if health < 0:
		profile.health_pct = _number(local,"health_pct",75,100)
	profile.balance_krw = _number(local,"balance_krw",1200,1200)
	if local.get("rest_day") == profile.rest_day:
		profile.rests = _number(local,"rests",0,5)
	var saved_photo: Variant = local.get("photo_id", "1A")
	if saved_photo is String and Rules.valid_photo(saved_photo, level):
		profile.photo_id = saved_photo
		profile.avatar_asset_id = _avatar_id(saved_photo)
	return {"player":profile.duplicate(true)}


func preview_threshold() -> Dictionary:
	var next := profile.duplicate(true)
	next.health_pct = 29 if next.health_pct >= 30 else 30
	return _commit(next)


func _number(local: Dictionary, field: String, fallback: int, cap: int) -> int:
	var value: Variant = local.get(field)
	return clampi(int(value),0,cap) if value is float or value is int else fallback


func register(nickname: String) -> Dictionary:
	if not Rules.valid_name(nickname):
		return {"error": "invalid"}
	if nickname in DUPLICATES:
		return {"error": "duplicate"}
	if nickname in BLOCKED:
		return {"error": "blocked"}
	if scenario == "save_failure":
		scenario = ""
		return {"error": "save"}
	var next := profile.duplicate(true) if not profile.is_empty() else _snapshot(nickname)
	next.name = nickname
	next.registered = true
	return _commit(next)


func _avatar_id(photo_id: String) -> String:
	return "profile.lv1" if photo_id == "1A" else "profile." + photo_id


func select_photo(photo_id: String) -> Dictionary:
	if not Rules.valid_photo(photo_id, profile.get("level", level)):
		return {"error": "invalid"}
	if scenario == "photo_failure":
		scenario = ""
		return {"error": "save"}
	var next := profile.duplicate(true)
	next.photo_id = photo_id
	next.avatar_asset_id = _avatar_id(photo_id)
	return _commit(next)


func _snapshot(nickname: String) -> Dictionary:
	return {
		"registered": not nickname.is_empty(), "name": nickname,
		"level":level, "rank":Data.RANKS[level - 1], "health_pct":75 if health < 0 else clampi(health, 0, 100),
		"balance_krw":1200, "equipped_ids":["G00"], "photo_id":"1A", "avatar_asset_id":"profile.lv1",
		"owned_ids": ["G00"] if scenario == "empty_gear" else Data.GEAR.keys(),
		"rests":0, "rest_day":Time.get_date_string_from_system()
	}


func _commit(next: Dictionary) -> Dictionary:
	var saved := {"name":next.name, "equipped_ids":next.equipped_ids,
			"health_pct":next.health_pct, "balance_krw":next.balance_krw,
			"rests":next.rests, "rest_day":next.rest_day,
			"photo_id":next.get("photo_id", "1A")}
	if not store.write_data(saved):
		return {"error":"save"}
	profile = next
	return {"player":profile.duplicate(true)}


func equip(id: String, replace := "") -> Dictionary:
	if not profile.owned_ids.has(id):
		return {"error":"invalid"}
	var result := Gear.change(profile.equipped_ids, profile.level, id, replace)
	if result.has("error"):
		return result
	if scenario == "gear_failure":
		scenario = ""
		return {"error":"save"}
	var next := profile.duplicate(true)
	next.equipped_ids = result.ids
	return _commit(next)


func purchase(id: String, key: String) -> Dictionary:
	if receipts.has(key):
		return receipts[key]
	var product: Dictionary = Data.PRODUCTS.get(id, {})
	if product.get("price") == null or profile.health_pct >= 100 or profile.balance_krw < product.price:
		return {"error":"unavailable"}
	if scenario == "purchase_failure":
		scenario = ""
		return {"error":"save"}
	var before: int = profile.health_pct
	var next := profile.duplicate(true)
	next.health_pct = mini(100, before + product.recovery)
	next.balance_krw -= product.price
	var saved := _commit(next)
	if saved.has("error"):
		return saved
	receipts[key] = {"product":id, "before":before, "spent":product.price, "player":saved.player}
	if scenario == "purchase_delay":
		scenario = ""
		return {"pending":true}
	return receipts[key]


func transaction(key: String) -> Dictionary:
	query_count += 1
	return receipts.get(key, {"error":"unknown"})


func rest(amount: int, outcome: String, key: String) -> Dictionary:
	if receipts.has(key):
		return receipts[key]
	refresh_rest_day()
	if outcome != "success" or amount not in [10,30] or profile.health_pct >= 100 or profile.rests >= 5:
		return {"error":"no_reward"}
	var before: int = profile.health_pct
	var next := profile.duplicate(true)
	next.health_pct = mini(100, before + amount)
	next.rests += 1
	var saved := _commit(next)
	if saved.has("error"):
		return saved
	receipts[key] = {"before":before, "player":saved.player}
	return receipts[key]


func refresh_rest_day() -> void:
	# 시연용 기기 날짜. 실제 광고 초기화 시각은 협의 후 서버 기준을 적용한다.
	var today := Time.get_date_string_from_system()
	if profile.rest_day != today:
		profile.rest_day = today
		profile.rests = 0


func ranking(weekly: bool) -> Array:
	var names := ["박스장인", "김반장", "새벽배송", "카트요정", profile.name, "오후반", "무지개", "포장달인", "강철허리", "단팥빵", "대박이", "몽듀"]
	var runs := []
	var now := int(Time.get_unix_time_from_system())
	for i in names.size():
		if scenario == "rank_empty" or (i == 4 and scenario == "unranked"):
			continue
		var entry := {"id":i, "name":names[i], "level":profile.level if i == 4 else 6 - i % 6,
				"delivered":68 - i * 4, "misses":i % 3, "ended":now, "settled":true, "reason":"normal"}
		runs.append(entry)
		var older := entry.duplicate()
		older.ended -= Rankings.WEEK
		older.delivered += (i * 9) % 19
		runs.append(older)
	return Rankings.snapshot(runs, weekly, now)
