extends "res://ui/page.gd"

const BRANCHES := [
	{
		"key": "stamina", "name": "체력",
		"tone": Color("207455"), "wash": Color("d7eee0"),
		"label_pos": Vector2(0.13, 0.08),
		"nodes": [
			{"pos": Vector2(0.37, 0.38), "title": "체력 1단계", "copy": "첫 40개 운반 시 체력 7%p 이하"},
			{"pos": Vector2(0.13, 0.38), "title": "체력 2단계", "copy": "첫 40개 운반 시 체력 6%p 이하"},
			{"pos": Vector2(0.13, 0.22), "title": "근지구력", "copy": "첫 40개 운반 시 체력 5%p 이하"},
			{"pos": Vector2(0.37, 0.10), "title": "체력 4단계", "copy": "첫 40개 운반 시 체력 4%p 이하"},
		],
	},
	{
		"key": "income", "name": "수익",
		"tone": Color("9b6300"), "line": Color("e7a80e"), "wash": Color("ffedb7"),
		"label_pos": Vector2(0.87, 0.08),
		"nodes": [
			{"pos": Vector2(0.63, 0.38), "title": "수익 1단계", "copy": "통합 근무 한 판 급여 ₩100,000 이상"},
			{"pos": Vector2(0.87, 0.38), "title": "수익 2단계", "copy": "통합 근무 한 판 급여 ₩120,000 이상"},
			{"pos": Vector2(0.87, 0.22), "title": "수익 3단계", "copy": "통합 근무 한 판 급여 ₩140,000 이상"},
			{"pos": Vector2(0.63, 0.10), "title": "수익 4단계", "copy": "통합 근무 한 판 급여 ₩160,000 이상"},
		],
	},
	{
		"key": "speed", "name": "속도",
		"tone": Color("2467ab"), "wash": Color("deedfc"),
		"label_pos": Vector2(0.13, 0.92),
		"nodes": [
			{"pos": Vector2(0.37, 0.62), "title": "속도 1단계", "copy": "통합 근무 첫 40개 50초 이하"},
			{"pos": Vector2(0.13, 0.62), "title": "속도 2단계", "copy": "통합 근무 첫 40개 40초 이하"},
			{"pos": Vector2(0.13, 0.78), "title": "속도 3단계", "copy": "통합 근무 첫 40개 30초 이하"},
			{"pos": Vector2(0.37, 0.90), "title": "속도 4단계", "copy": "통합 근무 첫 40개 20초 이하"},
		],
	},
	{
		"key": "accuracy", "name": "정확도",
		"tone": Color("b24c1a"), "wash": Color("ffe5d1"),
		"label_pos": Vector2(0.87, 0.92),
		"nodes": [
			{"pos": Vector2(0.63, 0.62), "title": "정확도 1단계", "copy": "목표 달성 통합 근무 오분류 5회 이하"},
			{"pos": Vector2(0.87, 0.62), "title": "정확도 2단계", "copy": "목표 달성 통합 근무 오분류 3회 이하"},
			{"pos": Vector2(0.87, 0.78), "title": "정확도 3단계", "copy": "목표 달성 통합 근무 오분류 1회 이하"},
			{"pos": Vector2(0.63, 0.90), "title": "정확도 4단계", "copy": "목표 달성 통합 근무 오분류 0회"},
		],
	},
]

var selected_key := "stamina"
var selected_step := 2
var _progress: Dictionary = {}
var _growth_payload: Dictionary = {}
var _branch_map: Dictionary = {}
var _tall_phone := false
var _growth_req := 0


func build() -> void:
	Style.display($Title)
	var vp := get_viewport_rect().size
	_tall_phone = (vp.x / maxf(1.0, vp.y)) < 0.52
	$BgArt.draw.connect(_draw_bg)
	$RouteMap/Lines.draw.connect(_draw_lines)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_responsive_layout()
	_apply_chrome()
	refresh(true)
	if api and api.is_remote():
		_load_remote_growth()


func _load_remote_growth() -> void:
	_growth_req += 1
	var token := _growth_req
	var data: Dictionary = await api.fetch_growth_async()
	if not is_inside_tree() or token != _growth_req or data.has("error"):
		return
	_growth_payload = data
	if data.has("player") and data.player is Dictionary and not data.player.is_empty():
		AppState.apply_player(data.player)
	refresh(true)


func _on_viewport_resized() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	_tall_phone = (vp.x / maxf(1.0, vp.y)) < 0.52
	_apply_responsive_layout()
	_apply_chrome()
	refresh(false)
	$BgArt.queue_redraw()


func _apply_responsive_layout() -> void:
	var safe := safe_canvas()
	if not _tall_phone:
		var top_y := maxf(20.0, safe.position.y + 12.0)
		var bot_end := minf(safe.end.y - 34.0, 1246.0)
		$Header.position = Vector2(25, top_y)
		$Header.size = Vector2(670, 74)
		$Back.position = Vector2(36, top_y + 8.0)
		$Back.size = Vector2(58, 59)
		$Title.position = Vector2(120, top_y + 4.0)
		$Title.size = Vector2(480, 66)
		$Title.add_theme_font_size_override("font_size", 34)
		$CurrentRank.position = Vector2(25, top_y + 82.0)
		$CurrentRank.size = Vector2(670, 34)
		$CurrentRank.add_theme_font_size_override("font_size", 24)
		$StatBar.position = Vector2(25, top_y + 122.0)
		$StatBar.size = Vector2(670, 76)
		var promo_y := bot_end - 94.0
		var detail_y := promo_y - 106.0
		var map_y := top_y + 208.0
		var map_h := maxf(440.0, detail_y - 14.0 - map_y)
		$RouteMap.position = Vector2(25, map_y)
		$RouteMap.size = Vector2(670, map_h)
		$RouteMap/Lines.size = Vector2(670, map_h)
		$RouteMap/Nodes.size = Vector2(670, map_h)
		$RouteMap/Hub.size = Vector2(104, 104)
		$RouteMap/Hub.position = Vector2(335 - 52, map_h * 0.5 - 52)
		$RouteMap/SelectedRing.size = Vector2(84, 84)
		$GoalDetail.position = Vector2(25, detail_y)
		$GoalDetail.size = Vector2(670, 92)
		$GoalDetail/GoalTitle.position = Vector2(24, 12)
		$GoalDetail/GoalTitle.size = Vector2(472, 36)
		$GoalDetail/GoalTitle.add_theme_font_size_override("font_size", 24)
		$GoalDetail/StatePill.position = Vector2(512, 13)
		$GoalDetail/StatePill.size = Vector2(134, 34)
		$GoalDetail/StatePill/GoalState.size = Vector2(134, 34)
		$GoalDetail/StatePill/GoalState.add_theme_font_size_override("font_size", 19)
		$GoalDetail/GoalCond.position = Vector2(24, 50)
		$GoalDetail/GoalCond.size = Vector2(622, 34)
		$GoalDetail/GoalCond.add_theme_font_size_override("font_size", 20)
		$Promotion.position = Vector2(25, promo_y)
		$Promotion.size = Vector2(670, 92)
		$Promotion/NextRank.position = Vector2(24, 12)
		$Promotion/NextRank.size = Vector2(622, 36)
		$Promotion/NextRank.add_theme_font_size_override("font_size", 23)
		$Promotion/Progress.position = Vector2(24, 50)
		$Promotion/Progress.size = Vector2(622, 34)
		$Promotion/Progress.add_theme_font_size_override("font_size", 20)
		$Promotion/TopRank.position = Vector2(24, 16)
		$Promotion/TopRank.size = Vector2(622, 62)
		$Promotion/TopRank.add_theme_font_size_override("font_size", 26)
		return
	var top_y := safe.position.y + 18.0
	var bot_end := safe.end.y - 28.0
	$Header.position = Vector2(25, top_y)
	$Header.size = Vector2(670, 92)
	$Back.position = Vector2(36, top_y + 10.0)
	$Back.size = Vector2(72, 73)
	$Title.position = Vector2(120, top_y + 4.0)
	$Title.size = Vector2(480, 84)
	$Title.add_theme_font_size_override("font_size", 42)
	$CurrentRank.position = Vector2(25, top_y + 100.0)
	$CurrentRank.size = Vector2(670, 44)
	$CurrentRank.add_theme_font_size_override("font_size", 34)
	$StatBar.position = Vector2(25, top_y + 146.0)
	$StatBar.size = Vector2(670, 92)
	var promo_y := bot_end - 128.0
	var detail_y := promo_y - 142.0
	var map_y := top_y + 252.0
	var map_h := maxf(520.0, detail_y - 14.0 - map_y)
	$RouteMap.position = Vector2(25, map_y)
	$RouteMap.size = Vector2(670, map_h)
	$RouteMap/Lines.size = Vector2(670, map_h)
	$RouteMap/Nodes.size = Vector2(670, map_h)
	$RouteMap/Hub.size = Vector2(128, 128)
	$RouteMap/Hub.position = Vector2(335 - 64, map_h * 0.5 - 64)
	$RouteMap/SelectedRing.size = Vector2(104, 104)
	$GoalDetail.position = Vector2(25, detail_y)
	$GoalDetail.size = Vector2(670, 128)
	$GoalDetail/GoalTitle.position = Vector2(24, 16)
	$GoalDetail/GoalTitle.size = Vector2(452, 46)
	$GoalDetail/GoalTitle.add_theme_font_size_override("font_size", 34)
	$GoalDetail/StatePill.position = Vector2(480, 18)
	$GoalDetail/StatePill.size = Vector2(168, 44)
	$GoalDetail/StatePill/GoalState.size = Vector2(168, 44)
	$GoalDetail/StatePill/GoalState.add_theme_font_size_override("font_size", 26)
	$GoalDetail/GoalCond.position = Vector2(24, 68)
	$GoalDetail/GoalCond.size = Vector2(622, 46)
	$GoalDetail/GoalCond.add_theme_font_size_override("font_size", 28)
	$Promotion.position = Vector2(25, promo_y)
	$Promotion.size = Vector2(670, 128)
	$Promotion/NextRank.position = Vector2(24, 16)
	$Promotion/NextRank.size = Vector2(622, 46)
	$Promotion/NextRank.add_theme_font_size_override("font_size", 32)
	$Promotion/Progress.position = Vector2(24, 68)
	$Promotion/Progress.size = Vector2(622, 46)
	$Promotion/Progress.add_theme_font_size_override("font_size", 28)
	$Promotion/TopRank.position = Vector2(24, 22)
	$Promotion/TopRank.size = Vector2(622, 84)
	$Promotion/TopRank.add_theme_font_size_override("font_size", 34)


func _draw_vertical_3slice(ctrl: Control, tex: Texture2D, top_src: float, bot_src: float) -> void:
	var sz := ctrl.size
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var s := sz.x / maxf(1.0, tw)
	var top_dst := minf(top_src * s, sz.y * 0.45)
	var bot_dst := minf(bot_src * s, sz.y * 0.45)
	var mid_dst := maxf(0.0, sz.y - top_dst - bot_dst)
	var mid_src := maxf(1.0, th - top_src - bot_src)
	ctrl.draw_texture_rect_region(tex, Rect2(0, 0, sz.x, top_dst), Rect2(0, 0, tw, top_src))
	if mid_dst > 0.0:
		ctrl.draw_texture_rect_region(tex, Rect2(0, top_dst, sz.x, mid_dst), Rect2(0, top_src, tw, mid_src))
	ctrl.draw_texture_rect_region(tex, Rect2(0, sz.y - bot_dst, sz.x, bot_dst), Rect2(0, th - bot_src, tw, bot_src))


func _draw_bg() -> void:
	draw_bg_cover($BgArt, "growth.bg")


func _apply_chrome() -> void:
	if not catalog:
		paint($Header, TEAL)
		paint($GoalDetail, PAPER)
		paint($Promotion, Color("edf4e6"))
		return
	var hdr: Texture2D = catalog.texture("growth.header_bar")
	if hdr and not _tall_phone:
		$Header.add_theme_stylebox_override("panel", Style.surface(hdr))
		$Title.hide()
	else:
		var hbox := Style.panel(Color("1c5d58"), 18, 3)
		hbox.border_color = INK
		hbox.border_width_bottom = 6
		$Header.add_theme_stylebox_override("panel", hbox)
		$Title.show()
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
		if _tall_phone:
			$GoalDetail.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			if not $GoalDetail.draw.is_connected(_draw_vertical_3slice):
				$GoalDetail.draw.connect(_draw_vertical_3slice.bind($GoalDetail, gd_tex, 48.0, 48.0))
			$GoalDetail.queue_redraw()
		else:
			$GoalDetail.add_theme_stylebox_override("panel", Style.surface(gd_tex))
	else:
		paint($GoalDetail, PAPER)
	var promo_tex: Texture2D = catalog.texture("growth.promotion_status_bar")
	if promo_tex:
		if _tall_phone:
			$Promotion.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			if not $Promotion.draw.is_connected(_draw_vertical_3slice):
				$Promotion.draw.connect(_draw_vertical_3slice.bind($Promotion, promo_tex, 48.0, 48.0))
			$Promotion.queue_redraw()
		else:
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


func refresh(reset_selection := true) -> void:
	var player := AppState.player
	var lv := clampi(int(player.get("level", 1)), 1, 6)
	if not (api and api.is_remote()):
		_growth_payload = api.growth_data() if api and api.has_method("growth_data") else {}
	_branch_map.clear()
	_progress = {
		"stamina": 0, "income": 0, "speed": 0, "accuracy": 0,
		"delivered": int(player.get("total_delivered", 0)),
		"goal_req": int(Data.PROMOTIONS[mini(5, lv)].target),
	}
	for b: Variant in _growth_payload.get("branches", []):
		if b is Dictionary:
			var bid := str(b.get("id", ""))
			_branch_map[bid] = b
			_progress[bid] = int(b.get("level", 0))
	var promo: Dictionary = _growth_payload.get("promotion", {})
	if not promo.is_empty():
		_progress["delivered"] = int(promo.get("delivered", _progress.delivered))
		_progress["goal_req"] = int(promo.get("target", _progress.goal_req))
	$CurrentRank.text = "Lv.%d  %s" % [lv, str(player.get("rank", Data.RANKS[lv - 1]))]
	# Stat chips (체력·수익·속도·정확도) — crisp code card so labels stay large & readable across all 3 resolutions
	clear_list($StatBar)
	var chip_h: float = 92.0 if _tall_phone else 76.0
	for idx: int in BRANCHES.size():
		var branch: Dictionary = BRANCHES[idx]
		var key: String = branch.key
		var blv := int(_progress.get(key, 0))
		var chip := Panel.new()
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		var cbox := Style.panel(branch.wash, 14, 3)
		cbox.border_color = INK
		cbox.border_width_bottom = 6
		chip.add_theme_stylebox_override("panel", cbox)
		put($StatBar, chip, "Chip_" + key, Rect2(idx * 171.67, 0, 155, chip_h))
		caption(chip, "Name", Rect2(4, 8 if _tall_phone else 6, 147, 34 if _tall_phone else 28),
				"● " + branch.name, 25 if _tall_phone else 20, branch.tone)
		caption(chip, "Level", Rect2(4, 44 if _tall_phone else 36, 147, 40 if _tall_phone else 34),
				"Lv.%d" % blv, 32 if _tall_phone else 26, INK)
	# Default selected node: first active node on stamina branch (or 4th if max)
	if reset_selection:
		var default_stamina_step := mini(4, int(_progress.get("stamina", 0)) + 1)
		selected_key = "stamina"
		selected_step = default_stamina_step
	# Route nodes & branch labels
	clear_list($RouteMap/Nodes)
	var tag_w: float = 154.0 if _tall_phone else 132.0
	var tag_h: float = 54.0 if _tall_phone else 46.0
	var node_sz: float = 86.0 if _tall_phone else 68.0
	var node_r: float = node_sz * 0.5
	for branch: Dictionary in BRANCHES:
		var key: String = branch.key
		var done_lv := int(_progress.get(key, 0))
		var tone: Color = branch.tone
		var lbl_pt := _map_pt(branch.label_pos)
		var tag := Panel.new()
		tag.mouse_filter = MOUSE_FILTER_IGNORE
		var tag_box := Style.panel(branch.wash, 22, 3)
		tag_box.border_color = tone
		tag.add_theme_stylebox_override("panel", tag_box)
		put($RouteMap/Nodes, tag, "Label_" + key, Rect2(lbl_pt.x - tag_w * 0.5, lbl_pt.y - tag_h * 0.5, tag_w, tag_h))
		caption(tag, "Text", Rect2(0, 0, tag_w, tag_h), branch.name, 30 if _tall_phone else 25, tone)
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
				var num_sz: int = (34 if is_active else 32) if _tall_phone else (24 if is_active else 22)
				btn.add_theme_font_size_override("font_size", num_sz)
				for col_st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
					btn.add_theme_color_override(col_st, num_col)
			btn.pressed.connect(_select_node.bind(key, step))
			put($RouteMap/Nodes, btn, btn.name, Rect2(pt.x - node_r, pt.y - node_r, node_sz, node_sz))
	$RouteMap/Lines.queue_redraw()
	_sync_selection(false)
	_sync_promotion(lv)


func _select_node(key: String, step: int) -> void:
	if selected_key == key and selected_step == step:
		return
	AppState.play_sfx("S05")
	selected_key = key
	selected_step = step
	_sync_selection(true)


func _sync_selection(animate := true) -> void:
	for branch: Dictionary in BRANCHES:
		if branch.key != selected_key:
			continue
		var done_lv := int(_progress.get(selected_key, 0))
		var info: Dictionary = branch.nodes[selected_step - 1]
		var pt := _map_pt(info.pos)
		var ring_r: float = $RouteMap/SelectedRing.size.x * 0.5
		var target_pos := Vector2(pt.x - ring_r, pt.y - ring_r)
		if animate and $RouteMap/SelectedRing.visible:
			var rtw := $RouteMap/SelectedRing.create_tween()
			rtw.tween_property($RouteMap/SelectedRing, "position", target_pos, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			$RouteMap/SelectedRing.position = target_pos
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
		var cond_text := str(info.copy)
		var binfo: Dictionary = _branch_map.get(selected_key, {})
		var best_val: Variant = binfo.get("best", null)
		if best_val != null:
			var best_str := ""
			match selected_key:
				"stamina":
					best_str = "%.1f%%p" % float(best_val)
				"income":
					best_str = Rules.won(int(best_val))
				"speed":
					best_str = "%.1f초" % float(best_val)
				"accuracy":
					best_str = "%d회" % int(best_val)
			if not best_str.is_empty():
				cond_text += "  ·  최고 %s" % best_str
		$GoalDetail/GoalCond.text = cond_text
		return


func _comma(value: int) -> String:
	return Rules.won(value).trim_prefix("₩")


func _sync_promotion(lv: int) -> void:
	var is_top := lv >= 6
	$Promotion/NextRank.visible = not is_top
	$Promotion/Progress.visible = not is_top
	$Promotion/TopRank.visible = is_top
	if is_top:
		$Promotion/TopRank.text = "최고 직급 달성  ·  Lv.6 %s" % Data.RANKS[5]
	else:
		var promo: Dictionary = _growth_payload.get("promotion", {})
		var promo_target := int(promo.get("target", Data.PROMOTIONS[lv].get("target", _progress.goal_req)))
		var next_rank := str(promo.get("next_rank", Data.RANKS[lv]))
		$Promotion/NextRank.text = "다음 직급   Lv.%d %s" % [lv + 1, next_rank]
		var deliv_str := "누적 운반 %s / %s개" % [_comma(int(_progress.delivered)), _comma(promo_target)]
		if lv == 5:
			var tc: Dictionary = promo.get("top_challenge", Data.TOP_CHALLENGE)
			var cleared := bool(promo.get("top_challenge_cleared", false))
			deliv_str += "  ·  통합 %d개(오분류 ≤%d)%s" % [int(tc.get("delivered", 110)), int(tc.get("max_misses", 5)), " ✓" if cleared else ""]
		$Promotion/Progress.text = deliv_str
