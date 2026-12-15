extends RefCounted

static func valid_name(value: String) -> bool:
	if value.length() < 2 or value.length() > 8:
		return false
	for c in value:
		if not (("가" <= c and c <= "힣") or ("A" <= c and c <= "Z")
				or ("a" <= c and c <= "z") or ("0" <= c and c <= "9")):
			return false
	return true


static func can_work(health: int) -> bool:
	return health >= 30


static func battery_color(health: int) -> Color:
	if health <= 10:
		return Color("ed4839")
	return Color("24b99b") if can_work(health) else Color("ff8822")


static func won(amount: int) -> String:
	var digits := str(amount)
	var index := digits.length() - 3
	while index > 0:
		digits = digits.insert(index, ",")
		index -= 3
	return "₩" + digits
