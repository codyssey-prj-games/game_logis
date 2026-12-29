extends RefCounted

static func valid_name(value: String) -> bool:
	if value.length() < 2 or value.length() > 8:
		return false
	for c in value:
		if not (("가" <= c and c <= "힣") or ("A" <= c and c <= "Z")
				or ("a" <= c and c <= "z") or ("0" <= c and c <= "9")):
			return false
	return true


const MAX_HP_U := 1000000
const MIN_WORK_HP_U := 300000


static func hp_display_pct(health_u: int) -> int:
	return clampi(int(floor(float(health_u) / 10000.0)), 0, 100)


static func can_work(health: int) -> bool:
	return health >= 30


static func can_work_u(health_u: int) -> bool:
	return health_u >= MIN_WORK_HP_U


static func can_work_player(player: Dictionary) -> bool:
	if player.has("health_u") and player.health_u != null:
		var hp_u := int(player.health_u)
		if player.has("health_pct") and player.health_pct != null and hp_display_pct(hp_u) != int(player.health_pct):
			return can_work(int(player.health_pct))
		return can_work_u(hp_u)
	return can_work(int(player.get("health_pct", 0)))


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
	return lv <= clampi(level, 1, 6) and photo_id[1] in ["A", "B", "C"]


static func lobby_pose(health: int, celebrate_until: int, idle_pose_until: int, now: int) -> String:
	if not can_work(health):
		return "lobby.p01"
	if celebrate_until > now:
		return "lobby.p02"
	if idle_pose_until > now:
		return "lobby.p03"
	return "lobby.room"
