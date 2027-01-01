extends "res://ui/page.gd"

const ShiftRules := preload("res://scripts/shift_rules.gd")
const PauseOverlayScript := preload("res://scripts/pause_overlay.gd")

signal handoff_outbound(carry_state: Dictionary)
signal shift_finished(summary: Dictionary)

const CAT_KEYS := ["fruit", "toy", "clothes", "ball"]
const CAT_LABELS := {"fruit": "과일", "toy": "장난감", "clothes": "옷", "ball": "공"}
const CAT_ITEMS := {
	"fruit": ["sorting.item_fruit_apple", "sorting.item_fruit_grapes", "sorting.item_fruit_watermelon"],
	"toy": ["sorting.item_toy_bear", "sorting.item_toy_duck", "sorting.item_toy_robot"],
	"clothes": ["sorting.item_cloth_tshirt", "sorting.item_cloth_jeans", "sorting.item_cloth_dress"],
	"ball": ["sorting.item_ball_soccer", "sorting.item_ball_basketball", "sorting.item_ball_tennis"],
}
const BAY_X_FRAC := [0.142, 0.381, 0.620, 0.858]

var plan := {}
var _tall_phone := false
var _shift_id := ""
var _mode := "sort_only" # sort_only | integrated
var _target := 20
var _sort_goal := 20
var _time_left := 30.0
var _elapsed := 0.0
var _health_pct := 75.0
var _start_health := 75.0
var _used_health := 0.0
var _stamina_reduction := 0
var _max_bundle_cap := 6
var _alcohol_risk := false
var _first_shift := false
var _overtime := false
var _overtime_round := 0
var _paused := false
var _finished := false
var _in_handoff := false

# Stats
var _delivered := 0
var _bundle4_count := 0
var _gold_count := 0
var _wrong_count := 0
var _max_bundle := 0

# Grid (5x4)
var _cols := 5
var _rows := 4
var _grid: Array = [] # Dictionary or null
var _cell_rects: Array = [] # Rect2 in local coordinates of self
var _dragging := false
var _drag_cat := ""
var _drag_indices: Array[int] = []
var _drag_pos := Vector2.ZERO
var _last_drag_pos := Vector2.ZERO
var _drag_pointer_id := -99
var _drag_tilt_ref_x := 0.0
var _hovered_truck := -1

# Trucks
var _truck_counts := [0, 0, 0, 0]
var _truck_nodes: Array = []
var _truck_rects: Array = []
var _truck_beds: Array = []
var _truck_pills: Array = []
var _truck_departing := [false, false, false, false]
var _truck_tweens: Array = [null, null, null, null]
var _banner_tween: Tween
var _restock_hold := false
var _last_timer_sec := -1
var _truck_top_y := 830.0
var _level := 1
var _seed := 0
var _sorting_boards: Array = []
var _board_number := 0
var _drop_ready_ms := 0
var _drop_return_ms := ShiftRules.DROP_RETURN_MS
var _drop_per_item_ms := ShiftRules.DROP_PER_ITEM_MS
var _first40_ms := 0
var _first40_hp := 0.0
var _first40_hp_u := 0
var _health_u := 750000
var _start_health_u := 750000
var _used_health_u := 0
var _total_time_ms := 30000
var _elapsed_ms := 0
var _last_event_ms := 0
var _pause_elapsed_ms := 0
var _seq := 0
var _wave_drops := 0
var _unflushed_events := 0
var _last_flush_ticks := 0
var _stamina_base_u := 2000
var _stamina_item_u := 500
var _stamina_mistake_u := 5000
var _events: Array = []

# UI Nodes
var _hud: Control
var _goal_lbl: Label
var _timer_lbl: Label
var _hp_lbl: Label
var _prog_fill: TextureRect
var _hp_fill: TextureRect
var _sound_btn: Button
var _pause_btn: Button
var _table_rect := Rect2(26, 174, 668, 594)
var _table_wrap: Control
var _stencil: TextureRect
var _slots_layer: Control
var _trail_line: Line2D
var _drag_cluster: Control
var _drag_cluster_tween: Tween
var _bubble: Control
var _bubble_bg: TextureRect
var _bubble_lbl: Label
var _guide_wrap: Control
var _guide_hand: TextureRect
var _guide_bar: Panel
var _guide_lbl: Label
var _banner: Control
var _banner_bg: TextureRect
var _banner_lbl: Label
var _fx_layer: Control
var _pause_overlay: Control
var _rng := RandomNumberGenerator.new()
var _cargo_outline_mat: ShaderMaterial


func configure(p: Dictionary) -> void:
	plan = p.duplicate(true)


func build() -> void:
	_rng.randomize()
	var vp := get_viewport_rect().size
	_tall_phone = (vp.x / maxf(1.0, vp.y)) < 0.52
	$BgArt.draw.connect(_draw_bg)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_init_state()
	_build_layout()
	_spawn_wave(true)
	_refresh_hud()
	AppState.play_bgm("B02")


func _on_viewport_resized() -> void:
	if not is_inside_tree() or _hud == null:
		return
	var vp := get_viewport_rect().size
	_tall_phone = (vp.x / maxf(1.0, vp.y)) < 0.52
	var safe := safe_canvas()
	var top_y: float = (safe.position.y + 28.0) if _tall_phone else maxf(14.0, safe.position.y + 14.0)
	var bot_y: float = (safe.end.y - 96.0) if _tall_phone else minf(safe.end.y - 76.0, 1204.0)
	_hud.position.y = top_y
	_goal_lbl.add_theme_font_size_override("font_size", 26 if _tall_phone else 23)
	_timer_lbl.add_theme_font_size_override("font_size", 28 if _tall_phone else 25)
	_hp_lbl.add_theme_font_size_override("font_size", 22 if _tall_phone else 20)
	var tbl_top := top_y + 144.0
	var truck_w := 226.0
	var truck_h := 377.0
	var truck_top := bot_y - truck_h - 2.0
	_truck_top_y = truck_top
	var max_tbl_h := maxf(240.0, truck_top - tbl_top - 8.0)
	var max_tbl_w := 688.0
	var pad_tbl := 104.0
	var cell := floorf(minf((max_tbl_w - pad_tbl) / float(_cols), (max_tbl_h - pad_tbl) / float(_rows)))
	var fit_w := cell * float(_cols) + pad_tbl
	var fit_h := cell * float(_rows) + pad_tbl
	_table_rect = Rect2((720.0 - fit_w) * 0.5, tbl_top + (max_tbl_h - fit_h) * 0.5, fit_w, fit_h)
	_table_wrap.position = _table_rect.position
	_table_wrap.size = _table_rect.size
	var frame_node: Control = _table_wrap.get_node_or_null("Frame")
	if frame_node:
		frame_node.size = _table_rect.size
	_stencil.position = Vector2(54, 46)
	_stencil.size = Vector2(_table_rect.size.x - 108.0, _table_rect.size.y - 92.0)
	var grid_w := cell * float(_cols)
	var grid_h := cell * float(_rows)
	var ox := _table_rect.position.x + (_table_rect.size.x - grid_w) * 0.5
	var oy := _table_rect.position.y + (_table_rect.size.y - grid_h) * 0.5
	_cell_rects.clear()
	for idx: int in (_cols * _rows):
		var r := idx / _cols
		var c := idx % _cols
		_cell_rects.append(Rect2(ox + c * cell + 3.0, oy + r * cell + 3.0, cell - 6.0, cell - 6.0))
	_render_grid()
	var canvas_bays := stage_canvas()
	for i: int in _truck_nodes.size():
		var cx: float = canvas_bays.position.x + canvas_bays.size.x * BAY_X_FRAC[i]
		var rect := Rect2(cx - truck_w * 0.5, truck_top, truck_w, truck_h)
		_truck_rects[i] = rect
		if not _truck_departing[i]:
			_truck_nodes[i].position = rect.position
	_guide_bar.position.y = bot_y - 4.0
	_banner.position.y = _table_rect.position.y - 26.0
	if _guide_wrap.visible:
		_show_first_guide()
	$BgArt.queue_redraw()


func _draw_bg() -> void:
	var tex: Texture2D = catalog.texture("sorting.bg_sorting_warehouse_v2_3x4") if catalog else null
	if not tex:
		draw_bg_cover($BgArt, "sorting.bg_sorting_warehouse_v2_3x4")
		return
	# Split warehouse floor (0..1930) and asphalt parking bay (1930..2560) so curb aligns right behind truck tops across all 3 resolutions
	var canvas := stage_canvas()
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var curb_src := 1930.0
	var curb_dst := _truck_top_y + 16.0
	var dst_w := canvas.size.x
	var scale_x := dst_w / tw
	var top_h := maxf(10.0, curb_dst - canvas.position.y)
	var src_top_h := minf(curb_src, top_h / scale_x)
	var src_top_y := curb_src - src_top_h
	$BgArt.draw_texture_rect_region(tex, Rect2(canvas.position.x, canvas.position.y, dst_w, top_h),
			Rect2(0, src_top_y, tw, src_top_h))
	var bot_h := maxf(10.0, canvas.end.y - curb_dst)
	$BgArt.draw_texture_rect_region(tex, Rect2(canvas.position.x, curb_dst, dst_w, bot_h),
			Rect2(0, curb_src, tw, th - curb_src))


func _init_state() -> void:
	_shift_id = str(plan.get("shift_id", "shift_%d" % Time.get_ticks_msec()))
	_mode = str(plan.get("mode", "sort_only"))
	_target = maxi(1, int(plan.get("target", 20)))
	_sort_goal = maxi(1, int(plan.get("sort_goal", _target)))
	_total_time_ms = int(plan.get("total_time_ms", int(round(maxf(5.0, float(plan.get("duration", 30.0))) * 1000.0))))
	_time_left = float(_total_time_ms) / 1000.0
	if plan.has("health_u"):
		_start_health_u = clampi(int(plan.health_u), 0, Rules.MAX_HP_U)
	elif AppState.player.has("health_u") and not plan.has("health_pct"):
		_start_health_u = clampi(int(AppState.player.health_u), 0, Rules.MAX_HP_U)
	else:
		_start_health_u = clampi(int(round(float(plan.get("health_pct", AppState.player.get("health_pct", 75))) * 10000.0)), 0, Rules.MAX_HP_U)
	_health_u = _start_health_u
	_start_health = float(_start_health_u) / 10000.0
	_health_pct = _start_health
	_used_health_u = 0
	_used_health = 0.0
	var scost: Dictionary = plan.get("stamina_cost", {})
	if not scost.is_empty():
		_stamina_base_u = int(scost.get("sorting_base_u", 2000))
		_stamina_item_u = int(scost.get("sorting_item_u", 500))
		_stamina_mistake_u = int(scost.get("mistake_u", 5000))
	_stamina_reduction = int(plan.get("stamina_reduction", 0))
	_max_bundle_cap = clampi(6 + int(plan.get("capacity_bonus", 0)), 6, 12)
	_alcohol_risk = bool(plan.get("alcohol_risk", false))
	_first_shift = bool(plan.get("first_shift", false))
	_level = clampi(int(plan.get("level", AppState.player.get("level", 1))), 1, 6)
	_seed = int(plan.get("seed", int(Time.get_ticks_usec()) & 0x7FFFFFFF))
	_sorting_boards = plan.get("sorting_boards", []).duplicate(true)
	_board_number = 0
	var dt: Dictionary = plan.get("drop_timing", {})
	if not dt.is_empty():
		_drop_return_ms = int(dt.get("return_ms", ShiftRules.DROP_RETURN_MS))
		_drop_per_item_ms = int(dt.get("per_item_ms", ShiftRules.DROP_PER_ITEM_MS))
	_drop_ready_ms = 0
	_first40_ms = 0
	_first40_hp = 0.0
	_first40_hp_u = 0
	_elapsed_ms = 0
	_last_event_ms = 0
	_pause_elapsed_ms = 0
	_seq = int(plan.get("accepted_seq", 0))
	_wave_drops = 0
	_unflushed_events = 0
	_last_flush_ticks = Time.get_ticks_msec()
	_events.clear()


func _build_layout() -> void:
	var safe := safe_canvas()
	var top_y: float = (safe.position.y + 28.0) if _tall_phone else maxf(14.0, safe.position.y + 14.0)
	var bot_y: float = (safe.end.y - 96.0) if _tall_phone else minf(safe.end.y - 76.0, 1204.0)

	# --- Top HUD (1760x340 -> 688x133) ---
	_hud = Control.new()
	_hud.name = "Hud"
	put(self, _hud, "Hud", Rect2(16, top_y, 688, 134))
	var hud_bg := TextureRect.new()
	hud_bg.texture = catalog.texture("sorting.ui_sort_hud_panel") if catalog else null
	hud_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud_bg.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, hud_bg, "Bg", Rect2(0, 0, 688, 134))

	_goal_lbl = caption(_hud, "Goal", Rect2(26, 12, 236, 44), "목표 0 / %d" % _sort_goal, 26 if _tall_phone else 23, INK)
	_goal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.display(_goal_lbl)
	_timer_lbl = caption(_hud, "Timer", Rect2(268, 12, 168, 44), "00:30", 28 if _tall_phone else 25, Color("14535a"))
	Style.display(_timer_lbl)

	# Progress bar inside HUD
	var ptrack := TextureRect.new()
	ptrack.texture = catalog.texture("sorting.ui_sort_progress_track") if catalog else null
	ptrack.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ptrack.stretch_mode = TextureRect.STRETCH_SCALE
	ptrack.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, ptrack, "ProgTrack", Rect2(26, 58, 412, 20))
	_prog_fill = TextureRect.new()
	_prog_fill.texture = catalog.texture("sorting.ui_sort_progress_fill_normal") if catalog else null
	_prog_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_prog_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_prog_fill.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, _prog_fill, "ProgFill", Rect2(28, 60, 0, 16))

	# HP bar inside HUD
	var htrack := TextureRect.new()
	htrack.texture = catalog.texture("outbound.ui_ingame_hp_track") if catalog else null
	htrack.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	htrack.stretch_mode = TextureRect.STRETCH_SCALE
	htrack.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, htrack, "HpTrack", Rect2(26, 88, 326, 26))
	_hp_fill = TextureRect.new()
	_hp_fill.texture = catalog.texture("outbound.ui_ingame_hp_fill_normal") if catalog else null
	_hp_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hp_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_hp_fill.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, _hp_fill, "HpFill", Rect2(28, 90, 322, 22))
	_hp_lbl = caption(_hud, "HpLbl", Rect2(358, 84, 96, 34), "75%", 22 if _tall_phone else 20, INK)

	# Alcohol warning icon if active
	if _alcohol_risk and catalog:
		var a19 := TextureRect.new()
		a19.texture = catalog.texture("pantry.alcohol_19")
		a19.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		a19.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		a19.mouse_filter = MOUSE_FILTER_IGNORE
		put(_hud, a19, "Alcohol19", Rect2(458, 36, 56, 56))

	# Sound & Pause buttons (176x176 -> 68x68)
	_sound_btn = Button.new()
	_sound_btn.pressed.connect(_toggle_sound)
	put(_hud, _sound_btn, "Sound", Rect2(524, 30, 68, 68))
	_sync_sound_btn()

	_pause_btn = Button.new()
	if catalog and Style.image_button(_pause_btn, catalog, "outbound.btn_pause"):
		_pause_btn.text = ""
	else:
		Style.button(_pause_btn, PAPER)
		_pause_btn.text = "Ⅱ"
	_pause_btn.pressed.connect(_open_pause)
	put(_hud, _pause_btn, "Pause", Rect2(602, 30, 68, 68))

	# --- Wood Table (NinePatchRect, patch_margin=44) — cards comfortably inside inner wood border ---
	var tbl_top := top_y + 144.0
	var truck_w := 226.0
	var truck_h := 377.0
	var truck_top := bot_y - truck_h - 2.0
	_truck_top_y = truck_top
	var max_tbl_h := truck_top - tbl_top - 8.0
	var max_tbl_w := 688.0
	var pad_tbl := 104.0
	var cell := floorf(minf((max_tbl_w - pad_tbl) / float(_cols), (max_tbl_h - pad_tbl) / float(_rows)))
	var fit_w := cell * float(_cols) + pad_tbl
	var fit_h := cell * float(_rows) + pad_tbl
	var fit_x := (720.0 - fit_w) * 0.5
	var fit_y := tbl_top + (max_tbl_h - fit_h) * 0.5
	_table_rect = Rect2(fit_x, fit_y, fit_w, fit_h)
	$BgArt.queue_redraw()

	_table_wrap = Control.new()
	_table_wrap.name = "TableWrap"
	_table_wrap.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _table_wrap, "TableWrap", _table_rect)

	var table_np := NinePatchRect.new()
	table_np.texture = catalog.texture("sorting.ui_wood_table_frame_9slice") if catalog else null
	table_np.patch_margin_left = 44
	table_np.patch_margin_top = 44
	table_np.patch_margin_right = 44
	table_np.patch_margin_bottom = 44
	table_np.mouse_filter = MOUSE_FILTER_IGNORE
	put(_table_wrap, table_np, "Frame", Rect2(Vector2.ZERO, _table_rect.size))

	_stencil = TextureRect.new()
	_stencil.texture = catalog.texture("sorting.bg_sorting_hidden_reveal") if catalog else null
	_stencil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stencil.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_stencil.modulate = Color(1, 1, 1, 0.35)
	_stencil.mouse_filter = MOUSE_FILTER_IGNORE
	_stencil.visible = false
	put(_table_wrap, _stencil, "Stencil", Rect2(54, 46, _table_rect.size.x - 108, _table_rect.size.y - 92))

	_slots_layer = Control.new()
	_slots_layer.name = "Slots"
	_slots_layer.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _slots_layer, "Slots", Rect2(0, 0, 720, 1280))

	# --- 4 Bottom Trucks (384x640 -> 226x377, centered in background parking bays across all 3 resolutions) ---
	_truck_nodes.clear()
	_truck_rects.clear()
	_truck_beds.clear()
	_truck_pills.clear()
	var canvas_bays := stage_canvas()
	for i: int in 4:
		var cat_key: String = CAT_KEYS[i]
		var tw := truck_w
		var th := truck_h
		var cx: float = canvas_bays.position.x + canvas_bays.size.x * BAY_X_FRAC[i]
		var rect := Rect2(cx - tw * 0.5, truck_top, tw, th)
		_truck_rects.append(rect)

		var twrap := Control.new()
		twrap.name = "Truck_" + cat_key
		twrap.mouse_filter = MOUSE_FILTER_IGNORE
		put(self, twrap, twrap.name, rect)

		var timg := TextureRect.new()
		timg.texture = catalog.texture("sorting.truck_sort_empty_" + cat_key) if catalog else null
		timg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		timg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		timg.mouse_filter = MOUSE_FILTER_IGNORE
		put(twrap, timg, "Body", Rect2(0, 0, tw, th))

		# Dynamic bed_rect from Design/README: Rect2(90, 58, 204, 337) on 384x640
		var bed := Control.new()
		bed.name = "Bed"
		bed.clip_contents = true
		bed.mouse_filter = MOUSE_FILTER_IGNORE
		var sx := tw / 384.0
		var sy := th / 640.0
		put(twrap, bed, "Bed", Rect2(90.0 * sx, 58.0 * sy, 204.0 * sx, 337.0 * sy))
		_truck_beds.append(bed)

		# Category medallion badge straddling cargo-bed bottom & cab top
		var cbadge := TextureRect.new()
		cbadge.texture = catalog.texture("sorting.icon_cat_badge_" + cat_key) if catalog else null
		cbadge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cbadge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cbadge.mouse_filter = MOUSE_FILTER_IGNORE
		put(twrap, cbadge, "CatBadge", Rect2(tw * 0.5 - 48.0, th * 0.468, 96, 96))

		# Count pill on cab roof (280x96 -> 162x56, ~1:1)
		var pill := Panel.new()
		pill.mouse_filter = MOUSE_FILTER_IGNORE
		var ptex: Texture2D = catalog.texture("sorting.ui_truck_count_pill") if catalog else null
		if ptex:
			pill.add_theme_stylebox_override("panel", Style.surface(ptex))
		else:
			paint(pill, Color("203040"), 12)
		put(twrap, pill, "Pill", Rect2(tw * 0.5 - 81.0, th * 0.720, 162, 56))
		var plbl := caption(pill, "Text", Rect2(0, 0, 162, 56), "%s 0/10" % CAT_LABELS[cat_key], 24, INK)
		_truck_pills.append(plbl)
		_truck_nodes.append(twrap)

	# --- Bottom Guide Bar (1760x156 -> 708x68, full surface so baked rounded corners stay intact) ---
	_guide_bar = Panel.new()
	_guide_bar.mouse_filter = MOUSE_FILTER_IGNORE
	var gtex: Texture2D = catalog.texture("sorting.ui_bottom_guide_bar_default") if catalog else null
	if gtex:
		_guide_bar.add_theme_stylebox_override("panel", Style.surface(gtex))
	else:
		paint(_guide_bar, Color("253445"), 14)
	put(self, _guide_bar, "GuideBar", Rect2(6, bot_y - 4.0, 708, 68))
	_guide_lbl = caption(_guide_bar, "Text", Rect2(14, 0, 680, 68),
			"같은 종류 물건을 이어 쓸어 맞는 트럭에 놓으세요 (최대 %d개)" % _max_bundle_cap,
			22, INK)

	# --- Swipe Trail + Drag Bubble ---
	_trail_line = Line2D.new()
	_trail_line.name = "SwipeTrail"
	_trail_line.width = 24.0
	_trail_line.default_color = Color(1, 0.92, 0.45, 0.92)
	_trail_line.texture = catalog.texture("sorting.fx_swipe_trail_gold") if catalog else null
	_trail_line.texture_mode = Line2D.LINE_TEXTURE_TILE
	_trail_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_line.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(_trail_line)

	_drag_cluster = Control.new()
	_drag_cluster.name = "DragCluster"
	_drag_cluster.mouse_filter = MOUSE_FILTER_IGNORE
	_drag_cluster.visible = false
	_drag_cluster.z_index = 14
	put(self, _drag_cluster, "DragCluster", Rect2(0, 0, 128, 128))
	_drag_cluster.pivot_offset = Vector2(64, 64)

	_bubble = Control.new()
	_bubble.name = "DragBubble"
	_bubble.mouse_filter = MOUSE_FILTER_IGNORE
	_bubble.visible = false
	_bubble.z_index = 15
	put(self, _bubble, "DragBubble", Rect2(0, 0, 108, 66))
	_bubble_bg = TextureRect.new()
	_bubble_bg.texture = catalog.texture("sorting.ui_drag_count_bubble_normal") if catalog else null
	_bubble_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bubble_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bubble_bg.mouse_filter = MOUSE_FILTER_IGNORE
	put(_bubble, _bubble_bg, "Bg", Rect2(0, 0, 108, 66))
	_bubble_lbl = caption(_bubble, "Count", Rect2(0, 0, 108, 56), "0/4", 26, INK)
	Style.display(_bubble_lbl)

	# --- First-shift guide ---
	_guide_wrap = Control.new()
	_guide_wrap.name = "FirstGuide"
	_guide_wrap.mouse_filter = MOUSE_FILTER_IGNORE
	_guide_wrap.visible = false
	put(self, _guide_wrap, "FirstGuide", Rect2(0, 0, 720, 1280))

	# --- Event Banner & FX Layer ---
	_fx_layer = Control.new()
	_fx_layer.name = "FxLayer"
	_fx_layer.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _fx_layer, "FxLayer", Rect2(0, 0, 720, 1280))

	_banner = Control.new()
	_banner.name = "EventBanner"
	_banner.mouse_filter = MOUSE_FILTER_IGNORE
	_banner.visible = false
	put(self, _banner, "EventBanner", Rect2(90, _table_rect.position.y - 26.0, 540, 100))
	_banner_bg = TextureRect.new()
	_banner_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_banner_bg.mouse_filter = MOUSE_FILTER_IGNORE
	put(_banner, _banner_bg, "Bg", Rect2(0, 0, 540, 100))
	_banner_lbl = caption(_banner, "Text", Rect2(20, 4, 500, 80), "", 30, Color("fff8e3"))
	_banner_lbl.add_theme_color_override("font_outline_color", Color("2b1e17"))
	_banner_lbl.add_theme_constant_override("outline_size", 5)
	Style.display(_banner_lbl)

	# --- Pause Overlay ---
	_pause_overlay = PauseOverlayScript.new()
	add_child(_pause_overlay)
	_pause_overlay.setup(catalog, _tall_phone)
	_pause_overlay.shutter_opening.connect(func(): AppState.play_sfx("S14"))
	_pause_overlay.resumed.connect(_on_pause_resumed)
	_pause_overlay.gave_up.connect(_on_pause_gave_up)


func _spawn_wave(first_wave: bool) -> void:
	_grid.clear()
	_cell_rects.clear()
	_wave_drops = 0
	var inner_w := _table_rect.size.x - 104.0
	var inner_h := _table_rect.size.y - 104.0
	var cell := floorf(minf(inner_w / float(_cols), inner_h / float(_rows)))
	var grid_w := cell * float(_cols)
	var grid_h := cell * float(_rows)
	var ox := _table_rect.position.x + (_table_rect.size.x - grid_w) * 0.5
	var oy := _table_rect.position.y + (_table_rect.size.y - grid_h) * 0.5

	# DECISIONS.md #2: Display server-supplied sorting_boards (or deterministic server rule fallback) without local random golden rolls
	var board: Array = []
	if _board_number < _sorting_boards.size() and _sorting_boards[_board_number] is Array:
		board = _sorting_boards[_board_number]
	else:
		var srv_mode := "integrated" if _mode == "integrated" else "sorting_only"
		board = ShiftRules.sorting_board_for(_seed, _level, srv_mode, _board_number)
	_board_number += 1

	for idx: int in (_cols * _rows):
		var r := idx / _cols
		var c := idx % _cols
		var crect := Rect2(ox + c * cell + 3.0, oy + r * cell + 3.0, cell - 6.0, cell - 6.0)
		_cell_rects.append(crect)
		_grid.append(null)

	for item_raw: Variant in board:
		if not (item_raw is Dictionary):
			continue
		var item_d: Dictionary = item_raw
		var cx := clampi(int(item_d.get("x", 0)), 0, _cols - 1)
		var cy := clampi(int(item_d.get("y", 0)), 0, _rows - 1)
		var idx := cy * _cols + cx
		var ck := ShiftRules.engine_category(str(item_d.get("category", "fruit")))
		if not CAT_ITEMS.has(ck):
			ck = "fruit"
		var variants: Array = CAT_ITEMS[ck]
		var variant_idx := posmod(int(ShiftRules.server_random(_seed, 9000 + _board_number * 32 + idx)), variants.size())
		var tex_id: String = variants[variant_idx]
		_grid[idx] = {
			"id": str(item_d.get("id", "s%d_%d" % [_board_number - 1, idx])),
			"cat": ck,
			"tex": tex_id,
			"gold": bool(item_d.get("golden", false)),
		}
	_render_grid()
	if first_wave and _first_shift:
		_show_first_guide()


func _show_first_guide() -> void:
	clear_list(_guide_wrap)
	if _cell_rects.size() < 3:
		return
	var p0: Vector2 = _cell_rects[0].get_center()
	var p2: Vector2 = _cell_rects[2].get_center()
	var arrow := TextureRect.new()
	arrow.texture = catalog.texture("sorting.ui_guide_dotted_arrow") if catalog else null
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrow.mouse_filter = MOUSE_FILTER_IGNORE
	put(_guide_wrap, arrow, "Arrow", Rect2(p0.x, p0.y - 36.0, p2.x - p0.x, 72.0))

	_guide_hand = TextureRect.new()
	_guide_hand.texture = catalog.texture("sorting.ui_guide_hand") if catalog else null
	_guide_hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_guide_hand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_guide_hand.mouse_filter = MOUSE_FILTER_IGNORE
	put(_guide_wrap, _guide_hand, "Hand", Rect2(p0.x - 10.0, p0.y + 8.0, 74, 74))
	_guide_wrap.show()


func _get_cargo_outline_mat() -> ShaderMaterial:
	if _cargo_outline_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
uniform vec4 outline_color : source_color = vec4(0.10, 0.06, 0.04, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.04, 0.02, 0.01, 0.68);
uniform float outline_px = 8.0;
uniform vec2 shadow_offset_px = vec2(20.0, 28.0);
uniform float shadow_blur_px = 14.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a >= 0.98) {
		COLOR = c;
	} else {
		vec2 opx = TEXTURE_PIXEL_SIZE * outline_px;
		float a_out = 0.0;
		for (int i = 0; i < 12; i++) {
			float ang = float(i) * 0.52359877;
			vec2 p = UV + vec2(cos(ang), sin(ang)) * opx;
			float sa = (p.x >= 0.0 && p.x <= 1.0 && p.y >= 0.0 && p.y <= 1.0) ? texture(TEXTURE, p).a : 0.0;
			a_out = max(a_out, sa);
		}
		float edge = smoothstep(0.20, 0.60, a_out);
		vec4 out_col = vec4(outline_color.rgb, edge * outline_color.a);

		vec2 suv = UV - TEXTURE_PIXEL_SIZE * shadow_offset_px;
		vec2 bpx = TEXTURE_PIXEL_SIZE * shadow_blur_px;
		float sh = (suv.x >= 0.0 && suv.x <= 1.0 && suv.y >= 0.0 && suv.y <= 1.0) ? texture(TEXTURE, suv).a : 0.0;
		for (int j = 0; j < 8; j++) {
			float ang = float(j) * 0.78539816;
			vec2 sp = suv + vec2(cos(ang), sin(ang)) * bpx;
			sh += (sp.x >= 0.0 && sp.x <= 1.0 && sp.y >= 0.0 && sp.y <= 1.0) ? texture(TEXTURE, sp).a : 0.0;
		}
		sh = clamp(sh / 9.0, 0.0, 1.0);
		vec4 sh_col = vec4(shadow_color.rgb, sh * shadow_color.a);

		float bg_a = out_col.a + sh_col.a * (1.0 - out_col.a);
		vec3 bg_rgb = bg_a > 0.001 ? (out_col.rgb * out_col.a + sh_col.rgb * sh_col.a * (1.0 - out_col.a)) / bg_a : vec3(0.0);

		float final_a = c.a + bg_a * (1.0 - c.a);
		vec3 final_rgb = final_a > 0.001 ? (c.rgb * c.a + bg_rgb * bg_a * (1.0 - c.a)) / final_a : vec3(0.0);
		COLOR = vec4(final_rgb, final_a);
	}
}
"""
		_cargo_outline_mat = ShaderMaterial.new()
		_cargo_outline_mat.shader = sh
	return _cargo_outline_mat


func _render_grid() -> void:
	clear_list(_slots_layer)
	var gold_tex: Texture2D = catalog.texture("sorting.fx_item_gold_frame") if catalog else null
	var chk_tex: Texture2D = catalog.texture("sorting.icon_drag_check_yellow") if catalog else null
	for idx: int in _grid.size():
		var rect: Rect2 = _cell_rects[idx]
		var item: Variant = _grid[idx]
		var is_sel := _drag_indices.has(idx)
		# Crisp opaque cream card with bold dark outline & bottom shadow (matching game-wide tone & reference art)
		var slot := Panel.new()
		slot.mouse_filter = MOUSE_FILTER_IGNORE
		if item == null:
			var empty_box := Style.panel(Color(0.28, 0.20, 0.12, 0.20), 14, 2)
			empty_box.border_color = Color(0.28, 0.20, 0.12, 0.30)
			slot.add_theme_stylebox_override("panel", empty_box)
		else:
			var card_bg := Color(1.0, 0.91, 0.45, 0.94) if is_sel else Color(1.0, 0.98, 0.93, 0.92)
			var card_box := Style.panel(card_bg, 14, 3)
			card_box.border_color = INK
			card_box.border_width_bottom = 5
			card_box.shadow_color = Color(0.12, 0.08, 0.05, 0.22)
			card_box.shadow_size = 3
			card_box.shadow_offset = Vector2(0, 2)
			slot.add_theme_stylebox_override("panel", card_box)
		put(_slots_layer, slot, "Slot%d" % idx, rect)
		if item == null:
			continue
		if bool(item.gold) and gold_tex:
			var gframe := TextureRect.new()
			gframe.texture = gold_tex
			gframe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			gframe.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			gframe.mouse_filter = MOUSE_FILTER_IGNORE
			put(slot, gframe, "Gold", Rect2(Vector2.ZERO, rect.size))
		var icon := TextureRect.new()
		icon.texture = catalog.texture(str(item.tex)) if catalog else null
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		var pad := rect.size.x * (0.14 if is_sel else 0.05)
		put(slot, icon, "Item", Rect2(pad, pad, rect.size.x - pad * 2.0, rect.size.y - pad * 2.0 - 2.0))
		if is_sel:
			icon.modulate.a = 0.42
		if is_sel and chk_tex:
			var chk := TextureRect.new()
			chk.texture = chk_tex
			chk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			chk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			chk.mouse_filter = MOUSE_FILTER_IGNORE
			put(slot, chk, "Chk", Rect2(rect.size.x - 36.0, 2.0, 34, 34))


func _process(delta: float) -> void:
	if _paused or _finished or _in_handoff or _restock_hold:
		return
	_elapsed += delta
	_elapsed_ms = mini(_total_time_ms, int(round(_elapsed * 1000.0)))
	_time_left = maxf(0.0, float(_total_time_ms - _elapsed_ms) / 1000.0)
	_refresh_timer_only()
	if _guide_wrap.visible and _guide_hand and _cell_rects.size() >= 3:
		var p0: Vector2 = _cell_rects[0].get_center()
		var p2: Vector2 = _cell_rects[2].get_center()
		var u := fmod(_elapsed * 0.7, 1.0)
		_guide_hand.position = p0.lerp(p2, u) + Vector2(-10, 8)
	if _unflushed_events > 0 and (Time.get_ticks_msec() - _last_flush_ticks >= 10000 or _unflushed_events >= 20):
		_flush_checkpoints()
	if _elapsed_ms >= _total_time_ms:
		_finish_shift("time_up", false)


func _input(event: InputEvent) -> void:
	if _paused or _finished or _in_handoff or _restock_hold or not visible:
		return
	if event is InputEventScreenTouch:
		var local_pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if event.pressed:
			if not _dragging:
				_drag_pointer_id = event.index
				_begin_drag(local_pos)
		elif _dragging and event.index == _drag_pointer_id:
			_drag_pointer_id = -99
			_end_drag(local_pos)
	elif event is InputEventScreenDrag:
		if _dragging and event.index == _drag_pointer_id:
			var local_pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
			_update_drag(local_pos)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == -1:
			return
		var local_pos := get_local_mouse_position()
		if event.pressed:
			if not _dragging:
				_drag_pointer_id = -2
				_begin_drag(local_pos)
		elif _dragging and _drag_pointer_id == -2:
			_drag_pointer_id = -99
			_end_drag(local_pos)
	elif event is InputEventMouseMotion and _dragging and _drag_pointer_id == -2:
		_update_drag(get_local_mouse_position())


func _hit_cell(pos: Vector2) -> int:
	for idx: int in _cell_rects.size():
		if _cell_rects[idx].has_point(pos):
			return idx
	return -1


func _hit_truck(pos: Vector2) -> int:
	if _truck_rects.is_empty():
		return -1
	var half_pitch := 92.0
	if _truck_rects.size() >= 2:
		half_pitch = maxf(60.0, absf(_truck_rects[1].get_center().x - _truck_rects[0].get_center().x) * 0.5)
	var best_idx := -1
	var best_dx := half_pitch
	for i: int in _truck_rects.size():
		var r: Rect2 = _truck_rects[i]
		if pos.y < r.position.y - 14.0 or pos.y > r.end.y + 14.0:
			continue
		var dx := absf(pos.x - r.get_center().x)
		if dx <= best_dx:
			best_dx = dx
			best_idx = i
	return best_idx


func _set_hovered_truck(idx: int) -> void:
	if idx == _hovered_truck:
		return
	var prev := _hovered_truck
	_hovered_truck = idx
	if prev >= 0 and prev < _truck_nodes.size() and not _truck_departing[prev]:
		var pn: Control = _truck_nodes[prev]
		pn.scale = Vector2.ONE
		pn.modulate = Color.WHITE
	if idx >= 0 and idx < _truck_nodes.size() and not _truck_departing[idx]:
		var nn: Control = _truck_nodes[idx]
		nn.pivot_offset = nn.size * 0.5
		nn.scale = Vector2(1.045, 1.045)
		nn.modulate = Color(1.08, 1.08, 1.02) if CAT_KEYS[idx] == _drag_cat else Color(1.06, 0.94, 0.94)


func _hide_drag_fx() -> void:
	_drag_cluster.hide()
	_bubble.hide()
	_set_hovered_truck(-1)


func _rebuild_drag_cluster(pop := false) -> void:
	if _drag_cluster == null:
		return
	clear_list(_drag_cluster)
	if _drag_indices.is_empty():
		_drag_cluster.hide()
		return
	# Subtle warm cream/gold halo behind the scooped bundle so items read as one cohesive pack
	var halo := Panel.new()
	halo.mouse_filter = MOUSE_FILTER_IGNORE
	var is_full := _drag_indices.size() >= _max_bundle_cap
	var halo_box := Style.panel(Color(1.0, 0.90, 0.42, 0.34 if is_full else 0.24), 56, 3)
	halo_box.border_color = Color(0.17, 0.12, 0.09, 0.35)
	halo.add_theme_stylebox_override("panel", halo_box)
	var halo_sz := clampf(72.0 + float(_drag_indices.size() - 1) * 7.0, 72.0, 118.0)
	put(_drag_cluster, halo, "Halo", Rect2(64.0 - halo_sz * 0.5, 64.0 - halo_sz * 0.5, halo_sz, halo_sz))
	var offsets: Array[Vector2] = [
		Vector2(0, 0), Vector2(-18, -10), Vector2(18, -8),
		Vector2(-15, 14), Vector2(17, 13), Vector2(0, -21), Vector2(0, 19),
	]
	var rots: Array[float] = [-7.0, 11.0, -13.0, 14.0, 7.0, -5.0, 9.0]
	var total := _drag_indices.size()
	var show_n := mini(total, offsets.size())
	var start_i := maxi(0, total - show_n)
	var gold_tex: Texture2D = catalog.texture("sorting.fx_item_gold_frame") if catalog else null
	var icon_sz := 66.0 if show_n <= 2 else (60.0 if show_n <= 4 else 54.0)
	# Draw earlier picks behind, latest pick in front so the cluster visibly grows outward
	for k: int in show_n:
		var grid_idx: int = _drag_indices[start_i + k]
		var item: Variant = _grid[grid_idx]
		if item == null:
			continue
		var slot_idx := (show_n - 1) - k
		var off := offsets[slot_idx]
		var item_wrap := Control.new()
		item_wrap.mouse_filter = MOUSE_FILTER_IGNORE
		put(_drag_cluster, item_wrap, "B%d" % k, Rect2(64.0 + off.x - icon_sz * 0.5, 64.0 + off.y - icon_sz * 0.5, icon_sz, icon_sz))
		item_wrap.pivot_offset = Vector2(icon_sz * 0.5, icon_sz * 0.5)
		item_wrap.rotation_degrees = rots[slot_idx]
		if bool(item.gold) and gold_tex:
			var gf := TextureRect.new()
			gf.texture = gold_tex
			gf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			gf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			gf.mouse_filter = MOUSE_FILTER_IGNORE
			put(item_wrap, gf, "Gold", Rect2(0, 0, icon_sz, icon_sz))
		var ic := TextureRect.new()
		ic.texture = catalog.texture(str(item.tex)) if catalog else null
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = MOUSE_FILTER_IGNORE
		ic.material = _get_cargo_outline_mat()
		put(item_wrap, ic, "Icon", Rect2(0, 0, icon_sz, icon_sz))
	_drag_cluster.show()
	if pop:
		if _drag_cluster_tween and _drag_cluster_tween.is_valid():
			_drag_cluster_tween.kill()
		_drag_cluster.scale = Vector2(1.24, 1.24)
		_drag_cluster_tween = _drag_cluster.create_tween()
		_drag_cluster_tween.tween_property(_drag_cluster, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _animate_bundle_into_truck(start_pos: Vector2, truck_idx: int, sample_texs: Array[String]) -> void:
	if _fx_layer == null or truck_idx < 0 or truck_idx >= _truck_rects.size() or sample_texs.is_empty():
		return
	var target: Vector2 = _truck_rects[truck_idx].get_center()
	var n := mini(sample_texs.size(), 5)
	for i: int in n:
		var fly := TextureRect.new()
		fly.texture = catalog.texture(sample_texs[i]) if catalog else null
		fly.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fly.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fly.mouse_filter = MOUSE_FILTER_IGNORE
		fly.material = _get_cargo_outline_mat()
		var spread := Vector2((float(i) - float(n - 1) * 0.5) * 14.0, -absf(float(i) - float(n - 1) * 0.5) * 6.0)
		put(_fx_layer, fly, "Fly%d_%d" % [Time.get_ticks_msec(), i], Rect2(start_pos + spread - Vector2(28, 28), Vector2(56, 56)))
		fly.pivot_offset = Vector2(28, 28)
		var tw := fly.create_tween()
		tw.set_parallel(true)
		tw.tween_property(fly, "position", target - Vector2(28, 28), 0.18 + float(i) * 0.02).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(fly, "scale", Vector2(0.42, 0.42), 0.18 + float(i) * 0.02)
		tw.tween_property(fly, "modulate:a", 0.25, 0.18 + float(i) * 0.02)
		tw.chain().tween_callback(fly.queue_free)


func _begin_drag(pos: Vector2) -> void:
	var idx := _hit_cell(pos)
	if idx < 0 or _grid[idx] == null:
		return
	_dragging = true
	_drag_cat = str(_grid[idx].cat)
	_drag_indices = [idx]
	_drag_pos = pos
	_last_drag_pos = pos
	_drag_tilt_ref_x = pos.x
	_guide_wrap.hide()
	AppState.play_sfx("S16", 1.0)
	_rebuild_drag_cluster(true)
	_sync_drag_visuals()


func _try_collect_cell(idx: int) -> bool:
	if idx < 0 or idx >= _grid.size() or _grid[idx] == null:
		return false
	if _drag_indices.size() >= _max_bundle_cap:
		return false
	var item: Dictionary = _grid[idx]
	if str(item.cat) != _drag_cat:
		return false
	if not ShiftRules.can_collect_cell(_drag_indices, idx, _cols):
		return false
	_drag_indices.append(idx)
	AppState.play_sfx("S16", 1.0 + float(_drag_indices.size() - 1) * 0.06)
	return true


func _update_drag(pos: Vector2) -> void:
	var prev := _last_drag_pos
	_drag_pos = pos
	_last_drag_pos = pos
	var dist := prev.distance_to(pos)
	var steps := maxi(1, int(ceilf(dist / 20.0)))
	var changed := false
	for s: int in range(1, steps + 1):
		var sample := prev.lerp(pos, float(s) / float(steps))
		if _try_collect_cell(_hit_cell(sample)):
			changed = true
	if changed:
		_rebuild_drag_cluster(true)
		_render_grid()
	_sync_drag_overlay()


func _sync_drag_visuals() -> void:
	_render_grid()
	_sync_drag_overlay()


func _sync_drag_overlay() -> void:
	_trail_line.clear_points()
	for idx: int in _drag_indices:
		_trail_line.add_point(_cell_rects[idx].get_center())
	if _dragging:
		# 트럭은 화면 전체 폭에 배치되므로 뭉치·말풍선도 720폭이 아닌 실제 화면 범위로 제한한다.
		var area := stage_canvas()
		var cpos := _drag_pos + Vector2(-64.0, -82.0)
		cpos.x = clampf(cpos.x, area.position.x + 4.0, area.end.x - _drag_cluster.size.x - 4.0)
		cpos.y = clampf(cpos.y, area.position.y + 4.0, area.end.y - _drag_cluster.size.y - 4.0)
		_drag_cluster.position = cpos
		var dx := _drag_pos.x - _drag_tilt_ref_x
		_drag_tilt_ref_x = lerpf(_drag_tilt_ref_x, _drag_pos.x, 0.35)
		_drag_cluster.rotation_degrees = clampf(dx * 0.65, -16.0, 16.0)
		_drag_cluster.show()
		var bpos := _drag_pos + Vector2(28.0, -114.0)
		bpos.x = clampf(bpos.x, area.position.x + 12.0, area.end.x - _bubble.size.x - 12.0)
		bpos.y = clampf(bpos.y, area.position.y + 12.0, area.end.y - _bubble.size.y - 12.0)
		_bubble.position = bpos
		var is_full := _drag_indices.size() >= _max_bundle_cap
		_bubble_bg.texture = catalog.texture("sorting.ui_drag_count_bubble_full" if is_full else "sorting.ui_drag_count_bubble_normal") if catalog else null
		_bubble_lbl.text = "가득!" if is_full else ("%d/%d" % [_drag_indices.size(), _max_bundle_cap])
		_bubble.show()
		_set_hovered_truck(_hit_truck(_drag_pos))
		var cat_lbl: String = CAT_LABELS.get(_drag_cat, "")
		if is_full:
			_set_guide("bonus", "%s %d/%d 가득! 맞는 트럭에 놓으세요!" % [cat_lbl, _drag_indices.size(), _max_bundle_cap])
		elif _drag_indices.size() >= 4:
			_set_guide("bonus", "%s %d/%d · 묶음 보너스 (+₩1,000)!" % [cat_lbl, _drag_indices.size(), _max_bundle_cap])
	else:
		_hide_drag_fx()


func _end_drag(pos: Vector2) -> void:
	var truck_idx := _hit_truck(pos)
	var picked := _drag_indices.duplicate()
	var cat := _drag_cat
	var drop_texs: Array[String] = []
	for idx: int in picked:
		var it: Variant = _grid[idx]
		if it is Dictionary:
			drop_texs.append(str(it.get("tex", "")))
	_dragging = false
	_drag_pointer_id = -99
	_drag_indices.clear()
	_drag_cat = ""
	_trail_line.clear_points()
	_hide_drag_fx()
	if truck_idx < 0 or picked.is_empty():
		if not picked.is_empty():
			_set_guide("default", "트럭까지 이어서 놓으세요!")
		_render_grid()
		return
	var elapsed_ms := clampi(maxi(_elapsed_ms, _last_event_ms), 0, maxi(0, _total_time_ms - 1))
	if elapsed_ms < _drop_ready_ms + _drop_per_item_ms * picked.size():
		AppState.play_sfx("S18")
		AppState.vibrate(15)
		_set_guide("default", "너무 빨랐어요! 잠깐 후 다시 놓으세요")
		_render_grid()
		return
	_drop_ready_ms = elapsed_ms + _drop_return_ms
	var item_ids: Array[String] = []
	var path_pts: Array = []
	for idx: int in picked:
		var it: Variant = _grid[idx]
		if it is Dictionary:
			item_ids.append(str(it.get("id", "")))
		path_pts.append([idx % _cols, idx / _cols])
	var target_cat: String = CAT_KEYS[truck_idx]
	_record_event({
		"elapsed_ms": elapsed_ms,
		"type": "sorting_drop",
		"item_ids": item_ids,
		"target": ShiftRules.server_category(target_cat),
		"path": path_pts,
	})
	if target_cat == cat:
		_animate_bundle_into_truck(pos + Vector2(0, -18), truck_idx, drop_texs)
		_apply_correct_drop(truck_idx, picked)
	else:
		_apply_wrong_drop(truck_idx)
	_render_grid()


func _record_event(ev: Dictionary) -> void:
	_seq += 1
	var rec := ev.duplicate(true)
	rec["seq"] = _seq
	_last_event_ms = maxi(_last_event_ms, int(rec.get("elapsed_ms", 0)))
	_events.append(rec)
	_unflushed_events += 1
	if api and api.has_method("record_shift_event"):
		api.record_shift_event(_shift_id, rec)


func _flush_checkpoints() -> void:
	_unflushed_events = 0
	_last_flush_ticks = Time.get_ticks_msec()
	if api and api.has_method("flush_shift_checkpoints"):
		api.flush_shift_checkpoints(_shift_id, {
			"phase": "sorting", "health_u": _health_u, "delivered": _delivered, "misses": _wrong_count,
		})


func _apply_correct_drop(truck_idx: int, picked: Array[int]) -> void:
	var cnt := picked.size()
	var gold_in_bundle := 0
	var sample_texs: Array[String] = []
	for idx: int in picked:
		var item: Dictionary = _grid[idx]
		if bool(item.gold):
			gold_in_bundle += 1
		sample_texs.append(str(item.tex))
		_grid[idx] = null
	ShiftRules.apply_column_gravity(_grid, _cols, _rows)
	_delivered += cnt
	_wave_drops += 1
	_gold_count += gold_in_bundle
	if cnt >= 4:
		_bundle4_count += 1
	_max_bundle = maxi(_max_bundle, cnt)

	var cost_u := ShiftRules.carry_stamina_cost_u(cnt, _stamina_reduction, _stamina_base_u, _stamina_item_u)
	var next_hp_u := ShiftRules.apply_stamina_delta_u(_health_u, cost_u)
	_used_health_u += (_health_u - next_hp_u)
	_health_u = next_hp_u
	_health_pct = float(_health_u) / 10000.0
	_used_health = float(_used_health_u) / 10000.0
	if _first40_ms == 0 and _delivered >= 40:
		_first40_ms = _last_event_ms
		_first40_hp_u = _used_health_u
		_first40_hp = _used_health

	# Load into truck bed & check full (10)
	for tex_id: String in sample_texs:
		_truck_counts[truck_idx] += 1
		_add_item_to_truck_bed(truck_idx, tex_id, _truck_counts[truck_idx] - 1)
		if _truck_counts[truck_idx] >= 10:
			_depart_truck(truck_idx)

	var finishing_integrated := (_mode == "integrated" and _delivered >= _sort_goal)
	AppState.play_sfx("S21")
	AppState.vibrate(20)
	if cnt >= 4 or gold_in_bundle > 0:
		AppState.play_sfx("S24")
	if not finishing_integrated:
		_spawn_drop_fx(_truck_rects[truck_idx].get_center(), cnt < 4 and gold_in_bundle == 0)
	if cnt >= 4:
		_set_guide("bonus", "묶음 보너스! %d개 한 번에 적재 (+₩1,000)" % cnt)
	elif gold_in_bundle > 0:
		_set_guide("bonus", "황금 물품 적재! (+₩%d)" % (gold_in_bundle * 3000))
	else:
		_set_guide("default", "%s +%d 적재 완료! (누적 %d개)" % [CAT_LABELS[CAT_KEYS[truck_idx]], cnt, _delivered])

	_refresh_hud()
	if _health_u <= 0:
		_finish_shift("stamina_zero", false)
		return

	# Check mode transition / overtime / restock
	if finishing_integrated:
		AppState.play_sfx("S24")
		_flush_checkpoints()
		_start_handoff_to_outbound()
		return
	var entered_overtime := false
	if _mode == "sort_only" and not _overtime and _delivered >= _sort_goal:
		AppState.play_sfx("S24")
		_overtime = true
		_overtime_round = 1
		entered_overtime = true
		_stencil.modulate.a = 0.0
		_stencil.show()
		var stw := _stencil.create_tween()
		stw.tween_property(_stencil, "modulate:a", 0.35, 0.35)
		_show_event_banner("sorting.ui_event_banner_overtime", "잔업 1차 시작! (+₩1,500/개)")
	if _count_remaining_items() == 0:
		if not entered_overtime:
			AppState.play_sfx("S24")
		# ENGINE_API_ROLES.md: PERFECT stamp triggers when clearing a 20-item board in <= 4 drops
		if _wave_drops <= 4:
			_spawn_overtime_perfect_stamp()
		_drop_ready_ms = _last_event_ms
		if entered_overtime:
			_trigger_restock_pause(false)
		elif _overtime:
			_overtime_round += 1
			_show_event_banner("sorting.ui_event_banner_overtime", "잔업 %d차 · 새 더미 입고!" % _overtime_round)
			_trigger_restock_pause(false)
		else:
			_show_event_banner("sorting.ui_event_banner_restock", "추가 입고 +20개!")
			_trigger_restock_pause(false)


func _apply_wrong_drop(truck_idx: int) -> void:
	_wrong_count += 1
	var cost_u := ShiftRules.mistake_stamina_cost_u(_stamina_reduction, _stamina_mistake_u)
	var next_hp_u := ShiftRules.apply_stamina_delta_u(_health_u, cost_u)
	_used_health_u += (_health_u - next_hp_u)
	_health_u = next_hp_u
	_health_pct = float(_health_u) / 10000.0
	_used_health = float(_used_health_u) / 10000.0
	AppState.play_sfx("S18")
	AppState.vibrate(65)
	_set_guide("error", "오분류! %s 트럭이 아니에요 (-₩2,000)" % CAT_LABELS[CAT_KEYS[truck_idx]])
	if truck_idx >= 0 and truck_idx < _truck_nodes.size():
		var tnode: Control = _truck_nodes[truck_idx]
		var bx := float(_truck_rects[truck_idx].position.x)
		var shk := tnode.create_tween()
		shk.tween_property(tnode, "position:x", bx - 10.0, 0.04)
		shk.tween_property(tnode, "position:x", bx + 10.0, 0.05)
		shk.tween_property(tnode, "position:x", bx - 6.0, 0.04)
		shk.tween_property(tnode, "position:x", bx, 0.04)
	_refresh_hud()
	if _alcohol_risk:
		_finish_shift("alcohol_gameover", false)
		return
	if _health_pct <= 0.0:
		_finish_shift("stamina_zero", false)


func _count_remaining_items() -> int:
	var c := 0
	for x in _grid:
		if x != null:
			c += 1
	return c


func _add_item_to_truck_bed(truck_idx: int, tex_id: String, slot_no: int) -> void:
	# Organic piled cargo from bottom (cab side) upward like reference art
	var bed: Control = _truck_beds[truck_idx]
	var slots := [
		Vector2(0.24, 0.80), Vector2(0.74, 0.80), Vector2(0.49, 0.72),
		Vector2(0.22, 0.56), Vector2(0.76, 0.56), Vector2(0.50, 0.48),
		Vector2(0.26, 0.34), Vector2(0.72, 0.34), Vector2(0.48, 0.22), Vector2(0.50, 0.62),
	]
	var rots := [-10.0, 9.0, -4.0, 8.0, -11.0, 5.0, -7.0, 12.0, -5.0, 3.0]
	var idx := slot_no % slots.size()
	var norm: Vector2 = slots[idx]
	var sz := bed.size.x * 0.64
	var tr := TextureRect.new()
	tr.texture = catalog.texture(tex_id) if catalog else null
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = MOUSE_FILTER_IGNORE
	tr.material = _get_cargo_outline_mat()
	var px := norm.x * bed.size.x - sz * 0.5
	var py := norm.y * bed.size.y - sz * 0.5
	put(bed, tr, "Cargo%d" % slot_no, Rect2(px, py, sz, sz))
	tr.pivot_offset_ratio = Vector2(0.5, 0.5)
	tr.rotation_degrees = rots[idx]
	tr.scale = Vector2(0.4, 0.4)
	var tw := tr.create_tween()
	tw.tween_property(tr, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _depart_truck(truck_idx: int) -> void:
	AppState.play_sfx("S22")
	AppState.vibrate(45)
	_truck_counts[truck_idx] = 0
	_truck_departing[truck_idx] = true
	var tnode: Control = _truck_nodes[truck_idx]
	var bed: Control = _truck_beds[truck_idx]
	var departing_items: Array = bed.get_children().duplicate()
	var base_y: float = _truck_rects[truck_idx].position.y
	# Exhaust puff + Full badge
	var puff := TextureRect.new()
	puff.texture = catalog.texture("sorting.fx_truck_exhaust_puff") if catalog else null
	puff.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	puff.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	puff.mouse_filter = MOUSE_FILTER_IGNORE
	put(_fx_layer, puff, "Puff%d" % Time.get_ticks_msec(), Rect2(_truck_rects[truck_idx].position + Vector2(36, 170), Vector2(78, 78)))
	puff.pivot_offset_ratio = Vector2(0.5, 0.5)
	puff.scale = Vector2(0.6, 0.6)
	var bdg := TextureRect.new()
	bdg.texture = catalog.texture("sorting.ui_badge_truck_full_depart") if catalog else null
	bdg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bdg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bdg.mouse_filter = MOUSE_FILTER_IGNORE
	var bdg_sz := Vector2(170.0, 92.0)
	var tr_rect: Rect2 = _truck_rects[truck_idx]
	var area := stage_canvas()
	var bdg_x := clampf(tr_rect.get_center().x - bdg_sz.x * 0.5, area.position.x + 8.0, area.end.x - bdg_sz.x - 8.0)
	var bdg_y := tr_rect.position.y + 18.0 - bdg_sz.y * 0.5
	var bdg_pos := Vector2(bdg_x, bdg_y)
	put(_fx_layer, bdg, "FullBdg%d" % Time.get_ticks_msec(), Rect2(bdg_pos, bdg_sz))
	bdg.pivot_offset_ratio = Vector2(0.5, 0.5)
	bdg.scale = Vector2(0.6, 0.6)

	if _truck_tweens[truck_idx] and _truck_tweens[truck_idx].is_valid():
		_truck_tweens[truck_idx].kill()
	var tw := tnode.create_tween()
	_truck_tweens[truck_idx] = tw
	tw.tween_property(tnode, "position:y", base_y + 240.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		for old_item in departing_items:
			if is_instance_valid(old_item):
				old_item.queue_free()
		tnode.position.y = base_y + 240.0)
	tw.tween_interval(0.06)
	tw.tween_property(tnode, "position:y", base_y, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _truck_departing[truck_idx] = false)
	var tw_puff := puff.create_tween()
	tw_puff.set_parallel(true)
	tw_puff.tween_property(puff, "scale", Vector2(1.35, 1.35), 0.50).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_puff.tween_property(puff, "position:y", puff.position.y - 24.0, 0.55)
	tw_puff.tween_property(puff, "modulate:a", 0.0, 0.45).set_delay(0.12)
	tw_puff.set_parallel(false)
	tw_puff.tween_callback(puff.queue_free)

	var tw_bdg := bdg.create_tween()
	tw_bdg.set_parallel(true)
	tw_bdg.tween_property(bdg, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_bdg.tween_property(bdg, "position:y", bdg.position.y - 18.0, 0.75)
	tw_bdg.tween_property(bdg, "modulate:a", 0.0, 0.35).set_delay(0.50)
	tw_bdg.set_parallel(false)
	tw_bdg.tween_callback(bdg.queue_free)


func _trigger_restock_pause(first_wave: bool) -> void:
	# Plan v2.11 SORT-05-3: Pause input & shift timer for 0.25s during restock
	_restock_hold = true
	await get_tree().create_timer(0.25).timeout
	if not is_inside_tree():
		return
	_restock_hold = false
	_spawn_wave(first_wave)


func _spawn_overtime_perfect_stamp() -> void:
	if not catalog:
		return
	var ptex: Texture2D = catalog.texture("sorting.fx_overtime_perfect")
	if ptex == null:
		return
	var pf := TextureRect.new()
	pf.texture = ptex
	pf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pf.mouse_filter = MOUSE_FILTER_IGNORE
	var sz := Vector2(460.0, 220.0)
	put(_fx_layer, pf, "Perfect%d" % Time.get_ticks_msec(), Rect2(_table_rect.get_center() - sz * 0.5, sz))
	pf.pivot_offset_ratio = Vector2(0.5, 0.5)
	pf.scale = Vector2(2.4, 2.4)
	pf.modulate.a = 0.0
	var tw := pf.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pf, "scale", Vector2(0.92, 0.92), 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(pf, "modulate:a", 1.0, 0.08)
	tw.set_parallel(false)
	tw.tween_property(pf, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.70)
	tw.tween_property(pf, "modulate:a", 0.0, 0.25)
	tw.tween_callback(pf.queue_free)


func _spawn_drop_fx(center: Vector2, normal_check: bool) -> void:
	if not catalog:
		return
	var fx := TextureRect.new()
	fx.texture = catalog.texture("sorting.fx_fly_check_green" if normal_check else "sorting.fx_sparkle_burst_gold")
	fx.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fx.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fx.mouse_filter = MOUSE_FILTER_IGNORE
	var sz := 96.0 if normal_check else 132.0
	put(_fx_layer, fx, "DropFx%d" % Time.get_ticks_msec(), Rect2(center - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)))
	fx.pivot_offset_ratio = Vector2(0.5, 0.5)
	fx.scale = Vector2(0.4, 0.4)
	var tw := fx.create_tween()
	tw.set_parallel(true)
	tw.tween_property(fx, "scale", Vector2(1.15 if normal_check else 1.28, 1.15 if normal_check else 1.28), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not normal_check:
		tw.tween_property(fx, "rotation_degrees", 45.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(fx, "position:y", center.y - 96.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(fx, "modulate:a", 0.0, 0.30).set_delay(0.18)
	tw.set_parallel(false)
	tw.tween_callback(fx.queue_free)


func _set_guide(kind: String, msg: String) -> void:
	var key := "sorting.ui_bottom_guide_bar_" + kind
	var tex: Texture2D = catalog.texture(key) if catalog else null
	if tex:
		_guide_bar.add_theme_stylebox_override("panel", Style.surface(tex))
	var fg := Color("b01b16") if kind == "error" else (Color("125c42") if kind == "bonus" else INK)
	_guide_lbl.add_theme_color_override("font_color", fg)
	_guide_lbl.text = msg


func _show_event_banner(tex_id: String, msg: String) -> void:
	_banner_bg.texture = catalog.texture(tex_id) if catalog else null
	_banner_lbl.text = msg
	_banner.modulate.a = 1.0
	_banner.show()
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = _banner.create_tween()
	_banner_tween.tween_interval(1.3)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.35)
	_banner_tween.tween_callback(func(): _banner.hide())


func _start_handoff_to_outbound() -> void:
	_in_handoff = true
	_dragging = false
	_trail_line.clear_points()
	_hide_drag_fx()
	for child: Node in _fx_layer.get_children():
		child.queue_free()
	# PDF p.27 + godot-animation: Heavy rubber stamp '쾅!' slam down over wood table -> brief impact hold -> truck wipe
	var stamp := TextureRect.new()
	stamp.texture = catalog.texture("sorting.fx_sorting_complete_stamp") if catalog else null
	stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stamp.mouse_filter = MOUSE_FILTER_IGNORE
	var st_sz := Vector2(460.0, 230.0)
	var st_pos := _table_rect.get_center() - st_sz * 0.5
	put(_fx_layer, stamp, "Stamp", Rect2(st_pos + Vector2(0.0, -30.0), st_sz))
	stamp.pivot_offset_ratio = Vector2(0.5, 0.5)
	stamp.scale = Vector2(2.65, 2.65)
	stamp.rotation_degrees = -12.0
	stamp.modulate.a = 0.0
	var base_tbl_pos := _table_wrap.position if is_instance_valid(_table_wrap) else Vector2.ZERO
	var tw := stamp.create_tween()
	tw.set_parallel(true)
	tw.tween_property(stamp, "scale", Vector2(0.90, 0.90), 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(stamp, "position:y", st_pos.y, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(stamp, "rotation_degrees", 0.0, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(stamp, "modulate:a", 1.0, 0.08)
	tw.set_parallel(false)
	tw.tween_callback(func():
		AppState.play_sfx("S04")
		if is_instance_valid(_table_wrap):
			var shk := _table_wrap.create_tween()
			shk.tween_property(_table_wrap, "position", base_tbl_pos + Vector2(3.0, 8.0), 0.035)
			shk.tween_property(_table_wrap, "position", base_tbl_pos + Vector2(-2.0, -4.0), 0.04)
			shk.tween_property(_table_wrap, "position", base_tbl_pos + Vector2(1.0, 2.0), 0.035)
			shk.tween_property(_table_wrap, "position", base_tbl_pos, 0.04))
	tw.tween_property(stamp, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.22)
	await tw.finished
	if not is_inside_tree():
		return
	AppState.play_sfx("S23")
	handoff_outbound.emit({
		"shift_id": _shift_id,
		"mode": "integrated",
		"from_handoff": true,
		"target": _target,
		"duration": _time_left,
		"total_time_ms": _total_time_ms,
		"elapsed_ms": _last_event_ms,
		"health_pct": _health_pct,
		"health_u": _health_u,
		"start_health": _start_health,
		"start_health_u": _start_health_u,
		"used_health": _used_health,
		"used_health_u": _used_health_u,
		"stamina_reduction": _stamina_reduction,
		"stamina_cost": plan.get("stamina_cost", {}),
		"alcohol_risk": _alcohol_risk,
		"first_shift": _first_shift,
		"delivered": _delivered,
		"bundle4_count": _bundle4_count,
		"gold_count": _gold_count,
		"wrong_count": _wrong_count,
		"max_bundle": _max_bundle,
		"elapsed": float(_last_event_ms) / 1000.0,
		"first40_ms": _first40_ms,
		"first40_hp": _first40_hp,
		"first40_hp_u": _first40_hp_u,
		"seq": _seq,
		"seed": _seed,
		"outbound_plan": plan.get("outbound_plan", []),
		"belt_config": plan.get("belt_config", {}),
		"events": _events.duplicate(true),
	})


func _refresh_hud() -> void:
	_goal_lbl.text = ("잔업 +%d" % (_delivered - _sort_goal)) if _overtime else ("목표 %d / %d" % [_delivered, _sort_goal])
	var ratio := clampf(float(_delivered) / maxf(1.0, float(_sort_goal)), 0.0, 1.0)
	_prog_fill.size.x = 408.0 * ratio
	_prog_fill.texture = catalog.texture("sorting.ui_sort_progress_fill_overtime" if _overtime else "sorting.ui_sort_progress_fill_normal") if catalog else null
	var hp_i := Rules.hp_display_pct(_health_u)
	_hp_lbl.text = "%d%%" % hp_i
	_hp_fill.size.x = 322.0 * clampf(float(_health_u) / float(Rules.MAX_HP_U), 0.0, 1.0)
	var hp_tex_id := "outbound.ui_ingame_hp_fill_critical" if hp_i <= 10 else (
			"outbound.ui_ingame_hp_fill_normal" if hp_i >= 30 else "outbound.ui_ingame_hp_fill_warning")
	_hp_fill.texture = catalog.texture(hp_tex_id) if catalog else null
	for i: int in 4:
		_truck_pills[i].text = "%s %d/10" % [CAT_LABELS[CAT_KEYS[i]], _truck_counts[i]]
	_refresh_timer_only()


func _refresh_timer_only() -> void:
	var sec := ceili(_time_left)
	if sec == _last_timer_sec:
		return
	_last_timer_sec = sec
	_timer_lbl.text = "%02d:%02d" % [sec / 60, sec % 60]
	_timer_lbl.add_theme_color_override("font_color", Color("c92f25") if sec <= 10 else Color("14535a"))


func _toggle_sound() -> void:
	AppState.toggle_sound()
	_sync_sound_btn()


func _sync_sound_btn() -> void:
	var slot := "outbound.btn_sound_off" if AppState.muted else "outbound.btn_sound_on"
	if catalog and Style.image_button(_sound_btn, catalog, slot):
		_sound_btn.text = ""
	else:
		Style.button(_sound_btn, PAPER)
		_sound_btn.text = "🔇" if AppState.muted else "🔊"


func _open_pause() -> void:
	if _paused or _finished or _in_handoff:
		return
	# DECISIONS.md #4: Deadline takes precedence if pause and time-up collide
	if _elapsed_ms >= _total_time_ms or _time_left <= 0.0:
		_finish_shift("time_up", false)
		return
	AppState.play_sfx("S05")
	_paused = true
	_pause_elapsed_ms = clampi(maxi(_elapsed_ms, _last_event_ms), 0, maxi(0, _total_time_ms - 1))
	_record_event({"elapsed_ms": _pause_elapsed_ms, "type": "pause"})
	_flush_checkpoints()
	_dragging = false
	_drag_indices.clear()
	_trail_line.clear_points()
	_hide_drag_fx()
	_render_grid()
	_hud.set_focus_behavior_recursive(Control.FOCUS_BEHAVIOR_DISABLED)
	_hud.set_mouse_behavior_recursive(Control.MOUSE_BEHAVIOR_DISABLED)
	_pause_overlay.open_pause({
		"job_name": "분류왕",
		"delivered": _delivered,
		"target": _sort_goal,
		"time_left": _time_left,
		"health_pct": float(Rules.hp_display_pct(_health_u)),
		"overtime": _overtime,
		"alcohol": _alcohol_risk,
	})


func _on_pause_resumed() -> void:
	_paused = false
	_record_event({"elapsed_ms": _pause_elapsed_ms, "type": "resume"})
	_drop_ready_ms = mini(_drop_ready_ms, _pause_elapsed_ms)
	_hud.set_focus_behavior_recursive(Control.FOCUS_BEHAVIOR_INHERITED)
	_hud.set_mouse_behavior_recursive(Control.MOUSE_BEHAVIOR_INHERITED)


func _on_pause_gave_up() -> void:
	_finish_shift("give_up", true)


func back() -> void:
	if _pause_overlay and _pause_overlay.visible:
		_pause_overlay.handle_back()
		return
	_open_pause()


func _finish_shift(reason: String, gave_up: bool) -> void:
	if _finished:
		return
	_finished = true
	AppState.fade_out_bgm(0.25)
	AppState.stop_sfx_except([])
	if not gave_up:
		AppState.play_sfx("S26")
	_dragging = false
	_trail_line.clear_points()
	_hide_drag_fx()
	shift_finished.emit({
		"shift_id": _shift_id,
		"mode": _mode,
		"delivered": _delivered,
		"target": _target,
		"bundle4_count": _bundle4_count,
		"gold_count": _gold_count,
		"wrong_count": _wrong_count,
		"max_bundle": _max_bundle,
		"end_health_pct": _health_pct,
		"end_health_u": _health_u,
		"used_health": _used_health,
		"used_health_u": _used_health_u,
		"reason": reason,
		"gave_up": gave_up,
		"alcohol_consumed": _alcohol_risk,
		"elapsed_sec": _elapsed,
		"elapsed_ms": _total_time_ms if reason == "time_up" else _elapsed_ms,
		"total_time_ms": _total_time_ms,
		"first40_ms": _first40_ms,
		"first40_hp": _first40_hp,
		"first40_hp_u": _first40_hp_u,
		"events": _events.duplicate(true),
	})
