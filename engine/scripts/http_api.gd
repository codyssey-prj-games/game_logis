extends Node
## Real Cloudflare Workers + D1 HTTP API client implementing API_CONTRACT.md & ENGINE_INTEGRATION.md.
## Supports local Worker (http://127.0.0.1:8787) and remote trial Worker (https://logis-api-trial.smong2.workers.dev).

const Dto := preload("res://scripts/api_dto.gd")
const Journal := preload("res://scripts/shift_journal.gd")
const Rules := preload("res://scripts/rules.gd")

const LOCAL_BASE_URL := "http://127.0.0.1:8787"
const REMOTE_BASE_URL := "https://logis-api-trial.smong2.workers.dev"
const REQUEST_TIMEOUT_SEC := 12.0
const MAX_RETRY_ATTEMPTS := 3
const MAX_EVENT_BATCH := 48

var env_mode := "local" # "local" | "remote"
var base_url := LOCAL_BASE_URL
var invite_key := "" # Runtime-only; never persisted or logged.
var platform := "android"
var app_build := 1
var scenario := "" # Compatibility stub for Mock-only test code.

var journal: RefCounted
var profile: Dictionary = {}
var features: Dictionary = {}
var last_lobby: Dictionary = {}
var last_pantry: Dictionary = {}
var last_locker: Dictionary = {}
var last_briefing: Dictionary = {}
var _checkpoint_busy := false
var _checkpoint_queued := false
var _last_shift_mode := "integrated"


func is_remote() -> bool:
	return true


func configure(p_env_mode := "local", p_base_url := "", p_invite := "", p_platform := "android", p_build := 1) -> void:
	env_mode = "remote" if p_env_mode == "remote" else "local"
	if not p_base_url.is_empty():
		base_url = p_base_url.trim_suffix("/")
	else:
		base_url = REMOTE_BASE_URL if env_mode == "remote" else LOCAL_BASE_URL
	invite_key = p_invite
	platform = p_platform
	app_build = maxi(1, p_build)
	journal = Journal.new(env_mode)
	var auth_data: Dictionary = journal.read_auth()
	var saved_pid := str(auth_data.get("player_id", ""))
	if not saved_pid.is_empty():
		journal.set_account(saved_pid)
	var cached: Dictionary = journal.read_player_cache()
	if not cached.is_empty():
		profile = Dto.normalize_player(cached)


func _ensure_journal() -> void:
	if journal == null:
		configure(env_mode, base_url, invite_key, platform, app_build)


func _access_token() -> String:
	_ensure_journal()
	return str(journal.read_auth().get("access_token", ""))


func _apply_player_from(data: Dictionary, force := false) -> Dictionary:
	if not data.has("player") or not (data.player is Dictionary):
		return profile
	var next := Dto.normalize_player(data.player, profile)
	if not force and not profile.is_empty() and profile.has("id") and next.has("id"):
		if str(profile.id) == str(next.id) and profile.has("revision") and next.has("revision"):
			if int(next.revision) < int(profile.revision):
				return profile
	profile = next
	if not str(profile.get("id", "")).is_empty():
		journal.set_account(str(profile.id))
	journal.save_player_cache(profile)
	return profile


func _current_revision() -> int:
	return int(profile.get("revision", 0))


# --- Low-level HTTP transport (per-request HTTPRequest, timeout, 401 re-auth, 429/503 backoff) ---

func _raw_request(method: int, path: String, body_dict: Variant = null, opts: Dictionary = {}) -> Dictionary:
	_ensure_journal()
	var url := base_url + path
	var headers := PackedStringArray(["Accept: application/json"])
	var use_auth := bool(opts.get("auth", true))
	var token := _access_token()
	if use_auth and not token.is_empty():
		headers.append("Authorization: Bearer " + token)
	var body_str := ""
	if method == HTTPClient.METHOD_POST:
		headers.append("Content-Type: application/json")
		var idem := str(opts.get("idempotency_key", ""))
		if idem.is_empty():
			idem = Dto.uuid_v4()
		headers.append("Idempotency-Key: " + idem)
		body_str = JSON.stringify(body_dict if body_dict != null else {})

	var req := HTTPRequest.new()
	req.timeout = float(opts.get("timeout", REQUEST_TIMEOUT_SEC))
	add_child(req)
	var err := req.request(url, headers, method, body_str)
	if err != OK:
		req.queue_free()
		return {"ok": false, "status": 0, "code": "NETWORK_ERROR", "message": Dto.error_message("NETWORK_ERROR"), "retryable": true, "ambiguous": true}
	var raw: Array = await req.request_completed
	req.queue_free()

	var result_code: int = int(raw[0])
	var http_status: int = int(raw[1])
	var resp_bytes: PackedByteArray = raw[3]
	if result_code != HTTPRequest.RESULT_SUCCESS:
		var code := "TIMEOUT" if result_code == HTTPRequest.RESULT_TIMEOUT else "NETWORK_ERROR"
		return {"ok": false, "status": 0, "code": code, "message": Dto.error_message(code), "retryable": true, "ambiguous": true}

	var resp_text := resp_bytes.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(resp_text) if not resp_text.is_empty() else null
	if not (parsed is Dictionary):
		var retryable := (http_status == 0 or http_status == 429 or http_status >= 500)
		var code := "TEMPORARY_UNAVAILABLE" if retryable else "INVALID_RESPONSE"
		return {"ok": false, "status": http_status, "code": code, "message": Dto.error_message(code), "retryable": retryable, "ambiguous": retryable}

	var doc: Dictionary = parsed
	if http_status >= 200 and http_status < 300 and doc.has("data"):
		var data: Variant = doc.data
		if data is Dictionary:
			_apply_player_from(data)
		return {"ok": true, "status": http_status, "data": data, "server_time": str(doc.get("server_time", ""))}

	var err_obj: Dictionary = doc.get("error", {}) if doc.get("error") is Dictionary else {}
	var err_code := str(err_obj.get("code", "UPDATE_REQUIRED" if http_status == 426 else ("RATE_LIMITED" if http_status == 429 else "UNKNOWN_ERROR")))
	var err_msg := str(err_obj.get("message", ""))
	var is_retryable := bool(err_obj.get("retryable", http_status in [429, 502, 503, 504]))
	return {
		"ok": false,
		"status": http_status,
		"code": err_code,
		"message": Dto.error_message(err_code, err_msg),
		"retryable": is_retryable,
		"ambiguous": http_status in [0, 502, 503, 504],
	}


func _call_api(method: int, path: String, body_dict: Variant = null, opts: Dictionary = {}) -> Dictionary:
	var idem := str(opts.get("idempotency_key", ""))
	if method == HTTPClient.METHOD_POST and idem.is_empty():
		idem = Dto.uuid_v4()
	var req_opts := opts.duplicate(true)
	if method == HTTPClient.METHOD_POST:
		req_opts["idempotency_key"] = idem

	var max_attempts := int(opts.get("max_attempts", MAX_RETRY_ATTEMPTS))
	var allow_reauth := bool(opts.get("auth", true)) and not bool(opts.get("no_reauth", false))
	var reauthed := false
	var last_resp: Dictionary = {}

	for attempt: int in max_attempts:
		last_resp = await _raw_request(method, path, body_dict, req_opts)
		if bool(last_resp.get("ok", false)):
			return last_resp
		var status := int(last_resp.get("status", 0))
		var code := str(last_resp.get("code", ""))
		if status == 401 and code == "AUTH_REQUIRED" and allow_reauth and not reauthed:
			reauthed = true
			var auth_res := await ensure_guest_session_async(true)
			if auth_res.has("error"):
				return last_resp
			continue
		if (status in [0, 429, 502, 503, 504]) and attempt < max_attempts - 1:
			var delay := 0.4 * pow(2.0, float(attempt))
			if is_inside_tree():
				await get_tree().create_timer(delay).timeout
			continue
		break
	return last_resp


func _post_durable(op_name: String, path: String, body: Dictionary, explicit_key := "") -> Dictionary:
	_ensure_journal()
	var existing: Dictionary = journal.read_pending_op(op_name)
	var key := explicit_key
	var send_body := body.duplicate(true)
	if not existing.is_empty() and str(existing.get("path", "")) == path and explicit_key.is_empty():
		key = str(existing.get("key", ""))
		if existing.get("body") is Dictionary:
			send_body = existing.body.duplicate(true)
	if key.is_empty():
		key = Dto.uuid_v4()
	if not journal.save_pending_op(op_name, key, path, send_body):
		return {"ok": false, "status": 0, "code": "STORAGE_ERROR", "message": "기기 저장 공간에 기록하지 못했어요.", "retryable": false}

	var resp := await _call_api(HTTPClient.METHOD_POST, path, send_body, {"idempotency_key": key})
	if bool(resp.get("ok", false)):
		journal.clear_pending_op(op_name)
		resp["idempotency_key"] = key
		return resp
	if bool(resp.get("ambiguous", false)):
		# Check operation receipt before assuming failure
		var op_check := await _call_api(HTTPClient.METHOD_GET, "/v1/operations/" + key, null, {"max_attempts": 2})
		if bool(op_check.get("ok", false)) and op_check.data is Dictionary and str(op_check.data.get("status", "")) == "succeeded":
			var op_resp: Variant = op_check.data.get("response", {})
			if op_resp is Dictionary:
				_apply_player_from(op_resp)
			journal.clear_pending_op(op_name)
			return {"ok": true, "status": 200, "data": op_resp, "idempotency_key": key}
		# Keep pending_op in journal so a retry resends the exact same key & body
		resp["pending"] = true
		resp["idempotency_key"] = key
		return resp
	# Permanent 4xx rejection: clear outbox so next user action gets a fresh UUID
	journal.clear_pending_op(op_name)
	return resp


# --- Auth & Bootstrap ---

func health_async() -> Dictionary:
	var resp := await _call_api(HTTPClient.METHOD_GET, "/health", null, {"auth": false, "max_attempts": 1})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "NETWORK_ERROR")), "message": str(resp.get("message", ""))}
	return resp.data if resp.data is Dictionary else {}


func ensure_guest_session_async(force_new := false) -> Dictionary:
	_ensure_journal()
	if not force_new and not _access_token().is_empty():
		return {"ok": true}
	var auth_rec: Dictionary = journal.get_or_create_credential()
	if auth_rec.has("error"):
		return {"error": "STORAGE_ERROR", "message": "기기 인증 정보를 저장하지 못했어요."}
	var body := {
		"provider": "guest",
		"credential": str(auth_rec.credential),
		"platform": platform,
	}
	if not invite_key.is_empty():
		body["invite"] = invite_key
	var key := Dto.uuid_v4() if force_new else str(auth_rec.get("auth_key", Dto.uuid_v4()))
	var resp := await _call_api(HTTPClient.METHOD_POST, "/v1/auth/session", body, {
		"auth": false, "no_reauth": true, "idempotency_key": key,
	})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "AUTH_REQUIRED")), "message": str(resp.get("message", "")), "status": int(resp.get("status", 0))}
	var data: Dictionary = resp.data
	var sess: Dictionary = data.get("session", {})
	var pid := str(data.get("player", {}).get("id", "")) if data.get("player") is Dictionary else ""
	journal.save_session(str(sess.get("access_token", "")), str(sess.get("expires_at", "")), pid)
	_apply_player_from(data, true)
	return {
		"player": profile.duplicate(true),
		"registration_required": bool(data.get("registration_required", false)),
	}


func bootstrap_async() -> Dictionary:
	_ensure_journal()
	var path := "/v1/bootstrap?platform=%s&build=%d" % [platform.uri_encode(), app_build]
	var resp := await _call_api(HTTPClient.METHOD_GET, path, null, {"auth": not _access_token().is_empty(), "no_reauth": true})
	if not bool(resp.get("ok", false)):
		var code := str(resp.get("code", "NETWORK_ERROR"))
		return {"error": "update" if code == "UPDATE_REQUIRED" else code, "message": str(resp.get("message", ""))}
	var data: Dictionary = resp.data
	var app_info: Dictionary = data.get("app", {})
	if bool(app_info.get("update_required", false)):
		return {"error": "update", "store_url": str(app_info.get("store_url", "")), "message": Dto.error_message("UPDATE_REQUIRED")}
	features = Dto.normalize_features(data.get("features", {}))
	AppState.features = features.duplicate(true)
	var sess_ok := bool(data.get("session", {}).get("authenticated", false))
	if not sess_ok:
		var auth_res := await ensure_guest_session_async(false)
		if auth_res.has("error"):
			return auth_res
		# Re-fetch bootstrap authenticated so active_shift & links match this account
		var resp2 := await _call_api(HTTPClient.METHOD_GET, path, null, {"auth": true})
		if bool(resp2.get("ok", false)) and resp2.data is Dictionary:
			data = resp2.data
			features = Dto.normalize_features(data.get("features", {}))
			AppState.features = features.duplicate(true)
	_apply_player_from(data, true)
	return {
		"player": profile.duplicate(true),
		"features": features.duplicate(true),
		"active_shift": data.get("active_shift", null),
		"rule_version": str(data.get("rule_version", "")),
		"catalog_version": str(data.get("catalog_version", "")),
	}


# --- Account & Profile ---

func register_async(nickname: String, is_rename := false) -> Dictionary:
	if is_rename or bool(profile.get("registered", false)):
		var resp := await _post_durable("profile_name", "/v1/players/profile", {
			"revision": _current_revision(),
			"name": nickname,
		})
		if not bool(resp.get("ok", false)):
			return {"error": str(resp.get("code", "save")), "message": str(resp.get("message", ""))}
		return {"player": profile.duplicate(true)}
	var resp := await _post_durable("register", "/v1/players/register", {"name": nickname})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "save")), "message": str(resp.get("message", ""))}
	return {"player": profile.duplicate(true)}


func select_photo_async(photo_id: String) -> Dictionary:
	var resp := await _post_durable("profile_photo", "/v1/players/profile", {
		"revision": _current_revision(),
		"photo_id": photo_id,
	})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "save")), "message": str(resp.get("message", ""))}
	return {"player": profile.duplicate(true)}


func link_google_async(id_token: String) -> Dictionary:
	var resp := await _post_durable("link_google", "/v1/auth/link", {"provider": "google", "id_token": id_token})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "google_failed")), "message": str(resp.get("message", ""))}
	profile["google_linked"] = true
	return {"linked": true, "player": profile.duplicate(true)}


func restore_google_async(id_token: String) -> Dictionary:
	var resp := await _call_api(HTTPClient.METHOD_POST, "/v1/auth/session", {
		"provider": "google", "id_token": id_token,
	}, {"auth": false, "no_reauth": true})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "ACCOUNT_NOT_LINKED")), "message": str(resp.get("message", ""))}
	var data: Dictionary = resp.data
	var sess: Dictionary = data.get("session", {})
	var pid := str(data.get("player", {}).get("id", "")) if data.get("player") is Dictionary else ""
	journal.save_session(str(sess.get("access_token", "")), str(sess.get("expires_at", "")), pid)
	_apply_player_from(data, true)
	profile["google_linked"] = true
	return {"player": profile.duplicate(true), "registration_required": bool(data.get("registration_required", false))}


func delete_account_async(confirm: String) -> Dictionary:
	var resp := await _post_durable("delete_account", "/v1/players/delete", {
		"revision": _current_revision(),
		"confirm": confirm,
	})
	if bool(resp.get("ok", false)) or str(resp.get("code", "")) == "AUTH_REQUIRED":
		journal.clear_all_for_delete()
		profile = {}
		return {"deleted": true, "player": {}}
	return {"error": str(resp.get("code", "save")), "message": str(resp.get("message", ""))}


# --- Screen GETs & Writes ---

func fetch_lobby_async() -> Dictionary:
	var resp := await _call_api(HTTPClient.METHOD_GET, "/v1/lobby")
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "NETWORK_ERROR")), "message": str(resp.get("message", ""))}
	last_lobby = resp.data.duplicate(true)
	return last_lobby


func fetch_badge_async() -> Dictionary:
	var resp := await _call_api(HTTPClient.METHOD_GET, "/v1/badge")
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "NETWORK_ERROR")), "message": str(resp.get("message", ""))}
	return resp.data


func fetch_locker_async() -> Dictionary:
	var resp := await _call_api(HTTPClient.METHOD_GET, "/v1/locker")
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "NETWORK_ERROR")), "message": str(resp.get("message", ""))}
	last_locker = Dto.normalize_locker(resp.data)
	return last_locker


func buy_gear_async(item_id: String) -> Dictionary:
	var resp := await _post_durable("buy_gear_" + item_id, "/v1/gear/purchases", {
		"revision": _current_revision(),
		"item_id": item_id,
	})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "save")), "message": str(resp.get("message", "")), "pending": bool(resp.get("pending", false))}
	return {
		"id": item_id,
		"spent": int(resp.data.get("spent_krw", 0)),
		"player": profile.duplicate(true),
	}


func equip_async(equipped_ids: Array) -> Dictionary:
	var resp := await _post_durable("equip", "/v1/gear/equipment", {
		"revision": _current_revision(),
		"equipped_ids": equipped_ids,
	})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "save")), "message": str(resp.get("message", ""))}
	return {"player": profile.duplicate(true), "effects": resp.data.get("effects", {})}


func fetch_briefing_async() -> Dictionary:
	var resp := await _call_api(HTTPClient.METHOD_GET, "/v1/briefing")
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "NETWORK_ERROR")), "message": str(resp.get("message", ""))}
	last_briefing = resp.data.duplicate(true)
	return last_briefing


func fetch_pantry_async() -> Dictionary:
	var resp := await _call_api(HTTPClient.METHOD_GET, "/v1/pantry")
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "NETWORK_ERROR")), "message": str(resp.get("message", ""))}
	last_pantry = Dto.normalize_pantry(resp.data)
	return last_pantry


func water_state() -> Dictionary:
	if last_pantry.has("water") and last_pantry.water is Dictionary:
		return last_pantry.water
	return {"remaining": 3, "max_count": 3, "next_gain_pct": 10.0, "emergency_available": false}


func refresh_rest_day() -> void:
	pass # Server KST midnight resets rest/water counts.


func purchase_snack_async(product_id: String, key := "") -> Dictionary:
	var resp := await _post_durable("pantry_" + product_id, "/v1/pantry/purchases", {
		"revision": _current_revision(),
		"product_id": product_id,
	}, key)
	if not bool(resp.get("ok", false)):
		if bool(resp.get("pending", false)):
			return {"pending": true, "key": str(resp.get("idempotency_key", key))}
		return {"error": str(resp.get("code", "save")), "message": str(resp.get("message", ""))}
	var d: Dictionary = resp.data
	var before_u := int(d.get("before_hp_u", 0))
	var after_u := int(d.get("after_hp_u", profile.get("health_u", 0)))
	return {
		"product": product_id,
		"before": Rules.hp_display_pct(before_u),
		"before_hp_u": before_u,
		"after": Rules.hp_display_pct(after_u),
		"after_hp_u": after_u,
		"spent": int(d.get("spent_krw", 0)),
		"alcohol": bool(d.get("alcohol", false)),
		"emergency": bool(d.get("emergency", false)),
		"water_remaining": d.get("water_remaining", null),
		"player": profile.duplicate(true),
	}


func query_operation_async(key: String) -> Dictionary:
	var resp := await _call_api(HTTPClient.METHOD_GET, "/v1/operations/" + key, null, {"max_attempts": 2})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "OPERATION_NOT_FOUND")), "message": str(resp.get("message", ""))}
	var d: Dictionary = resp.data
	if str(d.get("status", "")) == "succeeded" and d.get("response") is Dictionary:
		_apply_player_from(d.response)
		return d.response
	return {"pending": true, "status": str(d.get("status", "pending"))}


func request_rest_ad_async(reward_hp_u: int) -> Dictionary:
	var resp := await _post_durable("rest_req", "/v1/rest/requests", {
		"revision": _current_revision(),
		"selected_reward_hp_u": reward_hp_u,
	})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "AD_NOT_CONFIGURED")), "message": str(resp.get("message", ""))}
	return resp.data


func claim_ad_async(claim_id: String, provider_verification := "", max_poll := 4) -> Dictionary:
	var key := Dto.uuid_v4()
	var body := {"claim_id": claim_id}
	if not provider_verification.is_empty():
		body["provider_verification"] = provider_verification
	var delays := [1.0, 2.0, 4.0]
	for attempt: int in max_poll:
		var resp := await _call_api(HTTPClient.METHOD_POST, "/v1/ads/claim", body, {"idempotency_key": key, "max_attempts": 1})
		if bool(resp.get("ok", false)):
			var d: Dictionary = resp.data
			return {
				"kind": str(d.get("kind", "")),
				"before": Rules.hp_display_pct(int(d.get("before_hp_u", 0))),
				"after": Rules.hp_display_pct(int(d.get("after_hp_u", profile.get("health_u", 0)))),
				"reward_krw": int(d.get("reward_krw", 0)),
				"remaining": int(d.get("remaining", 0)),
				"player": profile.duplicate(true),
			}
		var code := str(resp.get("code", ""))
		if code == "AD_PENDING" and attempt < delays.size() and is_inside_tree():
			await get_tree().create_timer(delays[attempt]).timeout
			continue
		return {"error": code, "message": str(resp.get("message", ""))}
	return {"error": "AD_PENDING", "message": Dto.error_message("AD_PENDING")}


func rest_async(amount_pct: int, outcome: String, _key := "") -> Dictionary:
	if outcome != "success":
		return {"error": "no_reward"}
	var req_res := await request_rest_ad_async(amount_pct * 10000)
	if req_res.has("error"):
		return req_res
	var cid := str(req_res.get("claim_id", ""))
	var pv := "local-test-only" if bool(features.get("test_ads", false)) else ""
	return await claim_ad_async(cid, pv)


func fetch_rankings_async(category: String, weekly: bool, cursor := "") -> Dictionary:
	var period := "all" if category == "collection" else ("weekly" if weekly else "all")
	var path := "/v1/rankings?category=%s&period=%s" % [category.uri_encode(), period]
	if not cursor.is_empty():
		path += "&cursor=" + cursor.uri_encode()
	var resp := await _call_api(HTTPClient.METHOD_GET, path)
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "NETWORK_ERROR")), "message": str(resp.get("message", ""))}
	return Dto.normalize_rankings(resp.data, category)


func fetch_growth_async() -> Dictionary:
	var resp := await _call_api(HTTPClient.METHOD_GET, "/v1/growth")
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "NETWORK_ERROR")), "message": str(resp.get("message", ""))}
	return Dto.normalize_growth(resp.data)


# --- Shift Lifecycle & Durable Journal ---

func shift_prepare_async(offer_id: String) -> Dictionary:
	var resp := await _post_durable("shift_prepare", "/v1/shifts/prepare", {
		"offer_id": offer_id,
		"revision": _current_revision(),
	})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "SHIFT_LOCKED")), "message": str(resp.get("message", ""))}
	var d: Dictionary = resp.data
	var sid := str(d.get("shift_id", ""))
	var ptok := str(d.get("prepare_token", sid))
	var s_dto: Dictionary = d.get("shift", {})
	var cfg: Dictionary = d.get("config", {})
	_last_shift_mode = str(s_dto.get("mode", cfg.get("mode", "integrated")))
	journal.begin_shift(sid, ptok, _last_shift_mode, cfg, s_dto)
	return {
		"shift_id": sid,
		"prepare_token": ptok,
		"config": cfg,
		"shift": s_dto,
		"player": profile.duplicate(true),
	}


func shift_start_async(shift_id: String, prepare_token: String) -> Dictionary:
	var resp := await _post_durable("shift_start_" + shift_id, "/v1/shifts/%s/start" % shift_id, {
		"prepare_token": prepare_token,
		"revision": _current_revision(),
	})
	if not bool(resp.get("ok", false)):
		return {"error": str(resp.get("code", "SHIFT_STATE")), "message": str(resp.get("message", ""))}
	var d: Dictionary = resp.data
	var s_dto: Dictionary = d.get("shift", {})
	var started_at := str(d.get("started_at", ""))
	_last_shift_mode = str(s_dto.get("mode", _last_shift_mode))
	journal.mark_shift_active(shift_id, s_dto, started_at)
	return {
		"status": str(d.get("status", "active")),
		"started_at": started_at,
		"shift": s_dto,
		"checkpoint": d.get("checkpoint", s_dto.get("checkpoint", {})),
		"player": profile.duplicate(true),
	}


func shift_cancel_async(shift_id: String) -> Dictionary:
	var resp := await _post_durable("shift_cancel_" + shift_id, "/v1/shifts/%s/cancel" % shift_id, {"reason": "cancel"})
	if bool(resp.get("ok", false)):
		journal.clear_active_shift()
		return {"status": "cancelled", "player": profile.duplicate(true)}
	return {"error": str(resp.get("code", "SHIFT_STATE")), "message": str(resp.get("message", ""))}


func record_shift_event(shift_id: String, ev: Dictionary) -> void:
	_ensure_journal()
	journal.append_shift_event(shift_id, ev)


func flush_shift_checkpoints(shift_id: String, client_cp := {}) -> void:
	if _checkpoint_busy:
		_checkpoint_queued = true
		return
	_flush_checkpoints_async(shift_id, client_cp)


func _flush_checkpoints_async(shift_id: String, client_cp := {}) -> Dictionary:
	_ensure_journal()
	if _checkpoint_busy:
		return {"ok": true}
	_checkpoint_busy = true
	var last_res := {"ok": true}
	while true:
		_checkpoint_queued = false
		var cur: Dictionary = journal.read_shift()
		if str(cur.get("shift_id", "")) != shift_id:
			break
		var accepted := int(cur.get("accepted_seq", 0))
		var pending_evs: Array = []
		for ev: Variant in cur.get("events", []):
			if ev is Dictionary and int(ev.get("seq", 0)) > accepted:
				pending_evs.append(ev)
		if pending_evs.is_empty():
			break
		var batch: Array = pending_evs.slice(0, mini(MAX_EVENT_BATCH, pending_evs.size()))
		var body := {"from_seq": accepted, "events": batch}
		if not client_cp.is_empty():
			body["client_checkpoint"] = client_cp
		var resp := await _call_api(HTTPClient.METHOD_POST, "/v1/shifts/%s/checkpoints" % shift_id, body, {"max_attempts": 2})
		last_res = resp
		if bool(resp.get("ok", false)) and resp.data is Dictionary:
			var new_ack := int(resp.data.get("accepted_seq", accepted))
			journal.mark_events_acked(shift_id, new_ack)
			if pending_evs.size() > batch.size() or _checkpoint_queued:
				continue
			break
		if str(resp.get("code", "")) == "SEQ_CONFLICT":
			# Rebase accepted_seq from server shift snapshot
			var s_res := await _call_api(HTTPClient.METHOD_GET, "/v1/shifts/" + shift_id, null, {"max_attempts": 1})
			if bool(s_res.get("ok", false)) and s_res.data is Dictionary and s_res.data.get("shift") is Dictionary:
				journal.mark_events_acked(shift_id, int(s_res.data.shift.get("accepted_seq", accepted)))
				continue
		break
	_checkpoint_busy = false
	return last_res


func settle_shift_async(summary: Dictionary) -> Dictionary:
	_ensure_journal()
	var shift_id := str(summary.get("shift_id", ""))
	var mode_str := str(summary.get("mode", _last_shift_mode))
	var gave_up := bool(summary.get("gave_up", false))
	var eng_reason := str(summary.get("reason", "give_up" if gave_up else "time_up"))
	if shift_id.is_empty():
		return {"error": "SHIFT_NOT_FOUND", "settled": false, "pending": true, "player": profile.duplicate(true)}

	# Sync any events provided in summary that might not yet be in journal
	var cur: Dictionary = journal.read_shift()
	var accepted := int(cur.get("accepted_seq", 0))
	var all_evs: Array = cur.get("events", [])
	if all_evs.is_empty() and summary.get("events") is Array:
		all_evs = summary.events.duplicate(true)

	var remaining: Array = []
	for ev: Variant in all_evs:
		if ev is Dictionary and int(ev.get("seq", 0)) > accepted:
			remaining.append(ev)

	# Drain excess events beyond MAX_EVENT_BATCH before final finish/abandon
	while remaining.size() > MAX_EVENT_BATCH:
		var chunk: Array = remaining.slice(0, MAX_EVENT_BATCH)
		var ck := await _call_api(HTTPClient.METHOD_POST, "/v1/shifts/%s/checkpoints" % shift_id, {
			"from_seq": accepted, "events": chunk,
		})
		if not bool(ck.get("ok", false)):
			# Persist finish intent so pending recovery can retry cleanly
			break
		accepted = int(ck.data.get("accepted_seq", accepted + chunk.size()))
		journal.mark_events_acked(shift_id, accepted)
		remaining = remaining.slice(MAX_EVENT_BATCH)

	var final_events: Array = remaining.slice(0, mini(MAX_EVENT_BATCH, remaining.size()))
	var term_key := Dto.uuid_v4()
	if gave_up:
		var ab_body := {
			"from_seq": accepted,
			"events": final_events,
			"reason": "gave_up",
		}
		journal.save_terminal_request(shift_id, "abandon", term_key, ab_body)
		var ab_resp := await _call_api(HTTPClient.METHOD_POST, "/v1/shifts/%s/abandon" % shift_id, ab_body, {"idempotency_key": term_key})
		if bool(ab_resp.get("ok", false)):
			journal.clear_active_shift()
			return {
				"shift_id": shift_id, "mode": mode_str, "settled": true, "gave_up": true,
				"reason": "give_up", "reason_text": "근무 포기",
				"delivered": 0, "target": int(summary.get("target", 20)),
				"before_balance": int(profile.get("balance_krw", 0)),
				"after_balance": int(profile.get("balance_krw", 0)),
				"end_health_pct": int(profile.get("health_pct", 0)),
				"wage": {"goal_reached": false, "total": 0},
				"player": profile.duplicate(true),
			}
		if str(ab_resp.get("code", "")) != "FINISH_REQUIRED":
			return {"shift_id": shift_id, "mode": mode_str, "settled": false, "pending": true, "error": str(ab_resp.get("code", "NETWORK_ERROR")), "player": profile.duplicate(true)}
		# Server already confirmed terminal_reason -> inspect shift snapshot and finish cleanly!
		var s_snap := await _call_api(HTTPClient.METHOD_GET, "/v1/shifts/" + shift_id, null, {"max_attempts": 2})
		var srv_fin_reason := "exhausted"
		var srv_elapsed := int(summary.get("elapsed_ms", 0))
		if bool(s_snap.get("ok", false)) and s_snap.data is Dictionary and s_snap.data.get("shift") is Dictionary:
			var s_dto: Dictionary = s_snap.data.shift
			accepted = int(s_dto.get("accepted_seq", accepted))
			var cp: Dictionary = s_dto.get("checkpoint", {}) if s_dto.get("checkpoint") is Dictionary else {}
			if cp.get("terminal_reason") != null and not str(cp.terminal_reason).is_empty():
				srv_fin_reason = str(cp.terminal_reason)
			srv_elapsed = int(cp.get("elapsed_ms", srv_elapsed))
		var fin_key := Dto.uuid_v4()
		var fin_fb_body := {
			"from_seq": accepted,
			"events": [],
			"end_reason": srv_fin_reason,
			"client_metrics": {"elapsed_ms": srv_elapsed},
		}
		journal.save_terminal_request(shift_id, "finish", fin_key, fin_fb_body)
		var fin_fb_resp := await _call_api(HTTPClient.METHOD_POST, "/v1/shifts/%s/finish" % shift_id, fin_fb_body, {"idempotency_key": fin_key})
		if bool(fin_fb_resp.get("ok", false)) and fin_fb_resp.data is Dictionary:
			journal.mark_shift_settled(shift_id)
			return Dto.normalize_result(fin_fb_resp.data, mode_str)
		return {
			"shift_id": shift_id, "mode": mode_str, "settled": false, "pending": true,
			"error": str(fin_fb_resp.get("code", "NETWORK_ERROR")),
			"before_balance": int(profile.get("balance_krw", 0)),
			"player": profile.duplicate(true),
		}

	var srv_reason := Dto.to_server_end_reason(eng_reason)
	var elapsed_ms := int(summary.get("total_time_ms", summary.get("elapsed_ms", 30000))) if srv_reason == "time_limit" else int(summary.get("elapsed_ms", 0))
	var fin_body := {
		"from_seq": accepted,
		"events": final_events,
		"end_reason": srv_reason,
		"client_metrics": {"elapsed_ms": elapsed_ms},
	}
	journal.save_terminal_request(shift_id, "finish", term_key, fin_body)
	var fin_resp := await _call_api(HTTPClient.METHOD_POST, "/v1/shifts/%s/finish" % shift_id, fin_body, {"idempotency_key": term_key})
	if bool(fin_resp.get("ok", false)) and fin_resp.data is Dictionary:
		journal.mark_shift_settled(shift_id)
		return Dto.normalize_result(fin_resp.data, mode_str)
	return {
		"shift_id": shift_id,
		"mode": mode_str,
		"settled": false,
		"pending": true,
		"error": str(fin_resp.get("code", "NETWORK_ERROR")),
		"before_balance": int(profile.get("balance_krw", 0)),
		"player": profile.duplicate(true),
	}


func has_pending_settlement() -> bool:
	_ensure_journal()
	var cur: Dictionary = journal.read_shift()
	var tr: Variant = cur.get("terminal_request", {})
	if tr is Dictionary and not tr.is_empty():
		return true
	var st := str(cur.get("status", ""))
	return st in ["settling", "giving_up"]


func resolve_pending_settlement_async() -> Dictionary:
	_ensure_journal()
	var cur: Dictionary = journal.read_shift()
	var sid := str(cur.get("shift_id", ""))
	var mode_str := str(cur.get("mode", _last_shift_mode))
	var tr: Variant = cur.get("terminal_request", {})
	if sid.is_empty():
		return {"error": "none"}
	# First check if server already settled it
	var r_get := await _call_api(HTTPClient.METHOD_GET, "/v1/shifts/%s/result" % sid, null, {"max_attempts": 2})
	if bool(r_get.get("ok", false)) and r_get.data is Dictionary and str(r_get.data.get("status", "")) == "settled":
		journal.mark_shift_settled(sid)
		return Dto.normalize_result(r_get.data, mode_str)
	if tr is Dictionary and not tr.is_empty():
		var rtype := str(tr.get("type", "finish"))
		var key := str(tr.get("key", Dto.uuid_v4()))
		var body: Dictionary = tr.get("body", {})
		var path := "/v1/shifts/%s/%s" % [sid, rtype]
		var resp := await _call_api(HTTPClient.METHOD_POST, path, body, {"idempotency_key": key})
		if bool(resp.get("ok", false)) and resp.data is Dictionary:
			if rtype == "abandon":
				journal.clear_active_shift()
				return {"settled": true, "gave_up": true, "player": profile.duplicate(true)}
			journal.mark_shift_settled(sid)
			return Dto.normalize_result(resp.data, mode_str)
	return {"shift_id": sid, "settled": false, "pending": true, "player": profile.duplicate(true)}


func claim_result_bonus_async(shift_id: String, _key := "") -> Dictionary:
	var req := await _post_durable("bonus_" + shift_id, "/v1/shifts/%s/bonus" % shift_id, {
		"revision": _current_revision(),
	})
	if not bool(req.get("ok", false)):
		return {"error": str(req.get("code", "AD_NOT_CONFIGURED")), "message": str(req.get("message", ""))}
	var cid := str(req.data.get("claim_id", ""))
	var pv := "local-test-only" if bool(features.get("test_ads", false)) else ""
	return await claim_ad_async(cid, pv)


func recover_startup_async(active_shift_raw: Variant, unclaimed_ads: Array = []) -> Dictionary:
	_ensure_journal()
	# 1. Recover any verified but unclaimed ad rewards
	for item: Variant in unclaimed_ads:
		if item is Dictionary and not str(item.get("claim_id", "")).is_empty():
			await claim_ad_async(str(item.claim_id), "", 1)

	# 2. If local journal has a persisted terminal finish/abandon request, replay it with the exact same key
	if has_pending_settlement():
		var res := await resolve_pending_settlement_async()
		if bool(res.get("settled", false)) and not bool(res.get("gave_up", false)):
			return {"recovered_receipt": res, "player": profile.duplicate(true)}
		if bool(res.get("pending", false)):
			return {"pending_receipt": res, "player": profile.duplicate(true)}

	# 3. Inspect server active_shift (cold restart recovery per SAVE_AND_RECOVERY.md)
	if active_shift_raw is Dictionary and not active_shift_raw.is_empty():
		var sid := str(active_shift_raw.get("shift_id", ""))
		var st := str(active_shift_raw.get("status", ""))
		var smode := str(active_shift_raw.get("mode", "integrated"))
		if st == "prepared":
			await shift_cancel_async(sid)
		elif st in ["active", "settling", "giving_up"]:
			# Cold restart: never resume incomplete shift -> check shift snapshot & abandon(interrupted)
			var cur: Dictionary = journal.read_shift()
			var local_evs: Array = cur.get("events", []) if str(cur.get("shift_id", "")) == sid else []
			var s_get := await _call_api(HTTPClient.METHOD_GET, "/v1/shifts/" + sid)
			if not bool(s_get.get("ok", false)):
				return {"pending_receipt": {"shift_id": sid, "settled": false, "pending": true, "player": profile.duplicate(true)}}
			var s_dto: Dictionary = s_get.data.get("shift", {})
			var srv_status := str(s_dto.get("status", st))
			if srv_status == "settled":
				var r_get := await _call_api(HTTPClient.METHOD_GET, "/v1/shifts/%s/result" % sid)
				journal.mark_shift_settled(sid)
				if bool(r_get.get("ok", false)):
					return {"recovered_receipt": Dto.normalize_result(r_get.data, smode), "player": profile.duplicate(true)}
			elif srv_status in ["abandoned", "cancelled"]:
				journal.clear_active_shift()
			else:
				var ack := int(s_dto.get("accepted_seq", 0))
				var unacked: Array = []
				for ev: Variant in local_evs:
					if ev is Dictionary and int(ev.get("seq", 0)) > ack:
						unacked.append(ev)
				var cp: Dictionary = s_dto.get("checkpoint", {})
				var term_r: Variant = cp.get("terminal_reason", null)
				if term_r != null and not str(term_r).is_empty():
					var fin := await _call_api(HTTPClient.METHOD_POST, "/v1/shifts/%s/finish" % sid, {
						"from_seq": ack, "events": unacked.slice(0, MAX_EVENT_BATCH),
						"end_reason": str(term_r), "client_metrics": {"elapsed_ms": int(cp.get("elapsed_ms", 0))},
					})
					if bool(fin.get("ok", false)):
						journal.mark_shift_settled(sid)
						return {"recovered_receipt": Dto.normalize_result(fin.data, smode), "player": profile.duplicate(true)}
				else:
					var ab := await _call_api(HTTPClient.METHOD_POST, "/v1/shifts/%s/abandon" % sid, {
						"from_seq": ack, "events": unacked.slice(0, MAX_EVENT_BATCH), "reason": "interrupted",
					})
					if bool(ab.get("ok", false)):
						journal.clear_active_shift()
					elif str(ab.get("code", "")) == "FINISH_REQUIRED":
						var fin2 := await _call_api(HTTPClient.METHOD_POST, "/v1/shifts/%s/finish" % sid, {
							"from_seq": ack, "events": [],
							"end_reason": str(cp.get("terminal_reason", "exhausted")),
							"client_metrics": {"elapsed_ms": int(cp.get("elapsed_ms", 0))},
						})
						if bool(fin2.get("ok", false)):
							journal.mark_shift_settled(sid)
							return {"recovered_receipt": Dto.normalize_result(fin2.data, smode), "player": profile.duplicate(true)}
	return {"ok": true, "player": profile.duplicate(true)}
