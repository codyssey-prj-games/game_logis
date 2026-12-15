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
	for id in ids:
		var effect: String = Data.EFFECTS[id[0]]
		if amounts.get(id) == null or out.get(effect, 0) == null:
			out[effect] = null
		else:
			out[effect] = out.get(effect, 0) + amounts[id]
	return out
