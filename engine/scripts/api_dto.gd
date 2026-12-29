extends RefCounted
## Common DTO normalizer, UUID v4 / guest credential generator, and server error copy.

const Rules := preload("res://scripts/rules.gd")
const ShiftRules := preload("res://scripts/shift_rules.gd")
const Data := preload("res://data/mock_catalog.gd")

const GROUP_TO_KO := {
	"basic": "기본",
	"alcohol": "술",
	"side": "안주",
	"comic": "병맛",
}

const END_REASON_TO_ENGINE := {
	"time_limit": "time_up",
	"exhausted": "stamina_zero",
	"alcohol": "alcohol_gameover",
	"gave_up": "give_up",
	"interrupted": "give_up",
}

const END_REASON_TO_SERVER := {
	"time_up": "time_limit",
	"stamina_zero": "exhausted",
	"alcohol_gameover": "alcohol",
	"give_up": "gave_up",
}

const ERROR_MESSAGES := {
	"AUTH_REQUIRED": "세션이 만료되었어요. 다시 연결하고 있어요.",
	"INVALID_INVITE": "시험 서버 초대키가 맞지 않아요.",
	"TRIAL_INVITE_REQUIRED": "시험 서버 초대키가 필요해요.",
	"REVISION_CONFLICT": "최신 상태로 다시 동기화해 주세요.",
	"SHIFT_LOCKED": "진행 중이거나 미확정인 근무를 먼저 정리해 주세요.",
	"KEY_CONFLICT": "이미 처리된 요청과 내용이 달라요.",
	"SEQ_CONFLICT": "근무 진행 순서를 서버와 다시 맞추고 있어요.",
	"FINISH_REQUIRED": "이미 종료된 근무의 정산을 먼저 완료해야 해요.",
	"OFFER_EXPIRED": "브리핑 정보가 만료되었어요. 다시 확인해 주세요.",
	"RULE_PENDING": "아직 개방되지 않은 규칙이에요.",
	"RULE_UNSUPPORTED": "지원하지 않는 규칙 버전이에요. 앱을 업데이트해 주세요.",
	"AD_NOT_CONFIGURED": "지금은 광고가 준비되지 않았어요.",
	"AD_PENDING": "광고 보상을 확인하고 있어요. 잠시만 기다려 주세요.",
	"AD_LIMIT": "오늘 이용 가능한 광고 횟수를 모두 사용했어요.",
	"AD_ALREADY_USED": "이미 보상을 받은 광고예요.",
	"AD_NOT_VERIFIED": "광고 시청이 확인되지 않아 보상이 지급되지 않았어요.",
	"LOW_HEALTH": "체력이 30% 이상이어야 출격할 수 있어요.",
	"ABOVE_WATER_THRESHOLD": "무료 물은 체력이 30% 미만일 때만 이용할 수 있어요.",
	"WATER_LIMIT": "오늘 무료 물 횟수를 모두 사용했어요.",
	"FULL_HEALTH": "이미 체력이 가득 차 있어요.",
	"LOCKED_ITEM": "아직 해금되지 않았거나 구매할 수 없는 항목이에요.",
	"ALREADY_OWNED": "이미 보유 중인 장비예요.",
	"INSUFFICIENT_FUNDS": "잔고가 부족해요.",
	"INVALID_NAME": "한글·영문·숫자 2~8자로 입력해 주세요.",
	"DUPLICATE_NAME": "이미 현장에 같은 이름의 사원이 있습니다. 다른 이름을 입력해 주세요.",
	"BLOCKED_NAME": "사용할 수 없는 이름입니다. 다른 이름을 입력해 주세요.",
	"TOO_FAST": "처리 속도가 너무 빨라 다시 확인이 필요해요.",
	"ACCOUNT_NOT_LINKED": "이 Google 계정에 연결된 게임 계정이 없어요.",
	"ACCOUNT_ALREADY_LINKED": "이미 다른 계정에 연결된 Google 계정이에요.",
	"AUTH_PROVIDER_UNAVAILABLE": "현재는 Google 로그인 설정 준비 중이에요.",
	"UPDATE_REQUIRED": "최신 버전으로 업데이트해 주세요.",
	"RATE_LIMITED": "요청이 많아요. 잠시 후 다시 시도해 주세요.",
	"TEMPORARY_UNAVAILABLE": "서버가 잠시 혼잡해요. 잠시 후 다시 시도해 주세요.",
	"NETWORK_ERROR": "네트워크 연결을 확인해 주세요.",
	"TIMEOUT": "서버 응답이 지연되고 있어요. 다시 시도해 주세요.",
}


static func uuid_v4() -> String:
	var crypto := Crypto.new()
	var bytes: PackedByteArray = crypto.generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0F) | 0x40
	bytes[8] = (bytes[8] & 0x3F) | 0x80
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [
		hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4),
		hex.substr(16, 4), hex.substr(20, 12),
	]


static func guest_credential() -> String:
	var crypto := Crypto.new()
	var bytes: PackedByteArray = crypto.generate_random_bytes(32)
	var b64 := Marshalls.raw_to_base64(bytes)
	return b64.replace("+", "-").replace("/", "_").trim_suffix("=")


static func ad_rest_enabled(features: Dictionary) -> bool:
	var ads: Variant = features.get("ads", true)
	if ads is Dictionary:
		return bool(ads.get("rest", false))
	return bool(ads)


static func ad_bonus_enabled(features: Dictionary) -> bool:
	var ads: Variant = features.get("ads", true)
	if ads is Dictionary:
		return bool(ads.get("shift_bonus", false))
	return bool(ads)


static func normalize_features(raw: Dictionary) -> Dictionary:
	var out := raw.duplicate(true)
	if not out.has("google_login"):
		out["google_login"] = false
	if not out.has("integrated_work"):
		out["integrated_work"] = true
	if not out.has("ads"):
		out["ads"] = {"rest": false, "shift_bonus": false}
	return out


static func normalize_player(raw: Dictionary, prev: Dictionary = {}) -> Dictionary:
	if raw.is_empty():
		return prev.duplicate(true)
	var out := raw.duplicate(true)
	var hp_u: int
	if out.has("health_u") and out.health_u != null:
		hp_u = clampi(int(out.health_u), 0, Rules.MAX_HP_U)
		if out.has("health_pct") and out.health_pct != null and Rules.hp_display_pct(hp_u) != int(out.health_pct):
			hp_u = clampi(int(out.health_pct) * 10000, 0, Rules.MAX_HP_U)
	else:
		hp_u = clampi(int(out.get("health_pct", 75)) * 10000, 0, Rules.MAX_HP_U)
	out["health_u"] = hp_u
	out["health_pct"] = Rules.hp_display_pct(hp_u)
	var lv := clampi(int(out.get("level", 1)), 1, 6)
	out["level"] = lv
	if not out.has("rank") or str(out.rank).is_empty():
		out["rank"] = Data.RANKS[lv - 1]
	var raw_name: Variant = out.get("name", "")
	out["name"] = "" if raw_name == null else str(raw_name)
	out["registered"] = bool(out.get("registered", not str(out.name).is_empty()))
	var pid: Variant = out.get("photo_id", "1A")
	out["photo_id"] = "1A" if pid == null or str(pid).is_empty() else str(pid)
	if not out.has("avatar_asset_id") or str(out.avatar_asset_id).is_empty():
		out["avatar_asset_id"] = "profile.lv1" if out.photo_id == "1A" else ("profile." + out.photo_id)
	var alc := bool(out.get("alcohol_pending", out.get("alcohol_risk", false)))
	out["alcohol_pending"] = alc
	out["alcohol_risk"] = alc
	var shifts := maxi(0, int(out.get("completed_shifts", 0)))
	out["completed_shifts"] = shifts
	out["first_shift"] = (shifts == 0)
	var cum := maxi(0, int(out.get("cumulative_delivered", out.get("total_delivered", 0))))
	out["cumulative_delivered"] = cum
	out["total_delivered"] = cum
	if not out.has("owned_ids") or not (out.owned_ids is Array):
		out["owned_ids"] = prev.get("owned_ids", ["G00"]).duplicate()
	if not out.has("equipped_ids") or not (out.equipped_ids is Array):
		out["equipped_ids"] = prev.get("equipped_ids", ["G00"]).duplicate()
	if not out.has("rests"):
		out["rests"] = int(prev.get("rests", 0))
	if not out.has("rest_day"):
		out["rest_day"] = str(prev.get("rest_day", Time.get_date_string_from_system()))
	if not out.has("employee_no") or out.employee_no == null:
		out["employee_no"] = str(prev.get("employee_no", ""))
	if not out.has("google_linked"):
		out["google_linked"] = bool(prev.get("google_linked", false))
	return out


static func to_server_end_reason(engine_reason: String) -> String:
	return str(END_REASON_TO_SERVER.get(engine_reason, "time_limit"))


static func to_engine_end_reason(server_reason: String) -> String:
	return str(END_REASON_TO_ENGINE.get(server_reason, server_reason))


static func normalize_result(resp: Dictionary, fallback_mode := "integrated") -> Dictionary:
	var status := str(resp.get("status", "settled"))
	var settled := (status == "settled")
	var player: Dictionary = normalize_player(resp.get("player", {})) if resp.get("player") is Dictionary else {}
	var res_raw: Variant = resp.get("result", null)
	if not settled or not (res_raw is Dictionary):
		return {
			"shift_id": str(resp.get("shift_id", "")),
			"mode": fallback_mode,
			"settled": false,
			"pending": true,
			"before_balance": int(player.get("balance_krw", 0)),
			"player": player,
		}
	var r: Dictionary = res_raw
	var w: Dictionary = r.get("wages", {})
	var eng_reason := to_engine_end_reason(str(r.get("end_reason", "time_limit")))
	var rk_status := str(resp.get("ranking_status", "ready"))
	var rk_held := (rk_status == "held")
	var rk_pending := (rk_status == "pending")
	var new_bests: Array = r.get("new_best_categories", []) if r.get("new_best_categories") is Array else []
	var hp_after_u := int(r.get("hp_after_u", player.get("health_u", 0)))
	var hp_used_u := int(r.get("hp_used_u", 0))
	var bonus_raw: Variant = resp.get("bonus_ad", null)
	var bonus_ad: Dictionary = bonus_raw.duplicate(true) if bonus_raw is Dictionary else {}
	return {
		"shift_id": str(r.get("shift_id", resp.get("shift_id", ""))),
		"result_id": str(r.get("id", resp.get("result_id", ""))),
		"mode": fallback_mode,
		"settled": true,
		"pending": false,
		"ranking_status": rk_status,
		"ranking_pending": rk_pending,
		"gave_up": eng_reason == "give_up",
		"reason": eng_reason,
		"reason_text": ShiftRules.reason_label(eng_reason),
		"delivered": int(r.get("delivered", 0)),
		"target": int(r.get("base_count", 0)) if bool(r.get("goal_reached", false)) else maxi(int(r.get("base_count", 0)), 1),
		"wrong_count": int(r.get("misses", 0)),
		"max_bundle": int(r.get("max_bundle", 0)),
		"max_combo": int(r.get("max_combo", 0)),
		"used_health": float(hp_used_u) / 10000.0,
		"end_health_u": hp_after_u,
		"end_health_pct": Rules.hp_display_pct(hp_after_u),
		"before_balance": int(w.get("balance_before_krw", 0)),
		"after_balance": int(w.get("balance_after_krw", player.get("balance_krw", 0))),
		"new_record": (not rk_held) and (not rk_pending) and not new_bests.is_empty(),
		"promotion": r.get("promotion", {}),
		"bonus_ad": bonus_ad,
		"wage": {
			"goal_reached": bool(r.get("goal_reached", false)),
			"base_count": int(r.get("base_count", 0)),
			"overtime_count": int(r.get("overtime_count", 0)),
			"base_pay": int(w.get("base_krw", 0)),
			"goal_bonus": int(w.get("goal_krw", 0)),
			"overtime_pay": int(w.get("overtime_krw", 0)),
			"bundle_bonus": int(w.get("bundle_krw", 0)),
			"combo_bonus": int(w.get("streak_krw", 0)),
			"gold_bonus": int(w.get("golden_krw", 0)),
			"wrong_penalty": int(w.get("penalty_krw", 0)),
			"total": int(w.get("total_krw", 0)),
		},
		"player": player,
	}


static func format_rank_metric(category: String, value: Variant, unit: String) -> String:
	match unit:
		"ms":
			return "%.1f초" % (float(value) / 1000.0)
		"hp_u":
			return "%.1f%%p" % (float(value) / 10000.0)
		"krw":
			return Rules.won(int(value))
		_:
			return ("%d종" % int(value)) if category == "collection" else ("%d개" % int(value))


static func normalize_ranking_row(raw: Dictionary, category: String) -> Dictionary:
	var unit := str(raw.get("unit", "count"))
	var mv: Variant = raw.get("metric_value", 0)
	return {
		"id": str(raw.get("player_id", "")),
		"player_id": str(raw.get("player_id", "")),
		"rank": int(raw.get("rank", 0)),
		"name": str(raw.get("name", "")),
		"level": clampi(int(raw.get("level", 1)), 1, 6),
		"delivered": int(mv) if category == "delivery" else 0,
		"record": format_rank_metric(category, mv, unit),
		"misses": int(raw.get("misses", 0)),
		"is_me": bool(raw.get("is_me", false)),
	}


static func normalize_rankings(resp: Dictionary, category: String) -> Dictionary:
	var seen := {}
	var combined: Array = []
	for raw: Variant in resp.get("top3", []):
		if raw is Dictionary:
			var row := normalize_ranking_row(raw, category)
			seen[row.player_id] = true
			combined.append(row)
	for raw: Variant in resp.get("rows", []):
		if raw is Dictionary:
			var row := normalize_ranking_row(raw, category)
			if not seen.has(row.player_id):
				seen[row.player_id] = true
				combined.append(row)
	var my_raw: Variant = resp.get("my_rank", null)
	var my_row: Dictionary = normalize_ranking_row(my_raw, category) if my_raw is Dictionary else {}
	var next_c: Variant = resp.get("next_cursor", null)
	return {
		"rows": combined,
		"my_rank": my_row,
		"next_cursor": "" if next_c == null else str(next_c),
		"update_status": str(resp.get("update_status", "ready")),
	}


static func normalize_growth(resp: Dictionary) -> Dictionary:
	var player: Dictionary = normalize_player(resp.get("player", {})) if resp.get("player") is Dictionary else {}
	var lv := clampi(int(player.get("level", 1)), 1, 6)
	var branches_out: Array = []
	for b_raw: Variant in resp.get("branches", []):
		if not (b_raw is Dictionary):
			continue
		var b: Dictionary = b_raw
		var bid := str(b.get("id", ""))
		var metric := str(b.get("metric", ""))
		var best_raw: Variant = b.get("best", null)
		var best_disp: Variant = best_raw
		if best_raw != null:
			if metric == "first40_hp_u":
				best_disp = float(best_raw) / 10000.0
			elif metric == "first40_ms":
				best_disp = float(best_raw) / 1000.0
		branches_out.append({
			"id": bid,
			"level": int(b.get("level", 0)),
			"best": best_disp,
			"steps": b.get("steps", []),
		})
	var promo_raw: Dictionary = resp.get("promotion", {}) if resp.get("promotion") is Dictionary else {}
	var delivered := int(player.get("cumulative_delivered", 0))
	var rem := int(promo_raw.get("remaining_delivered", 0))
	var target := delivered + rem if promo_raw.has("remaining_delivered") else int(Data.PROMOTIONS[mini(5, lv)].target)
	return {
		"player": player,
		"branches": branches_out,
		"promotion": {
			"level": lv,
			"rank": str(player.get("rank", Data.RANKS[lv - 1])),
			"delivered": delivered,
			"next_level": int(promo_raw.get("next_level", mini(6, lv + 1))) if promo_raw.get("next_level") != null else 6,
			"next_rank": str(promo_raw.get("next_rank", Data.RANKS[mini(5, lv)])) if promo_raw.get("next_rank") != null else Data.RANKS[5],
			"target": target,
			"required_challenge": "" if promo_raw.get("required_challenge") == null else str(promo_raw.get("required_challenge")),
			"top_challenge": Data.TOP_CHALLENGE.duplicate(true),
			"top_challenge_cleared": lv >= 6,
		},
	}


static func normalize_pantry(resp: Dictionary) -> Dictionary:
	var player: Dictionary = normalize_player(resp.get("player", {})) if resp.get("player") is Dictionary else {}
	var products_map := {}
	for p_raw: Variant in resp.get("products", []):
		if not (p_raw is Dictionary):
			continue
		var p: Dictionary = p_raw
		var pid := str(p.get("id", ""))
		var grp_key := str(p.get("group", "basic"))
		var gain_u := int(p.get("gain_hp_u", 0))
		products_map[pid] = {
			"id": pid,
			"name": str(p.get("name", pid)),
			"group": str(GROUP_TO_KO.get(grp_key, grp_key)),
			"price": p.get("price_krw", null),
			"recovery": int(round(float(gain_u) / 10000.0)),
			"gain_hp_u": gain_u,
			"water": pid == "snack-1" or (int(p.get("price_krw", 1)) == 0 and not bool(p.get("alcohol", false))),
			"alcohol": bool(p.get("alcohol", false)),
			"available": bool(p.get("available", false)),
			"blocked_reason": "" if p.get("blocked_reason") == null else str(p.get("blocked_reason")),
			"icon": str(p.get("asset_id", "")),
		}
	var w_raw: Dictionary = resp.get("water", {}) if resp.get("water") is Dictionary else {}
	var steps_u: Array = w_raw.get("steps_hp_u", [100000, 40000, 16000])
	var w_rem := int(w_raw.get("remaining", 0))
	var used_idx := clampi(steps_u.size() - w_rem, 0, maxi(0, steps_u.size() - 1))
	var next_gain := float(steps_u[used_idx]) / 10000.0 if w_rem > 0 and used_idx < steps_u.size() else 0.0
	var r_raw: Dictionary = resp.get("rest", {}) if resp.get("rest") is Dictionary else {}
	var r_rem := int(r_raw.get("remaining", 5))
	player["rests"] = clampi(5 - r_rem, 0, 5)
	return {
		"player": player,
		"products": products_map,
		"water": {
			"remaining": w_rem,
			"max_count": steps_u.size(),
			"next_gain_pct": next_gain,
			"emergency_available": bool(w_raw.get("emergency_available", false)),
			"reset_at": str(w_raw.get("reset_at", "")),
		},
		"rest": {
			"remaining": r_rem,
			"available": bool(r_raw.get("available", false)),
			"options_hp_u": r_raw.get("options_hp_u", [100000, 300000]),
			"reset_at": str(r_raw.get("reset_at", "")),
		},
	}


static func normalize_locker(resp: Dictionary) -> Dictionary:
	var player: Dictionary = normalize_player(resp.get("player", {})) if resp.get("player") is Dictionary else {}
	var items_map := {}
	for it_raw: Variant in resp.get("items", []):
		if not (it_raw is Dictionary):
			continue
		var it: Dictionary = it_raw
		var gid := str(it.get("id", ""))
		var eff: Dictionary = it.get("effect", {}) if it.get("effect") is Dictionary else {}
		var eff_type := str(eff.get("type", ""))
		var eff_val: Variant = eff.get("value", null)
		var disp_val: Variant = eff_val
		if eff_val != null and eff_type == "extra_time_ms":
			disp_val = int(round(float(eff_val) / 1000.0))
		items_map[gid] = {
			"id": gid,
			"name": str(it.get("name", gid)),
			"price": it.get("price_krw", null),
			"amount": disp_val,
			"owned": bool(it.get("owned", false)),
			"equipped": bool(it.get("equipped", false)),
			"purchasable": bool(it.get("purchasable", false)),
			"blocked_reason": "" if it.get("blocked_reason") == null else str(it.get("blocked_reason")),
		}
	return {
		"player": player,
		"slot_limit": int(resp.get("slot_limit", 2)),
		"effects": resp.get("effects", {}),
		"items": items_map,
	}


static func error_message(code: String, server_msg := "") -> String:
	if ERROR_MESSAGES.has(code):
		return str(ERROR_MESSAGES[code])
	if not server_msg.is_empty():
		return server_msg
	return "요청을 처리하지 못했어요. 잠시 후 다시 시도해 주세요."
