extends RefCounted

const Data := preload("res://data/mock_catalog.gd")


static func limit(level: int) -> int:
	return 2 if level < 3 else (3 if level < 5 else 4)


static func valid(ids: Array, level: int) -> bool:
	if ids.size() > limit(level):
		return false
	var seen := {}
	for id in ids:
		if not id is String or not Data.GEAR.has(id):
			return false
		var slot: String = id if id[0] == "T" else id[0]
		if seen.has(slot):
			return false
		seen[slot] = true
	return seen.has("G")


static func change(ids: Array, level: int, id: String, replace := "") -> Dictionary:
	if not Data.GEAR.has(id):
		return {"error":"invalid"}
	var next := ids.duplicate()
	if next.has(id):
		if id != "G00":
			next.erase(id)
			if id[0] == "G":
				next.append("G00")
	else:
		if id[0] != "T":
			for current in ids:
				if current[0] == id[0]:
					next.erase(current)
		if next.size() >= limit(level):
			if not next.has(replace) or replace.begins_with("G"):
				return {"error":"limit"}
			next.erase(replace)
		next.append(id)
	return {"ids":next} if valid(next, level) else {"error":"invalid"}


static func totals(ids: Array, amounts: Dictionary) -> Dictionary:
	var out := {}
	for id: Variant in ids:
		var sid := str(id)
		var effect: String = Data.EFFECTS[sid[0]]
		if amounts.get(sid) == null or out.get(effect, 0) == null:
			out[effect] = null
		else:
			out[effect] = out.get(effect, 0) + int(amounts[sid])
	return out


static func summary_totals(ids: Array) -> Dictionary:
	var time := 0
	var stamina := 0
	var capacity := 0
	var has_time_unknown := false
	var has_stamina_unknown := false
	var has_capacity_unknown := false
	for id: Variant in ids:
		var sid := str(id)
		if not Data.GEAR.has(sid):
			continue
		var amt: Variant = Data.gear_amount(sid)
		var cat: String = sid[0]
		if cat in ["H", "F"]:
			if amt == null:
				has_time_unknown = true
			else:
				time += int(amt)
		elif cat in ["G", "S"]:
			if amt == null:
				has_stamina_unknown = true
			else:
				stamina += int(amt)
		elif cat == "T":
			if amt == null:
				has_capacity_unknown = true
			else:
				capacity += int(amt)
	return {
		"time": mini(12, time),
		"stamina": mini(24, stamina),
		"capacity": mini(6, capacity),
		"time_unknown": has_time_unknown,
		"stamina_unknown": has_stamina_unknown,
		"capacity_unknown": has_capacity_unknown,
	}


static func time_bonus(ids: Array) -> int:
	return int(summary_totals(ids).time)


static func stamina_bonus(ids: Array) -> int:
	return int(summary_totals(ids).stamina)


static func capacity_bonus(ids: Array) -> int:
	return int(summary_totals(ids).capacity)


static func effect_text(id: String) -> String:
	if id == "G00":
		return "기본 착장"
	var amt: Variant = Data.gear_amount(id)
	if amt == null:
		return "효과 협의 중"
	match id[0]:
		"H", "F":
			return "시간 +%d초" % int(amt)
		"G", "S":
			return "체력 소모 %d%% 감소" % int(amt)
		"T":
			return "한 번에 +%d개" % int(amt)
		_:
			return "효과 협의 중"


static func contributors(ids: Array, effect_key: String) -> Array:
	var cats: Array = ["H", "F"] if effect_key == "time" else (
			["G", "S"] if effect_key == "stamina" else ["T"])
	var out := []
	for id: Variant in ids:
		var sid := str(id)
		if sid.length() >= 1 and sid[0] in cats:
			out.append(sid)
	return out
