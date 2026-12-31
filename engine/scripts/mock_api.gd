extends RefCounted

const Rules := preload("res://scripts/rules.gd")
const Store := preload("res://scripts/local_store.gd")
const Data := preload("res://data/mock_catalog.gd")
const Gear := preload("res://scripts/equipment.gd")
const Rankings := preload("res://scripts/rankings.gd")
const ShiftRules := preload("res://scripts/shift_rules.gd")
const DUPLICATES := ["김반장", "물류왕", "몽듀"]
const BLOCKED := ["금칙어"] # QA 전용
var store := Store.new("user://mock_player.json")
var scenario := ""
var health := -1
var level := 1
var balance := -1
var first_shift := false
var completed_shifts := -1
var profile := {}
var receipts := {}
var pending_settlement := {}
var query_count := 0


func bootstrap() -> Dictionary:
	if scenario in ["update", "offline", "expired"]:
		return {"error": scenario}
	var local := store.read_data()
	var saved: Variant = local.get("name", "")
	var nickname: String = saved if saved is String and Rules.valid_name(saved) else ""
	profile = _snapshot(nickname)
	if profile.registered:
		var saved_no: Variant = local.get("employee_no", "")
		if _valid_employee_no(saved_no):
			profile.employee_no = saved_no
		else:
			# 사번 도입 전에 등록한 저장 데이터: 한 번만 발급해 바로 보관한다.
			profile.employee_no = _new_employee_no()
			local.employee_no = profile.employee_no
			store.write_data(local)
	var saved_owned: Variant = local.get("owned_ids", null)
	if scenario != "empty_gear" and saved_owned is Array and not saved_owned.is_empty():
		var clean_owned: Array = []
		for oid: Variant in saved_owned:
			if oid is String and Data.GEAR.has(oid) and not clean_owned.has(oid):
				clean_owned.append(oid)
		if not clean_owned.has("G00"):
			clean_owned.push_front("G00")
		profile.owned_ids = clean_owned
	var equipped: Variant = local.get("equipped_ids", [])
	if equipped is Array and Gear.valid(equipped, level):
		var all_owned := true
		for eid: Variant in equipped:
			if not profile.owned_ids.has(eid):
				all_owned = false
				break
		if all_owned:
			profile.equipped_ids = equipped
	if health < 0:
		profile.health_pct = _number(local,"health_pct",75,100)
		var saved_hp_u: Variant = local.get("health_u", null)
		if (saved_hp_u is int or saved_hp_u is float) and Rules.hp_display_pct(int(saved_hp_u)) == int(profile.health_pct):
			profile.health_u = clampi(int(saved_hp_u), 0, Rules.MAX_HP_U)
		else:
			profile.health_u = int(profile.health_pct) * 10000
	if balance < 0:
		profile.balance_krw = _number(local,"balance_krw",1200,99999999)
	if local.get("rest_day") == profile.rest_day:
		profile.rests = _number(local,"rests",0,5)
	if local.get("water_day") == profile.water_day:
		profile.water_used = _number(local, "water_used", 0, 3)
		profile.emergency_water_used = bool(local.get("emergency_water_used", false))
	if local.get("bonus_ads_day") == profile.bonus_ads_day:
		profile.bonus_ads_used = _number(local, "bonus_ads_used", 0, 3)
	profile.total_delivered = _number(local, "total_delivered", int(profile.total_delivered), 99999999)
	profile.google_linked = bool(local.get("google_linked", false))
	profile.google_email = str(local.get("google_email", ""))
	var saved_bests: Variant = local.get("growth_bests", null)
	if saved_bests is Dictionary:
		profile.growth_bests = saved_bests.duplicate(true)
	var saved_photo: Variant = local.get("photo_id", "1A")
	if saved_photo is String and Rules.valid_photo(saved_photo, level):
		profile.photo_id = saved_photo
		profile.avatar_asset_id = _avatar_id(saved_photo)
	profile.alcohol_risk = bool(local.get("alcohol_risk", false))
	if not first_shift and completed_shifts < 0 and local.has("completed_shifts"):
		profile.completed_shifts = _number(local, "completed_shifts", 2, 999999)
	return {"player":profile.duplicate(true)}


func preview_threshold() -> Dictionary:
	var next := profile.duplicate(true)
	next.health_pct = 29 if next.health_pct >= 30 else 30
	next.health_u = int(next.health_pct) * 10000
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


## 서버와 같은 `C-` + 숫자 6자리. 서버는 가입 순번으로 고유성을 보장하고,
## 서버가 없는 시연판은 기기마다 무작위로 발급한다(확률적으로만 고유).
func _new_employee_no() -> String:
	return "C-%06d" % (Crypto.new().generate_random_bytes(4).decode_u32(0) % 999999 + 1)


func _valid_employee_no(value: Variant) -> bool:
	return value is String and value.length() == 8 and value.begins_with("C-") and value.substr(2).is_valid_int()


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


func _default_owned() -> Array:
	if scenario == "empty_gear":
		return ["G00"]
	return ["G00", "G01", "H01", "T01"]


func _snapshot(nickname: String) -> Dictionary:
	var shifts := 0 if first_shift else (completed_shifts if completed_shifts >= 0 else 2)
	var today := Time.get_date_string_from_system()
	var init_hp := 75 if health < 0 else clampi(health, 0, 100)
	var init_delivered := 0 if shifts == 0 else (int(Data.PROMOTIONS[clampi(level - 1, 0, 5)].target) + 12)
	return {
		"registered": not nickname.is_empty(), "name": nickname, "employee_no": "",
		"level":level, "rank":Data.RANKS[level - 1], "health_pct":init_hp, "health_u":init_hp * 10000,
		"balance_krw":1200 if balance < 0 else maxi(0, balance), "equipped_ids":["G00"], "photo_id":"1A", "avatar_asset_id":"profile.lv1",
		"owned_ids": _default_owned(),
		"first_shift": shifts == 0,
		"completed_shifts": shifts,
		"total_delivered": init_delivered,
		"top_challenge_cleared": level >= 6,
		"alcohol_risk": false,
		"rests":0, "rest_day":today,
		"water_used":0, "water_day":today, "emergency_water_used":false,
		"bonus_ads_used":0, "bonus_ads_day":today,
		"google_linked":false, "google_email":"",
		"growth_bests": {"stamina": null, "income": null, "speed": null, "accuracy": null},
	}


func _commit(next: Dictionary) -> Dictionary:
	if bool(next.get("registered", false)) and str(next.get("employee_no", "")).is_empty():
		next.employee_no = _new_employee_no()
	var saved := {"name":next.name, "employee_no":str(next.get("employee_no", "")), "equipped_ids":next.equipped_ids,
			"owned_ids":next.get("owned_ids", ["G00"]),
			"health_pct":next.health_pct, "health_u":int(next.get("health_u", int(next.health_pct) * 10000)), "balance_krw":next.balance_krw,
			"rests":next.rests, "rest_day":next.rest_day,
			"water_used":int(next.get("water_used", 0)), "water_day":str(next.get("water_day", next.rest_day)),
			"emergency_water_used":bool(next.get("emergency_water_used", false)),
			"bonus_ads_used":int(next.get("bonus_ads_used", 0)), "bonus_ads_day":str(next.get("bonus_ads_day", next.rest_day)),
			"completed_shifts":int(next.get("completed_shifts", 2)),
			"total_delivered":int(next.get("total_delivered", 0)),
			"google_linked":bool(next.get("google_linked", false)),
			"google_email":str(next.get("google_email", "")),
			"growth_bests":next.get("growth_bests", {}),
			"alcohol_risk":bool(next.get("alcohol_risk", false)),
			"photo_id":next.get("photo_id", "1A")}
	if not store.write_data(saved):
		return {"error":"save"}
	profile = next
	return {"player":profile.duplicate(true)}


func buy_gear(id: String) -> Dictionary:
	if not Data.GEAR.has(id):
		return {"error":"invalid"}
	if profile.owned_ids.has(id):
		return {"error":"owned"}
	var unlock_lv := Data.gear_unlock_level(id)
	if int(profile.get("level", 1)) < unlock_lv:
		return {"error":"locked", "unlock_level":unlock_lv}
	var price: Variant = Data.gear_price(id)
	if price == null:
		return {"error":"unavailable"}
	var cost := int(price)
	if int(profile.balance_krw) < cost:
		return {"error":"insufficient"}
	if scenario == "gear_buy_failure":
		scenario = ""
		return {"error":"save"}
	var next := profile.duplicate(true)
	next.balance_krw = int(next.balance_krw) - cost
	var next_owned: Array = next.owned_ids.duplicate()
	next_owned.append(id)
	next.owned_ids = next_owned
	var saved := _commit(next)
	if saved.has("error"):
		return saved
	return {"id":id, "spent":cost, "player":saved.player}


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


func water_state() -> Dictionary:
	refresh_rest_day()
	var used := clampi(int(profile.get("water_used", 0)), 0, 3)
	var rem := maxi(0, 3 - used)
	var hp := int(profile.get("health_pct", 0))
	var bal := int(profile.get("balance_krw", 0))
	var rests := int(profile.get("rests", 0))
	var em_used := bool(profile.get("emergency_water_used", false))
	var cheapest := 2500
	var emergency_ok := hp < 30 and rem == 0 and not em_used and rests >= 5 and bal < cheapest
	var step_gain: float = float(Data.WATER_STEPS_PCT[used]) if rem > 0 else (float(maxi(0, 30 - hp)) if emergency_ok else 0.0)
	return {
		"used": used,
		"remaining": rem,
		"max_count": 3,
		"next_gain_pct": step_gain,
		"emergency_available": emergency_ok,
		"emergency_used": em_used,
	}


func purchase(id: String, key: String) -> Dictionary:
	if receipts.has(key):
		return receipts[key]
	refresh_rest_day()
	var product: Dictionary = Data.PRODUCTS.get(id, {})
	if product.is_empty() or product.get("price") == null:
		return {"error":"unavailable"}
	var before: int = int(profile.health_pct)
	var is_water: bool = bool(product.get("water", false))
	var wstate := water_state() if is_water else {}
	var used_emergency := false
	if is_water:
		if before >= 30:
			return {"error":"unavailable"}
		if int(wstate.remaining) <= 0:
			if bool(wstate.emergency_available):
				used_emergency = true
			else:
				return {"error":"water_limit"}
	elif before >= 100 or int(profile.balance_krw) < int(product.price):
		return {"error":"unavailable"}
	if scenario == "purchase_failure":
		scenario = ""
		return {"error":"save"}
	var next := profile.duplicate(true)
	if is_water:
		if used_emergency:
			next.health_pct = 30
			next.health_u = 300000
			next.emergency_water_used = true
		else:
			var step_u := int(round(float(Data.WATER_STEPS_PCT[int(wstate.used)]) * 10000.0))
			var cur_u := int(next.get("health_u", before * 10000))
			if int(floor(float(cur_u) / 10000.0)) != before:
				cur_u = before * 10000
			var after_u := mini(300000, cur_u + step_u)
			next.health_u = after_u
			next.health_pct = int(floor(float(after_u) / 10000.0))
			next.water_used = int(wstate.used) + 1
	else:
		next.health_pct = mini(100, before + int(product.recovery))
		next.health_u = int(next.health_pct) * 10000
	next.balance_krw = int(next.balance_krw) - int(product.price)
	if product.get("group") == "술":
		next.alcohol_risk = true
	var saved := _commit(next)
	if saved.has("error"):
		return saved
	receipts[key] = {"product":id, "before":before, "after":int(next.health_pct),
			"spent":int(product.price), "alcohol":product.get("group") == "술",
			"emergency":used_emergency, "water_remaining":maxi(0, 3 - int(next.get("water_used", 0))),
			"player":saved.player}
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
	next.health_u = int(next.health_pct) * 10000
	next.rests += 1
	var saved := _commit(next)
	if saved.has("error"):
		return saved
	receipts[key] = {"before":before, "player":saved.player}
	return receipts[key]


func refresh_rest_day() -> void:
	# 시연용 기기 날짜. 실제 초기화 시각은 서버 KST 자정 기준을 따른다.
	var today := Time.get_date_string_from_system()
	if profile.get("rest_day", "") != today:
		profile.rest_day = today
		profile.rests = 0
	if profile.get("water_day", "") != today:
		profile.water_day = today
		profile.water_used = 0
		profile.emergency_water_used = false
	if profile.get("bonus_ads_day", "") != today:
		profile.bonus_ads_day = today
		profile.bonus_ads_used = 0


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


func ranking_category(category: String, weekly: bool) -> Array:
	if category == "delivery":
		return ranking(weekly)
	if scenario == "rank_empty":
		return []
	var names := ["박스장인", "김반장", "새벽배송", "카트요정", profile.name, "오후반", "무지개", "포장달인", "강철허리", "단팥빵", "대박이", "몽듀"]
	var rows := []
	var owned_paid := 0
	for oid: Variant in profile.get("owned_ids", []):
		if str(oid) != "G00" and Data.gear_price(str(oid)) != null:
			owned_paid += 1
	for i in names.size():
		if i == 4 and scenario == "unranked":
			continue
		var lv: int = int(profile.level) if i == 4 else 6 - i % 6
		var val := 0.0
		var label := ""
		match category:
			"speed":
				var sec := 38.4 + i * 2.1 - (0.0 if weekly else 1.8)
				val = -sec
				label = "%.1f초" % sec
			"stamina":
				var used := 14 + i * 2 - (0 if weekly else 2)
				val = -float(used)
				label = "%d%%p" % maxi(6, used)
			"collection":
				var cnt := owned_paid if i == 4 else maxi(1, 22 - i * 2)
				val = float(cnt)
				label = "%d종" % cnt
			"wage":
				var pay := (34800 - i * 1900) + (0 if weekly else 2400)
				val = float(pay)
				label = Rules.won(maxi(3000, pay))
		rows.append({
			"id": i, "name": names[i], "level": lv,
			"score": val, "record": label, "delivered": 0,
		})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a.score), float(b.score)):
			return float(a.score) > float(b.score)
		return int(a.id) < int(b.id))
	return rows


func settle_shift(summary: Dictionary) -> Dictionary:
	var shift_id := str(summary.get("shift_id", ""))
	if not shift_id.is_empty() and receipts.has(shift_id):
		return receipts[shift_id]
	if scenario in ["settle_failure", "settle_pending"]:
		var was_failure := (scenario == "settle_failure")
		scenario = ""
		pending_settlement = summary.duplicate(true)
		return {
			"shift_id": shift_id,
			"settled": false,
			"pending": true,
			"error": "save" if was_failure else "",
			"before_balance": int(profile.get("balance_krw", 0)),
			"player": profile.duplicate(true),
		}
	var ranking_pending := (scenario == "ranking_pending")
	var ranking_held := (scenario == "ranking_held")
	if ranking_pending or ranking_held:
		scenario = ""
	var first40_ms := int(summary.get("first40_ms", 0))
	if not ranking_held and first40_ms > 0 and first40_ms < 10000:
		ranking_held = true
	var ranking_status := "held" if ranking_held else ("pending" if ranking_pending else "ok")
	var gave_up := bool(summary.get("gave_up", false))
	var mode_str := str(summary.get("mode", "integrated"))
	var first := int(profile.get("completed_shifts", 0)) == 0
	var wage := ShiftRules.calculate_wage({
		"delivered": int(summary.get("delivered", 0)),
		"target": int(summary.get("target", 20)),
		"first_shift": first,
		"bundle4_count": int(summary.get("bundle4_count", 0)),
		"combo5_count": int(summary.get("combo5_count", 0)),
		"gold_count": int(summary.get("gold_count", 0)),
		"wrong_count": int(summary.get("wrong_count", 0)),
		"gave_up": gave_up,
	})
	var before_balance := int(profile.get("balance_krw", 0))
	var before_best := int(profile.get("best_delivered", 0))
	var delivered := int(summary.get("delivered", 0))
	var wrong_cnt := int(summary.get("wrong_count", 0))
	var next := profile.duplicate(true)
	if summary.has("end_health_u"):
		next.health_u = clampi(int(summary.end_health_u), 0, Rules.MAX_HP_U)
		next.health_pct = Rules.hp_display_pct(int(next.health_u))
	else:
		next.health_u = clampi(int(round(float(summary.get("end_health_pct", profile.get("health_pct", 75))) * 10000.0)), 0, Rules.MAX_HP_U)
		next.health_pct = Rules.hp_display_pct(int(next.health_u))
	if bool(summary.get("alcohol_consumed", false)):
		next.alcohol_risk = false
	var new_record := false
	if not gave_up:
		next.balance_krw = before_balance + int(wage.total)
		next.completed_shifts = int(next.get("completed_shifts", 0)) + 1
		next.total_delivered = int(next.get("total_delivered", 0)) + delivered
		next.first_shift = false
		if delivered > before_best:
			next.best_delivered = delivered
			new_record = delivered > 0
		if mode_str == "integrated":
			var bests: Dictionary = next.get("growth_bests", {}).duplicate(true)
			var tot_pay := int(wage.total)
			if bests.get("income") == null or tot_pay > int(bests.income):
				bests["income"] = tot_pay
			if bool(wage.goal_reached):
				if bests.get("accuracy") == null or wrong_cnt < int(bests.accuracy):
					bests["accuracy"] = wrong_cnt
			if delivered >= 40:
				var f40_hp := float(summary.get("first40_hp", summary.get("used_health", 0.0)))
				if f40_hp > 0.0 and (bests.get("stamina") == null or f40_hp < float(bests.stamina)):
					bests["stamina"] = f40_hp
				if first40_ms > 0:
					var f40_s := float(first40_ms) / 1000.0
					if bests.get("speed") == null or f40_s < float(bests.speed):
						bests["speed"] = f40_s
			next.growth_bests = bests
			if delivered >= int(Data.TOP_CHALLENGE.delivered) and wrong_cnt <= int(Data.TOP_CHALLENGE.max_misses):
				next.top_challenge_cleared = true
		# Promote according to DECISIONS.md thresholds (25/100/300/900/2500 + Lv.6 challenge)
		var cur_lv := clampi(int(next.get("level", 1)), 1, 6)
		var tot_del := int(next.get("total_delivered", 0))
		while cur_lv < 6:
			var req := int(Data.PROMOTIONS[cur_lv].target)
			if tot_del < req:
				break
			if cur_lv == 5 and not bool(next.get("top_challenge_cleared", false)):
				break
			cur_lv += 1
		next.level = cur_lv
		next.rank = Data.RANKS[cur_lv - 1]
	var saved := _commit(next)
	if saved.has("error"):
		return saved
	refresh_rest_day()
	var bonus_rem := maxi(0, 3 - int(next.get("bonus_ads_used", 0)))
	var out := {
		"shift_id": shift_id,
		"mode": mode_str,
		"settled": true,
		"ranking_pending": ranking_pending,
		"ranking_status": ranking_status,
		"gave_up": gave_up,
		"reason": str(summary.get("reason", "time_up")),
		"reason_text": ShiftRules.reason_label(str(summary.get("reason", "time_up"))),
		"delivered": delivered,
		"target": int(summary.get("target", 20)),
		"wrong_count": wrong_cnt,
		"max_bundle": int(summary.get("max_bundle", 0)),
		"max_combo": int(summary.get("max_combo", 0)),
		"used_health": float(summary.get("used_health", 0.0)),
		"end_health_pct": int(next.health_pct),
		"before_balance": before_balance,
		"after_balance": int(next.balance_krw),
		"new_record": false if (ranking_pending or ranking_held) else new_record,
		"bonus_ad": {
			"available": (not gave_up) and bonus_rem > 0,
			"reward_krw": 10000,
			"remaining": bonus_rem,
			"max_daily": 3,
			"claimed": false,
		},
		"wage": wage,
		"player": saved.player,
	}
	if not shift_id.is_empty():
		receipts[shift_id] = out
	pending_settlement.clear()
	return out


func claim_result_bonus(shift_id: String, key: String) -> Dictionary:
	if receipts.has(key):
		return receipts[key]
	refresh_rest_day()
	var used := int(profile.get("bonus_ads_used", 0))
	if used >= 3:
		return {"error": "ad_limit"}
	var reward := 10000
	var next := profile.duplicate(true)
	next.balance_krw = int(next.balance_krw) + reward
	next.bonus_ads_used = used + 1
	var saved := _commit(next)
	if saved.has("error"):
		return saved
	var res := {
		"shift_id": shift_id,
		"reward_krw": reward,
		"remaining": maxi(0, 3 - int(next.bonus_ads_used)),
		"player": saved.player,
	}
	receipts[key] = res
	if not shift_id.is_empty() and receipts.has(shift_id):
		var rec: Dictionary = receipts[shift_id]
		rec["after_balance"] = int(next.balance_krw)
		if rec.has("bonus_ad"):
			rec["bonus_ad"]["claimed"] = true
			rec["bonus_ad"]["available"] = false
			rec["bonus_ad"]["remaining"] = res.remaining
	return res


func growth_data() -> Dictionary:
	var lv := clampi(int(profile.get("level", 1)), 1, 6)
	var tot_del := int(profile.get("total_delivered", 0))
	var bests: Dictionary = profile.get("growth_bests", {})
	var branches_out: Array = []
	for key: String in ["stamina", "income", "speed", "accuracy"]:
		var meta: Dictionary = Data.GROWTH_GOALS[key]
		var targets: Array = meta.targets
		var best: Variant = bests.get(key, null)
		var steps: Array = []
		var achieved_lv := 0
		for t: Variant in targets:
			var ok := false
			if best != null:
				if str(meta.better) == "lower":
					ok = float(best) <= float(t)
				else:
					ok = float(best) >= float(t)
			if ok:
				achieved_lv += 1
			steps.append({"target": t, "achieved": ok})
		branches_out.append({
			"id": key,
			"level": achieved_lv,
			"best": best,
			"steps": steps,
		})
	var next_target := int(Data.PROMOTIONS[lv].target) if lv < 6 else int(Data.PROMOTIONS[5].target)
	return {
		"player": profile.duplicate(true),
		"promotion": {
			"level": lv,
			"rank": str(profile.get("rank", Data.RANKS[lv - 1])),
			"delivered": tot_del,
			"next_level": mini(6, lv + 1),
			"next_rank": Data.RANKS[mini(5, lv)],
			"target": next_target,
			"top_challenge": Data.TOP_CHALLENGE.duplicate(true),
			"top_challenge_cleared": bool(profile.get("top_challenge_cleared", lv >= 6)),
		},
		"branches": branches_out,
	}


func prepare_shift_plan(mode: String, total_time_ms: int, seed_override := -1) -> Dictionary:
	var lv := clampi(int(profile.get("level", 1)), 1, 6)
	var seed_val := seed_override if seed_override >= 0 else (int(Time.get_ticks_usec()) & 0x7FFFFFFF)
	var boards: Array = []
	if mode == "integrated":
		boards.append(ShiftRules.sorting_board_for(seed_val, lv, mode, 0))
		boards.append(ShiftRules.sorting_board_for(seed_val, lv, mode, 1))
	elif mode == "sorting_only":
		boards.append(ShiftRules.sorting_board_for(seed_val, lv, mode, 0))
	var out_plan: Array = []
	if mode in ["outbound_only", "integrated"]:
		out_plan = ShiftRules.outbound_plan_for(seed_val, total_time_ms, mode)
	return {
		"seed": seed_val,
		"level": lv,
		"sorting_boards": boards,
		"outbound_plan": out_plan,
		"belt_config": {"min_gap_ms": ShiftRules.OUTBOUND_MIN_GAP_MS},
		"drop_timing": {"return_ms": ShiftRules.DROP_RETURN_MS, "per_item_ms": ShiftRules.DROP_PER_ITEM_MS},
	}


func link_google(email := "worker@gmail.com") -> Dictionary:
	if scenario == "google_failure":
		scenario = ""
		return {"error": "google_failed"}
	var next := profile.duplicate(true)
	next.google_linked = true
	next.google_email = email
	return _commit(next)


func restore_google(email := "worker@gmail.com") -> Dictionary:
	if scenario == "account_not_linked":
		scenario = ""
		return {"error": "ACCOUNT_NOT_LINKED"}
	var next := profile.duplicate(true)
	next.google_linked = true
	next.google_email = email
	if str(next.get("name", "")).is_empty():
		next.name = "복원사원"
		next.registered = true
	return _commit(next)


func delete_account(confirm: String) -> Dictionary:
	if confirm != "DELETE":
		return {"error": "invalid_confirm"}
	if scenario == "delete_failure":
		scenario = ""
		return {"error": "save"}
	if FileAccess.file_exists(store.path):
		DirAccess.remove_absolute(store.path)
	receipts.clear()
	pending_settlement.clear()
	profile = _snapshot("")
	return {"deleted": true, "player": profile.duplicate(true)}


# --- Common Async Interface (1:1 parity with HttpApi so all pages call one unified API) ---

func is_remote() -> bool:
	return false


func bootstrap_async() -> Dictionary:
	return bootstrap()


func register_async(nickname: String, _is_rename := false) -> Dictionary:
	return register(nickname)


func select_photo_async(photo_id: String) -> Dictionary:
	return select_photo(photo_id)


func fetch_lobby_async() -> Dictionary:
	return {"player": profile.duplicate(true), "active_shift": null, "unclaimed_ad_rewards": []}


func fetch_badge_async() -> Dictionary:
	return {"player": profile.duplicate(true)}


func fetch_locker_async() -> Dictionary:
	return {"player": profile.duplicate(true)}


func buy_gear_async(item_id: String) -> Dictionary:
	return buy_gear(item_id)


func equip_async(equipped_ids: Array) -> Dictionary:
	if not Gear.valid(equipped_ids, int(profile.get("level", 1))):
		return {"error": "invalid"}
	if scenario == "gear_failure":
		scenario = ""
		return {"error": "save"}
	var next := profile.duplicate(true)
	next.equipped_ids = equipped_ids.duplicate()
	return _commit(next)


func fetch_briefing_async() -> Dictionary:
	return {"player": profile.duplicate(true)}


func fetch_pantry_async() -> Dictionary:
	refresh_rest_day()
	return {"player": profile.duplicate(true), "water": water_state()}


func purchase_snack_async(product_id: String, key: String) -> Dictionary:
	return purchase(product_id, key)


func query_operation_async(key: String) -> Dictionary:
	return transaction(key)


func rest_async(amount_pct: int, outcome: String, key: String) -> Dictionary:
	return rest(amount_pct, outcome, key)


func fetch_rankings_async(category: String, weekly: bool, _cursor := "") -> Dictionary:
	return {"rows": ranking_category(category, weekly), "next_cursor": "", "my_rank": {}}


func fetch_growth_async() -> Dictionary:
	return growth_data()


func settle_shift_async(summary: Dictionary) -> Dictionary:
	return settle_shift(summary)


func resolve_pending_settlement_async() -> Dictionary:
	return resolve_pending_settlement()


func claim_result_bonus_async(shift_id: String, key: String) -> Dictionary:
	return claim_result_bonus(shift_id, key)


func link_google_async(email := "worker@gmail.com") -> Dictionary:
	return link_google(email)


func restore_google_async(email := "worker@gmail.com") -> Dictionary:
	return restore_google(email)


func delete_account_async(confirm: String) -> Dictionary:
	return delete_account(confirm)


func record_shift_event(_shift_id: String, _ev: Dictionary) -> void:
	pass


func flush_shift_checkpoints(_shift_id: String, _client_cp := {}) -> void:
	pass


func has_pending_settlement() -> bool:
	return not pending_settlement.is_empty()


func resolve_pending_settlement() -> Dictionary:
	query_count += 1
	if pending_settlement.is_empty():
		return {"error": "none"}
	if scenario in ["settle_failure", "settle_pending"]:
		return {
			"shift_id": str(pending_settlement.get("shift_id", "")),
			"settled": false,
			"pending": true,
			"player": profile.duplicate(true),
		}
	var pending := pending_settlement.duplicate(true)
	pending_settlement.clear()
	return settle_shift(pending)
