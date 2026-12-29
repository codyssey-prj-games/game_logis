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
const DOCK_ROUTES := ["dock_01", "dock_02"]
const DOCK_LABELS := {"dock_01": "1번 도크", "dock_02": "2번 도크"}
const OUTBOUND_MIN_SPAWN_SEC := 0.50
const OUTBOUND_MIN_GAP_MS := 500
const OUTBOUND_FIRST_JUNCTION_MS := 750
const OUTBOUND_NORMAL_GAP_MS := 1350
const OUTBOUND_RUSH_EVERY := 10
const OUTBOUND_RUSH_GAPS_MS := [720, 720, 720, 1850]
const LEVEL_BOARDS := [
	[5, 5, 5, 5],
	[8, 4, 4, 4],
	[9, 4, 4, 3],
	[10, 4, 3, 3],
	[10, 4, 3, 3],
	[12, 3, 3, 2],
]
const LEVEL_MAIN_CATEGORY := ["", "fruit", "toy", "clothing", "ball", ""]
const SERVER_CATEGORIES := ["fruit", "toy", "clothing", "ball"]
const DROP_RETURN_MS := 100
const DROP_PER_ITEM_MS := 30


static func _imul32(a: int, b: int) -> int:
	var a32 := a & 0xFFFFFFFF
	var b32 := b & 0xFFFFFFFF
	var lo := (a32 & 0xFFFF) * b32
	var hi := (((a32 >> 16) & 0xFFFF) * b32) << 16
	return (lo + hi) & 0xFFFFFFFF


static func server_random(seed_val: int, index: int) -> int:
	var n := ((seed_val & 0xFFFFFFFF) ^ _imul32(index + 1, 0x9e3779b1)) & 0xFFFFFFFF
	n = (n ^ ((n >> 16) & 0xFFFF)) & 0xFFFFFFFF
	n = _imul32(n, 0x21f0aaad)
	n = (n ^ ((n >> 15) & 0x1FFFF)) & 0xFFFFFFFF
	n = _imul32(n, 0x735a2d97)
	n = (n ^ ((n >> 15) & 0x1FFFF)) & 0xFFFFFFFF
	return n & 0xFFFFFFFF


static func engine_category(server_cat: String) -> String:
	return "clothes" if server_cat == "clothing" else server_cat


static func server_category(eng_cat: String) -> String:
	return "clothing" if eng_cat == "clothes" else eng_cat


static func _snake_cells(columns: bool, flip_x: bool, flip_y: bool) -> Array:
	var length := 4 if columns else 5
	var out: Array = []
	for n: int in 20:
		var line := n / length
		var step := n % length
		var at := (length - 1 - step) if (line % 2 == 1) else step
		var cx := line if columns else at
		var cy := at if columns else line
		out.append(Vector2i(4 - cx if flip_x else cx, 3 - cy if flip_y else cy))
	return out


static func sorting_board_for(seed_val: int, level: int, mode: String, batch: int) -> Array:
	var is_integrated := mode == "integrated"
	var golden_idx := int(server_random(seed_val, 8000 + batch) % 20) if is_integrated else -1
	if mode == "sorting_only" and batch == 0:
		var order: Array = SERVER_CATEGORIES.duplicate()
		for i: int in range(order.size() - 1, 0, -1):
			var j := int(server_random(seed_val, batch * 4 + i) % (i + 1))
			var tmp: String = order[i]
			order[i] = order[j]
			order[j] = tmp
		var rows_out: Array = []
		for y: int in 4:
			for x: int in 5:
				rows_out.append({
					"id": "s%d_%d" % [batch, y * 5 + x],
					"category": order[y],
					"x": x, "y": y, "golden": false,
				})
		return rows_out
	var lv := clampi(level, 1, 6)
	var counts: Array = LEVEL_BOARDS[lv - 1]
	var main_cat: String = LEVEL_MAIN_CATEGORY[lv - 1]
	if main_cat.is_empty():
		main_cat = SERVER_CATEGORIES[int(server_random(seed_val, 8100 + batch) % 4)]
	var ordered_cats: Array[String] = [main_cat]
	for c: String in SERVER_CATEGORIES:
		if c != main_cat:
			ordered_cats.append(c)
	var groups: Array = []
	for i: int in 4:
		groups.append({"category": ordered_cats[i], "count": int(counts[i])})
	for i: int in range(3, 0, -1):
		var j := int(server_random(seed_val, 8200 + batch * 4 + i) % (i + 1))
		var tmp: Dictionary = groups[i]
		groups[i] = groups[j]
		groups[j] = tmp
	var shape := server_random(seed_val, 8300 + batch)
	var cells := _snake_cells((shape & 1) == 1, (shape & 2) == 2, (shape & 4) == 4)
	var flat_cats: Array[String] = []
	for g: Dictionary in groups:
		for _k: int in int(g.count):
			flat_cats.append(str(g.category))
	var out: Array = []
	for n: int in 20:
		var pt: Vector2i = cells[n]
		out.append({
			"id": "s%d_%d" % [batch, pt.y * 5 + pt.x],
			"category": flat_cats[n],
			"x": pt.x, "y": pt.y, "golden": (n == golden_idx),
		})
	return out


static func outbound_plan_box(seed_val: int, i: int, mode: String, belt_cfg := {}) -> Dictionary:
	var golden_index := (5 + int(server_random(seed_val, 8400) % 30)) if mode == "integrated" else -1
	var rush_every := int(belt_cfg.get("rush_every", OUTBOUND_RUSH_EVERY))
	var rush_gaps: Array = belt_cfg.get("rush_gaps_ms", OUTBOUND_RUSH_GAPS_MS)
	var turn := i % maxi(1, rush_every)
	var rushing := i >= rush_every and turn < rush_gaps.size()
	var gap_ms: int = OUTBOUND_FIRST_JUNCTION_MS if i == 0 else (
			int(rush_gaps[turn]) if rushing else OUTBOUND_NORMAL_GAP_MS)
	var route: String = DOCK_ROUTES[int(server_random(seed_val, i) % 2)]
	return {
		"id": "b%d" % i,
		"route": route,
		"gap_ms": gap_ms,
		"golden": (i == golden_index),
		"rush": rushing and turn < rush_gaps.size() - 1,
	}


static func outbound_plan_for(seed_val: int, total_time_ms: int, mode: String) -> Array:
	var plan: Array = []
	var offset := 0
	var i := 0
	while true:
		var box := outbound_plan_box(seed_val, i, mode)
		offset += int(box.gap_ms)
		if offset >= total_time_ms * 2:
			break
		box["offset_ms"] = offset
		plan.append(box)
		i += 1
	return plan


static func boosted_gap_ms(gap_ms: int, min_gap_ms := OUTBOUND_MIN_GAP_MS) -> int:
	return maxi(min_gap_ms, int(ceil(float(gap_ms) / 2.0)))


static func belt_due_ms(belt: Dictionary, gap_ms: int, min_gap_ms := OUTBOUND_MIN_GAP_MS) -> int:
	var clock_ms := int(belt.get("clock_ms", 0))
	var rem_ms := int(belt.get("remaining_ms", gap_ms))
	if bool(belt.get("boost", false)):
		var fast := boosted_gap_ms(gap_ms, min_gap_ms)
		return clock_ms + int(ceil(float(rem_ms) * float(fast) / maxf(1.0, float(gap_ms))))
	return clock_ms + rem_ms


static func belt_apply_boost(belt: Dictionary, gap_ms: int, elapsed_ms: int, boost: bool, min_gap_ms := OUTBOUND_MIN_GAP_MS) -> Dictionary:
	var clock_ms := int(belt.get("clock_ms", 0))
	var rem_ms := int(belt.get("remaining_ms", gap_ms))
	var prev_boost := bool(belt.get("boost", false))
	var spent := maxi(0, elapsed_ms - clock_ms)
	var delta_rem := int(floor(float(spent) * float(gap_ms) / maxf(1.0, float(boosted_gap_ms(gap_ms, min_gap_ms))))) if prev_boost else spent
	return {
		"clock_ms": elapsed_ms,
		"remaining_ms": maxi(0, rem_ms - delta_rem),
		"boost": boost,
	}


static func outbound_spawn_interval(base_interval: float, boost_active: bool) -> float:
	var mult := 2.0 if boost_active else 1.0
	return maxf(OUTBOUND_MIN_SPAWN_SEC, base_interval / mult)


static func is_metro_address(addr: String) -> bool:
	return addr == "dock_01" or addr.begins_with("서울") or addr.begins_with("경기") or addr.begins_with("인천")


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


static func carry_stamina_cost_u(count: int, reduction_pct: int, base_u := 2000, item_u := 500) -> int:
	if count <= 0:
		return 0
	var raw := base_u + item_u * count
	return int((raw * (100 - clampi(reduction_pct, 0, 90))) / 100)


static func outbound_stamina_cost_u(reduction_pct: int, outbound_u := 3500) -> int:
	return int((outbound_u * (100 - clampi(reduction_pct, 0, 90))) / 100)


static func mistake_stamina_cost_u(reduction_pct: int, mistake_u := 5000) -> int:
	return int((mistake_u * (100 - clampi(reduction_pct, 0, 90))) / 100)


static func apply_stamina_delta_u(current_u: int, cost_u: int) -> int:
	return clampi(current_u - maxi(0, cost_u), 0, 1000000)


static func carry_stamina_cost(count: int, reduction_pct: int) -> float:
	return float(carry_stamina_cost_u(count, reduction_pct)) / 10000.0


static func outbound_stamina_cost(reduction_pct: int) -> float:
	return float(outbound_stamina_cost_u(reduction_pct)) / 10000.0


static func mistake_stamina_cost(reduction_pct: int) -> float:
	return float(mistake_stamina_cost_u(reduction_pct)) / 10000.0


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
