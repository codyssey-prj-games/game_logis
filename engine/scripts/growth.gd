extends "res://ui/page.gd"

const BRANCHES := [
	{
		"key": "stamina", "name": "체력",
		"tone": Color("207455"), "wash": Color("d7eee0"),
		"label_pos": Vector2(0.13, 0.08),
		"nodes": [
			{"pos": Vector2(0.37, 0.38), "title": "체력 1단계", "copy": "체력을 아껴 물품 운반하기"},
			{"pos": Vector2(0.13, 0.38), "title": "체력 2단계", "copy": "체력을 아껴 물품 운반하기"},
			{"pos": Vector2(0.13, 0.22), "title": "근지구력", "copy": "40개 운반 시 체력 7칸 이하"},
			{"pos": Vector2(0.37, 0.10), "title": "체력 4단계", "copy": "체력을 아껴 물품 운반하기"},
		],
	},
	{
		"key": "income", "name": "수익",
		"tone": Color("9b6300"), "line": Color("e7a80e"), "wash": Color("ffedb7"),
		"label_pos": Vector2(0.87, 0.08),
		"nodes": [
			{"pos": Vector2(0.63, 0.38), "title": "수익 1단계", "copy": "한 판 급여 목표액 채우기"},
			{"pos": Vector2(0.87, 0.38), "title": "수익 2단계", "copy": "한 판 급여 목표액 채우기"},
			{"pos": Vector2(0.87, 0.22), "title": "수익 3단계", "copy": "한 판 급여 목표액 채우기"},
			{"pos": Vector2(0.63, 0.10), "title": "수익 4단계", "copy": "한 판 급여 목표액 채우기"},
		],
	},
	{
		"key": "speed", "name": "속도",
		"tone": Color("2467ab"), "wash": Color("deedfc"),
		"label_pos": Vector2(0.13, 0.92),
		"nodes": [
			{"pos": Vector2(0.37, 0.62), "title": "속도 1단계", "copy": "목표 시간 안에 물량 처리하기"},
			{"pos": Vector2(0.13, 0.62), "title": "속도 2단계", "copy": "목표 시간 안에 물량 처리하기"},
			{"pos": Vector2(0.13, 0.78), "title": "속도 3단계", "copy": "목표 시간 안에 물량 처리하기"},
			{"pos": Vector2(0.37, 0.90), "title": "속도 4단계", "copy": "목표 시간 안에 물량 처리하기"},
		],
	},
	{
		"key": "accuracy", "name": "정확도",
		"tone": Color("b24c1a"), "wash": Color("ffe5d1"),
		"label_pos": Vector2(0.87, 0.92),
		"nodes": [
			{"pos": Vector2(0.63, 0.62), "title": "정확도 1단계", "copy": "오분류를 줄여 물품 운반하기"},
			{"pos": Vector2(0.87, 0.62), "title": "정확도 2단계", "copy": "오분류를 줄여 물품 운반하기"},
			{"pos": Vector2(0.87, 0.78), "title": "정확도 3단계", "copy": "오분류를 줄여 물품 운반하기"},
			{"pos": Vector2(0.63, 0.90), "title": "정확도 4단계", "copy": "오분류를 줄여 물품 운반하기"},
		],
	},
]

const BRANCH_PROGRESS := {
	1: {"stamina": 1, "income": 1, "speed": 0, "accuracy": 0, "delivered": 12, "goal_req": 25, "done_goals": 1, "req_goals": 2},
	2: {"stamina": 1, "income": 2, "speed": 1, "accuracy": 1, "delivered": 54, "goal_req": 80, "done_goals": 1, "req_goals": 2},
	3: {"stamina": 2, "income": 3, "speed": 2, "accuracy": 1, "delivered": 210, "goal_req": 250, "done_goals": 1, "req_goals": 2},
	4: {"stamina": 3, "income": 3, "speed": 2, "accuracy": 2, "delivered": 420, "goal_req": 500, "done_goals": 2, "req_goals": 3},
	5: {"stamina": 3, "income": 4, "speed": 3, "accuracy": 3, "delivered": 820, "goal_req": 1000, "done_goals": 2, "req_goals": 3},
	6: {"stamina": 4, "income": 4, "speed": 4, "accuracy": 4, "delivered": 1200, "goal_req": 1000, "done_goals": 4, "req_goals": 4},
}

var selected_key := "stamina"
var selected_step := 2
var _progress: Dictionary = {}


func build() -> void:
	$BgArt.draw.connect(_draw_bg)
	$RouteMap/Lines.draw.connect(_draw_lines)
	_apply_chrome()
	refresh()


func _draw_bg() -> void:
	draw_bg_cover($BgArt, "growth.bg")


func _apply_chrome() -> void:
	if not catalog:
		paint($Header, TEAL)
		paint($GoalDetail, PAPER)
		paint($Promotion, Color("edf4e6"))
		return
	var hdr: Texture2D = catalog.texture("growth.header_bar")
	if hdr:
		$Header.add_theme_stylebox_override("panel", Style.surface(hdr))
		$Title.hide()
	if Style.image_button($Back, catalog, "growth.back"):
		$Back.text = ""
	var hub_tex: Texture2D = catalog.texture("growth.hub_czone")
	if hub_tex:
		$RouteMap/Hub.texture = hub_tex
	var ring_tex: Texture2D = catalog.texture("growth.node_selected_ring_v14")
	if ring_tex:
		$RouteMap/SelectedRing.texture = ring_tex
	var gd_tex: Texture2D = catalog.texture("growth.goal_detail_bar")
	if gd_tex:
		$GoalDetail.add_theme_stylebox_override("panel", Style.surface(gd_tex))
	else:
		paint($GoalDetail, PAPER)
	var promo_tex: Texture2D = catalog.texture("growth.promotion_status_bar")
	if promo_tex:
		$Promotion.add_theme_stylebox_override("panel", Style.surface(promo_tex))
	else:
		paint($Promotion, Color("edf4e6"))


func _map_pt(norm: Vector2) -> Vector2:
	var sz: Vector2 = $RouteMap.size
	return Vector2(norm.x * sz.x, norm.y * sz.y)


func _draw_lines() -> void:
	var lines_node: Control = $RouteMap/Lines
	var hub := _map_pt(Vector2(0.5, 0.5))
	var muted := Color("c9c6b9")
	for branch: Dictionary in BRANCHES:
		var key: String = branch.key
		var done_lv := int(_progress.get(key, 0))
		var line_col: Color = branch.get("line", branch.tone)
		var prev := hub
		var nodes: Array = branch.nodes
		for i: int in nodes.size():
			var pt := _map_pt(nodes[i].pos)
			var is_done := (i + 1) <= done_lv
			if is_done:
				lines_node.draw_line(prev, pt, Color(0.17, 0.12, 0.09, 0.22), 14.0, true)
				lines_node.draw_line(prev, pt, line_col, 9.0, true)
			else:
				lines_node.draw_line(prev, pt, muted, 6.0, true)
			prev = pt


func refresh() -> void:
	var player := AppState.player
	var lv := clampi(int(player.get("level", 1)), 1, 6)
	_progress = BRANCH_PROGRESS.get(lv, BRANCH_PROGRESS[1])
	$CurrentRank.text = "Lv.%d  %s" % [lv, str(player.get("rank", Data.RANKS[lv - 1]))]
	# Stat chips (체력·수익·속도·정확도)
	clear_list($StatBar)
	for idx: int in BRANCHES.size():
		var branch: Dictionary = BRANCHES[idx]
		var key: String = branch.key
		var blv := int(_progress.get(key, 0))
		var chip := Panel.new()
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		var chip_tex: Texture2D = catalog.texture("growth.chip_" + key) if catalog else null
		if chip_tex:
			chip.add_theme_stylebox_override("panel", Style.surface(chip_tex))
		else:
			chip.add_theme_stylebox_override("panel", Style.panel(branch.wash, 14, 2))
		put($StatBar, chip, "Chip_" + key, Rect2(idx * 170.6, 0, 158, 66))
		if not chip_tex:
			caption(chip, "Name", Rect2(4, 6, 150, 24), branch.name, 16, branch.tone)
		caption(chip, "Level", Rect2(4, 32, 150, 30), "Lv.%d" % blv, 22, INK)
	# Default selected node: first active node on stamina branch (or 4th if max)
	var default_stamina_step := mini(4, int(_progress.get("stamina", 0)) + 1)
	selected_key = "stamina"
	selected_step = default_stamina_step
	# Route nodes & branch labels
	clear_list($RouteMap/Nodes)
	for branch: Dictionary in BRANCHES:
		var key: String = branch.key
		var done_lv := int(_progress.get(key, 0))
		var tone: Color = branch.tone
		var lbl_pt := _map_pt(branch.label_pos)
		var tag := Panel.new()
		tag.mouse_filter = MOUSE_FILTER_IGNORE
		var tag_box := Style.panel(branch.wash, 14, 2)
		tag_box.border_color = tone
		tag.add_theme_stylebox_override("panel", tag_box)
		put($RouteMap/Nodes, tag, "Label_" + key, Rect2(lbl_pt.x - 42, lbl_pt.y - 16, 84, 32))
		caption(tag, "Text", Rect2(0, 0, 84, 32), branch.name, 17, tone)
		var nodes: Array = branch.nodes
		for i: int in nodes.size():
			var step := i + 1
			var pt := _map_pt(nodes[i].pos)
			var btn := Button.new()
			btn.name = "%s_%d" % [key, step]
			var is_done := step <= done_lv
			var is_active := step == done_lv + 1
			var tex_id := "growth.node_done_" + key if is_done else (
					"growth.node_active_" + key if is_active else "growth.node_locked_v14")
			var tex: Texture2D = catalog.texture(tex_id) if catalog else null
			if tex:
				var s := Style.surface(tex)
				for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
					btn.add_theme_stylebox_override(st, s)
				btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			else:
				Style.button(btn, tone if is_done else (PAPER if is_active else Color("dcd8cc")), is_done)
			if is_done:
				btn.text = "" if tex else "✓"
			else:
				btn.text = str(step)
				var num_col: Color = tone if is_active else Color("7e776d")
				btn.add_theme_font_size_override("font_size", 24 if is_active else 22)
				for col_st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
					btn.add_theme_color_override(col_st, num_col)
			btn.pressed.connect(_select_node.bind(key, step))
			put($RouteMap/Nodes, btn, btn.name, Rect2(pt.x - 34, pt.y - 34, 68, 68))
	$RouteMap/Lines.queue_redraw()
	_sync_selection()
	_sync_promotion(lv)


func _select_node(key: String, step: int) -> void:
	if selected_key == key and selected_step == step:
		return
	AppState.play_sfx("S03")
	selected_key = key
	selected_step = step
	_sync_selection()


func _sync_selection() -> void:
	for branch: Dictionary in BRANCHES:
		if branch.key != selected_key:
			continue
		var done_lv := int(_progress.get(selected_key, 0))
		var info: Dictionary = branch.nodes[selected_step - 1]
		var pt := _map_pt(info.pos)
		$RouteMap/SelectedRing.position = Vector2(pt.x - 42, pt.y - 42)
		$RouteMap/SelectedRing.show()
		var state_text := "달성 완료" if selected_step <= done_lv else (
				"진행 중" if selected_step == done_lv + 1 else "미달성")
		var tone: Color = branch.tone
		$GoalDetail/GoalTitle.text = info.title
		$GoalDetail/GoalTitle.add_theme_color_override("font_color", tone if selected_step <= done_lv + 1 else INK)
		$GoalDetail/StatePill/GoalState.text = state_text
		var pill_bg: Color = branch.wash if selected_step <= done_lv + 1 else Color("ebe6d8")
		var pill_fg: Color = tone if selected_step <= done_lv + 1 else Color("6e665c")
		var pill_style := Style.panel(pill_bg, 14, 2)
		pill_style.border_color = pill_fg
		$GoalDetail/StatePill.add_theme_stylebox_override("panel", pill_style)
		$GoalDetail/StatePill/GoalState.add_theme_color_override("font_color", pill_fg)
		$GoalDetail/GoalCond.text = info.copy
		return


func _sync_promotion(lv: int) -> void:
	var is_top := lv >= 6
	$Promotion/NextRank.visible = not is_top
	$Promotion/Progress.visible = not is_top
	$Promotion/TopRank.visible = is_top
	if is_top:
		$Promotion/TopRank.text = "최고 직급 달성  ·  Lv.6 %s" % Data.RANKS[5]
	else:
		$Promotion/NextRank.text = "다음 직급   Lv.%d %s" % [lv + 1, Data.RANKS[lv]]
		$Promotion/Progress.text = "운반량 %d/%d개   ·   목표 달성 %d/%d종" % [
				int(_progress.delivered), int(_progress.goal_req),
				int(_progress.done_goals), int(_progress.req_goals)]
