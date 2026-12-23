extends RefCounted

const METRO_ADDRESSES := [
	"서울 강남구", "서울 마포구", "서울 송파구", "서울 영등포구", "서울 종로구",
	"경기 수원시", "경기 용인시", "경기 성남시", "경기 고양시", "경기 화성시",
	"인천 남동구", "인천 연수구", "인천 부평구",
]

const OTHER_ADDRESSES := [
	"부산 남구", "부산 해운대구", "대구 동구", "대구 수성구", "대전 서구",
	"대전 유성구", "광주 서구", "울산 남구", "강원 춘천시", "충북 청주시",
	"전북 전주시", "경남 창원시", "제주 제주시",
]
const OUTBOUND_MIN_SPAWN_SEC := 0.50


static func outbound_spawn_interval(base_interval: float, boost_active: bool) -> float:
	var mult := 2.0 if boost_active else 1.0
	return maxf(OUTBOUND_MIN_SPAWN_SEC, base_interval / mult)


static func is_metro_address(addr: String) -> bool:
	return addr.begins_with("서울") or addr.begins_with("경기") or addr.begins_with("인천")


static func is_adjacent_8(a: int, b: int, cols: int) -> bool:
	if a < 0 or b < 0 or a == b or cols <= 0:
		return false
	var ar := a / cols
	var ac := a % cols
	var br := b / cols
	var bc := b % cols
	return absi(ar - br) <= 1 and absi(ac - bc) <= 1


static func can_collect_cell(drag_indices: Array, target_idx: int, cols: int) -> bool:
	if target_idx < 0:
		return false
	if drag_indices.is_empty():
		return true
	if drag_indices.has(target_idx):
		return false
	for existing in drag_indices:
		if is_adjacent_8(int(existing), target_idx, cols):
			return true
	return false


static func apply_column_gravity(grid: Array, cols: int, rows: int) -> void:
	if cols <= 0 or rows <= 0 or grid.size() < cols * rows:
		return
	for c: int in cols:
		var write_r := rows - 1
		for r: int in range(rows - 1, -1, -1):
			var idx := r * cols + c
			if grid[idx] != null:
				if write_r != r:
					grid[write_r * cols + c] = grid[idx]
					grid[idx] = null
				write_r -= 1


static func carry_stamina_cost(count: int, reduction_pct: int) -> float:
	if count <= 0:
		return 0.0
	var base := 0.20 + 0.05 * float(count)
	var factor := 1.0 - clampf(float(reduction_pct), 0.0, 90.0) / 100.0
	return base * factor


static func outbound_stamina_cost(reduction_pct: int) -> float:
	var factor := 1.0 - clampf(float(reduction_pct), 0.0, 90.0) / 100.0
	return 0.35 * factor


static func mistake_stamina_cost(reduction_pct: int) -> float:
	var factor := 1.0 - clampf(float(reduction_pct), 0.0, 90.0) / 100.0
	return 0.50 * factor


static func apply_stamina_delta(current: float, cost: float) -> float:
	return clampf(current - maxf(0.0, cost), 0.0, 100.0)


static func resolve_end_reason(gave_up: bool, alcohol_fail: bool, hp_zero: bool, time_up: bool) -> String:
	if gave_up:
		return "give_up"
	if alcohol_fail:
		return "alcohol_gameover"
	if hp_zero:
		return "stamina_zero"
	if time_up:
		return "time_up"
	return "time_up"


static func reason_label(reason: String) -> String:
	match reason:
		"time_up":
			return "시간 마감"
		"stamina_zero":
			return "체력 소진"
		"alcohol_gameover":
			return "음주 근무 오분류"
		"give_up":
			return "근무 포기"
		_:
			return "근무 종료"


static func calculate_wage(stats: Dictionary) -> Dictionary:
	var gave_up := bool(stats.get("gave_up", false))
	var delivered := maxi(0, int(stats.get("delivered", 0)))
	var target := maxi(1, int(stats.get("target", 20)))
	var first_shift := bool(stats.get("first_shift", false))
	var bundle4 := maxi(0, int(stats.get("bundle4_count", 0)))
	var combo5 := maxi(0, int(stats.get("combo5_count", 0)))
	var gold := maxi(0, int(stats.get("gold_count", 0)))
	var wrong := maxi(0, int(stats.get("wrong_count", 0)))
	var base_count := mini(delivered, target)
	var overtime_count := maxi(0, delivered - target)
	var goal_reached := delivered >= target
	if gave_up:
		return {
			"goal_reached": false,
			"base_count": 0,
			"overtime_count": 0,
			"base_pay": 0,
			"goal_bonus": 0,
			"overtime_pay": 0,
			"bundle_bonus": 0,
			"combo_bonus": 0,
			"gold_bonus": 0,
			"wrong_penalty": 0,
			"total": 0,
		}
	var base_pay := base_count * 1000
	var goal_bonus := (5000 if first_shift else 20000) if goal_reached else 0
	var overtime_pay := overtime_count * 1500
	var bundle_bonus := bundle4 * 1000
	var combo_bonus := combo5 * 1000
	var gold_bonus := gold * 3000
	var wrong_penalty := wrong * 2000
	var total := maxi(0, base_pay + goal_bonus + overtime_pay + bundle_bonus + combo_bonus + gold_bonus - wrong_penalty)
	return {
		"goal_reached": goal_reached,
		"base_count": base_count,
		"overtime_count": overtime_count,
		"base_pay": base_pay,
		"goal_bonus": goal_bonus,
		"overtime_pay": overtime_pay,
		"bundle_bonus": bundle_bonus,
		"combo_bonus": combo_bonus,
		"gold_bonus": gold_bonus,
		"wrong_penalty": wrong_penalty,
		"total": total,
	}
