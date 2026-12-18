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


static func valid_photo(photo_id: String, level: int) -> bool:
	if photo_id.length() != 2:
		return false
	var lv := photo_id[0].to_int()
	if photo_id[0] < "1" or photo_id[0] > "6":
		return false
	if lv > clampi(level, 1, 6):
		return false
	if lv == 1:
		return photo_id[1] == "A"
	return photo_id[1] in ["A", "B", "C"]


static func lobby_pose(health: int, celebrate_until: int, idle_pose_until: int, now: int) -> String:
	if not can_work(health):
		return "lobby.p01"
	if celebrate_until > now:
		return "lobby.p02"
	if idle_pose_until > now:
		return "lobby.p03"
	return "lobby.room"
