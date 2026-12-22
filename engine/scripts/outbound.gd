extends "res://ui/page.gd"

const ShiftRules := preload("res://scripts/shift_rules.gd")
const PauseOverlayScript := preload("res://scripts/pause_overlay.gd")

signal shift_finished(summary: Dictionary)

var plan := {}
var _tall_phone := false
var _shift_id := ""
var _target := 20
var _time_left := 30.0
var _elapsed := 0.0
var _health_pct := 75.0
var _used_health := 0.0
var _stamina_reduction := 0
var _alcohol_risk := false
var _first_shift := false
var _overtime := false
var _paused := false
var _starting_cd := true
var _from_handoff := false
var _next_scripted_other := false
var _finished := false

# Carry-over + Outbound stats
var _delivered := 0
var _outbound_done := 0
var _bundle4_count := 0
var _gold_count := 0
var _wrong_count := 0
var _max_bundle := 0
var _combo := 0
var _combo5_count := 0
var _first_wrong_coached := false

# Belt & Switch
var _switch_left := true # true = metro(left), false = other(right)
var _belt_speed := 220.0
var _roller_offset := 0.0
var _spawn_timer := 0.0
var _rush_queue := 0
var _rush_active := false
var _rush_pulse := 0.0
var _belt_top_y := 180.0
var _fork_y := 648.0
var _boxes: Array = [] # Array[Dictionary]

# Trucks (0 = metro/left, 1 = other/right)
var _truck_counts := [0, 0]
var _truck_nodes: Array = []
var _truck_beds: Array = []
var _truck_fills: Array = []
var _truck_lbls: Array = []
var _truck_base_y := 860.0

# UI Nodes
var _hud: Control
var _goal_lbl: Label
var _timer_bg: TextureRect
var _timer_lbl: Label
var _hp_fill: TextureRect
var _hp_lbl: Label
var _sound_btn: Button
var _pause_btn: Button
var _roller_clip: Control
var _roller_a: TextureRect
var _roller_b: TextureRect
var _rail_l: TextureRect
var _rail_r: TextureRect
var _switch_arrow: TextureRect
var _check_l: TextureRect
var _check_r: TextureRect
var _box_layer: Control
var _fx_layer: Control
var _feedback_box: Panel
var _feedback_lbl: Label
var _feedback_tween: Tween
var _coach_wrap: Control
var _coach_lbl: Label
var _guide_banner: TextureRect
var _rush_vignette: TextureRect
var _event_banner: Control
var _event_bg: TextureRect
var _event_lbl: Label
var _cd_wrap: Control
var _cd_badge: TextureRect
var _pause_overlay: Control
var _cargo_outline_mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()


func configure(p: Dictionary) -> void:
	plan = p.duplicate(true)


func build() -> void:
	_rng.randomize()
	var vp := get_viewport_rect().size
	_tall_phone = (vp.x / maxf(1.0, vp.y)) < 0.52
	$BgArt.draw.connect(_draw_bg)
	_init_state()
	_build_layout()
	_sync_switch_visuals(true)
	_spawn_box("경기 수원시", true, false, _belt_top_y + 150.0)
	_refresh_hud()
	if _from_handoff:
		# PDF p.27: Integrated handoff skips second countdown; input/timer hold until 0.85s truck wipe completes
		_starting_cd = true
		_cd_wrap.hide()
		_guide_banner.hide()
		_next_scripted_other = true
	else:
		_run_start_countdown()


func begin_after_handoff() -> void:
	_starting_cd = false
	_spawn_timer = 0.75


func _draw_bg() -> void:
	draw_bg_cover($BgArt, "outbound.bg_outbound_warehouse_v2_3x4")


func _init_state() -> void:
	_shift_id = str(plan.get("shift_id", "shift_%d" % Time.get_ticks_msec()))
	_target = maxi(1, int(plan.get("target", 20)))
	_time_left = maxf(5.0, float(plan.get("duration", 30.0)))
	_health_pct = clampf(float(plan.get("health_pct", AppState.player.get("health_pct", 75))), 0.0, 100.0)
	_used_health = float(plan.get("used_health", 0.0))
	_stamina_reduction = int(plan.get("stamina_reduction", 0))
	_alcohol_risk = bool(plan.get("alcohol_risk", false))
	_first_shift = bool(plan.get("first_shift", false))
	_from_handoff = bool(plan.get("from_handoff", false))
	_delivered = int(plan.get("delivered", 0))
	_bundle4_count = int(plan.get("bundle4_count", 0))
	_gold_count = int(plan.get("gold_count", 0))
	_wrong_count = int(plan.get("wrong_count", 0))
	_max_bundle = int(plan.get("max_bundle", 0))
	_elapsed = float(plan.get("elapsed", 0.0))


func _build_layout() -> void:
	var top_y: float = -132.0 if _tall_phone else 12.0
	_belt_top_y = top_y + 154.0
	_fork_y = 660.0 if not _tall_phone else 700.0
	_truck_base_y = 852.0 if not _tall_phone else 930.0

	# --- Top HUD (1760x380 -> 688x148) — always above belt/entry gate/boxes ---
	_hud = Control.new()
	_hud.z_index = 20
	put(self, _hud, "Hud", Rect2(16, top_y, 688, 148))
	var hud_bg := TextureRect.new()
	hud_bg.texture = catalog.texture("outbound.ui_hud_top_panel") if catalog else null
	hud_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud_bg.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, hud_bg, "Bg", Rect2(0, 0, 688, 148))

	# Goal card (560x176 -> 220x69)
	var gcard := TextureRect.new()
	gcard.texture = catalog.texture("outbound.ui_hud_goal_card") if catalog else null
	gcard.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gcard.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gcard.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, gcard, "GoalCard", Rect2(20, 14, 220, 69))
	_goal_lbl = caption(gcard, "Goal", Rect2(8, 18, 204, 42), "0 / %d" % _target, 28 if _tall_phone else 25, INK)

	# Timer card (560x176 -> 220x69)
	_timer_bg = TextureRect.new()
	_timer_bg.texture = catalog.texture("outbound.ui_hud_timer_card_normal") if catalog else null
	_timer_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_timer_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_timer_bg.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, _timer_bg, "TimerCard", Rect2(250, 14, 220, 69))
	_timer_lbl = caption(_timer_bg, "Timer", Rect2(8, 18, 204, 42), "00:30", 28 if _tall_phone else 25, Color("14535a"))

	# Sound & Pause (176x176 -> 72x72)
	_sound_btn = Button.new()
	_sound_btn.pressed.connect(_toggle_sound)
	put(_hud, _sound_btn, "Sound", Rect2(516, 16, 70, 70))
	_sync_sound_btn()

	_pause_btn = Button.new()
	if catalog and Style.image_button(_pause_btn, catalog, "outbound.btn_pause"):
		_pause_btn.text = ""
	else:
		Style.button(_pause_btn, PAPER)
		_pause_btn.text = "Ⅱ"
	_pause_btn.pressed.connect(_open_pause)
	put(_hud, _pause_btn, "Pause", Rect2(598, 16, 70, 70))

	# HP bar
	var htrack := TextureRect.new()
	htrack.texture = catalog.texture("outbound.ui_ingame_hp_track") if catalog else null
	htrack.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	htrack.stretch_mode = TextureRect.STRETCH_SCALE
	htrack.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, htrack, "HpTrack", Rect2(24, 98, 520, 32))
	_hp_fill = TextureRect.new()
	_hp_fill.texture = catalog.texture("outbound.ui_ingame_hp_fill_normal") if catalog else null
	_hp_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hp_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_hp_fill.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, _hp_fill, "HpFill", Rect2(26, 100, 516, 28))
	_hp_lbl = caption(_hud, "HpLbl", Rect2(552, 94, 114, 40), "75%", 25 if _tall_phone else 22, INK)
	if _alcohol_risk and catalog:
		var a19 := TextureRect.new()
		a19.texture = catalog.texture("pantry.alcohol_19")
		a19.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		a19.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		a19.mouse_filter = MOUSE_FILTER_IGNORE
		put(_hud, a19, "Alcohol19", Rect2(474, 24, 38, 38))

	# --- Main Conveyor Belt + Scrolling Roller Tile ---
	var belt_h := _fork_y - _belt_top_y + 18.0
	_roller_clip = Control.new()
	_roller_clip.clip_contents = true
	_roller_clip.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _roller_clip, "RollerClip", Rect2(264, _belt_top_y, 192, belt_h))
	var rtex: Texture2D = catalog.texture("outbound.belt_roller_tile") if catalog else null
	_roller_a = TextureRect.new()
	_roller_a.texture = rtex
	_roller_a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_roller_a.stretch_mode = TextureRect.STRETCH_TILE
	_roller_a.mouse_filter = MOUSE_FILTER_IGNORE
	put(_roller_clip, _roller_a, "RollerA", Rect2(0, 0, 192, belt_h))
	_roller_b = TextureRect.new()
	_roller_b.texture = rtex
	_roller_b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_roller_b.stretch_mode = TextureRect.STRETCH_TILE
	_roller_b.mouse_filter = MOUSE_FILTER_IGNORE
	put(_roller_clip, _roller_b, "RollerB", Rect2(0, -belt_h, 192, belt_h))

	var belt_frame := TextureRect.new()
	belt_frame.texture = catalog.texture("outbound.belt_main_frame") if catalog else null
	belt_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	belt_frame.stretch_mode = TextureRect.STRETCH_SCALE
	belt_frame.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, belt_frame, "BeltFrame", Rect2(238, _belt_top_y - 4.0, 244, belt_h + 12.0))

	var entry_gate := TextureRect.new()
	entry_gate.texture = catalog.texture("outbound.belt_entry_gate") if catalog else null
	entry_gate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	entry_gate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	entry_gate.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, entry_gate, "EntryGate", Rect2(230, _belt_top_y - 26.0, 260, 58))

	# --- Option 1 Curved Glowing Fork Rails (600x560 -> 264x246) ---
	_rail_l = TextureRect.new()
	_rail_l.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rail_l.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rail_l.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _rail_l, "RailLeft", Rect2(114, _fork_y - 10.0, 264, 246))

	_rail_r = TextureRect.new()
	_rail_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rail_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rail_r.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _rail_r, "RailRight", Rect2(342, _fork_y - 10.0, 264, 246))

	# --- Independent Diverter Switch Hub + Rotating Arrow (dead-center on fork junction) ---
	var hub_cy := _fork_y + 32.0
	var hub := TextureRect.new()
	hub.texture = catalog.texture("outbound.ui_switch_hub_base") if catalog else null
	hub.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hub.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hub.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, hub, "SwitchHub", Rect2(360.0 - 76.0, hub_cy - 76.0, 152, 152))

	_switch_arrow = TextureRect.new()
	_switch_arrow.texture = catalog.texture("outbound.ui_switch_arrow") if catalog else null
	_switch_arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_switch_arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_switch_arrow.mouse_filter = MOUSE_FILTER_IGNORE
	# Compensate exact opaque bbox center (0.527, 0.500) so rotating arrow stays dead-center inside octagon
	var arrow_sz := 92.0
	var arrow_piv := Vector2(arrow_sz * 0.527, arrow_sz * 0.500)
	put(self, _switch_arrow, "SwitchArrow", Rect2(360.0 - arrow_piv.x, hub_cy - arrow_piv.y, arrow_sz, arrow_sz))
	_switch_arrow.pivot_offset = arrow_piv

	# --- 2 Bottom Open Top-Down Trucks (480x760 -> 228x361, 1:1) ---
	_truck_nodes.clear()
	_truck_beds.clear()
	_truck_fills.clear()
	_truck_lbls.clear()
	var specs := [
		{"key": "metro", "name": "수도권", "cx": 184.0},
		{"key": "other", "name": "그 외 국내", "cx": 536.0},
	]
	for i: int in 2:
		var sp: Dictionary = specs[i]
		var tw := 228.0
		var th := 361.0
		var twrap := Control.new()
		twrap.mouse_filter = MOUSE_FILTER_IGNORE
		put(self, twrap, "Truck_" + sp.key, Rect2(float(sp.cx) - tw * 0.5, _truck_base_y, tw, th))
		var timg := TextureRect.new()
		timg.texture = catalog.texture("outbound.truck_outbound_empty_" + sp.key) if catalog else null
		timg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		timg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		timg.mouse_filter = MOUSE_FILTER_IGNORE
		put(twrap, timg, "Body", Rect2(0, 0, tw, th))

		# Design/README bed_rect: Rect2(119, 70, 242, 391) on 480x760
		var sx := tw / 480.0
		var sy := th / 760.0
		var bed := Control.new()
		bed.clip_contents = true
		bed.mouse_filter = MOUSE_FILTER_IGNORE
		put(twrap, bed, "Bed", Rect2(119.0 * sx, 70.0 * sy, 242.0 * sx, 391.0 * sy))
		_truck_beds.append(bed)

		# Compact Dock Pill (460x136 -> 220x65) + Active Route Selected Check (PDF p.15-17)
		var pill := Panel.new()
		pill.mouse_filter = MOUSE_FILTER_IGNORE
		var ptex: Texture2D = catalog.texture("outbound.ui_outbound_dock_pill") if catalog else null
		if ptex:
			pill.add_theme_stylebox_override("panel", Style.surface(ptex))
		else:
			paint(pill, Color("1f3246"), 14)
		put(self, pill, "DockPill_" + sp.key, Rect2(float(sp.cx) - 110.0, _truck_base_y + th - 14.0, 220, 66))
		var lbl := caption(pill, "Label", Rect2(10, 4, 200, 32), "%s  0/10" % sp.name, 22 if _tall_phone else 20, INK)
		_truck_lbls.append(lbl)

		var ltrack := TextureRect.new()
		ltrack.texture = catalog.texture("outbound.ui_truck_load_track") if catalog else null
		ltrack.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ltrack.stretch_mode = TextureRect.STRETCH_SCALE
		ltrack.mouse_filter = MOUSE_FILTER_IGNORE
		put(pill, ltrack, "Track", Rect2(16, 38, 188, 18))
		var lfill := TextureRect.new()
		lfill.texture = catalog.texture("outbound.ui_truck_load_fill") if catalog else null
		lfill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lfill.stretch_mode = TextureRect.STRETCH_SCALE
		lfill.mouse_filter = MOUSE_FILTER_IGNORE
		put(pill, lfill, "Fill", Rect2(18, 40, 0, 14))
		_truck_fills.append(lfill)

		var chk := TextureRect.new()
		chk.texture = catalog.texture("outbound.icon_truck_selected_check") if catalog else null
		chk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		chk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chk.mouse_filter = MOUSE_FILTER_IGNORE
		put(pill, chk, "SelectedCheck", Rect2(174, -22, 52, 52))
		if i == 0:
			_check_l = chk
		else:
			_check_r = chk
		_truck_nodes.append(twrap)

	# --- Boxes Layer ---
	_box_layer = Control.new()
	_box_layer.name = "Boxes"
	_box_layer.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _box_layer, "Boxes", Rect2(0, 0, 720, 1280))

	# --- Left Feedback & Boss Coach (large punchy starburst with bold readable text) ---
	_feedback_box = Panel.new()
	_feedback_box.visible = false
	_feedback_box.z_index = 12
	_feedback_box.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _feedback_box, "Feedback", Rect2(2, _belt_top_y + 188.0, 252, 174))
	_feedback_box.pivot_offset = Vector2(126, 87)
	_feedback_lbl = caption(_feedback_box, "Text", Rect2(26, 28, 200, 118), "", 27 if _tall_phone else 25, INK)

	_coach_wrap = Control.new()
	_coach_wrap.visible = false
	_coach_wrap.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _coach_wrap, "BossCoach", Rect2(14, _belt_top_y + 14.0, 210, 240))
	var cframe := TextureRect.new()
	cframe.texture = catalog.texture("outbound.ui_boss_coach_frame") if catalog else null
	cframe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cframe.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(_coach_wrap, cframe, "Frame", Rect2(10, 0, 120, 136))
	var cbust := TextureRect.new()
	cbust.texture = catalog.texture("brief.boss_lv1") if catalog else null
	cbust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cbust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(cframe, cbust, "Bust", Rect2(12, 12, 96, 96))
	var cbub := Panel.new()
	var cbtex: Texture2D = catalog.texture("outbound.ui_boss_coach_bubble") if catalog else null
	if cbtex:
		cbub.add_theme_stylebox_override("panel", Style.surface(cbtex))
	put(_coach_wrap, cbub, "Bubble", Rect2(0, 126, 208, 110))
	_coach_lbl = caption(cbub, "Text", Rect2(14, 12, 180, 86), "물량 폭주!\n집중하십쇼!", 21, INK)

	# --- Guide Tap Banner (1160x160 -> 580x80) ---
	_guide_banner = TextureRect.new()
	_guide_banner.texture = catalog.texture("outbound.ui_guide_tap_banner") if catalog else null
	_guide_banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_guide_banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_guide_banner.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _guide_banner, "GuideTap", Rect2(70, _fork_y + 92.0, 580, 80))

	# --- Rush Warning Vignette (full screen) ---
	_rush_vignette = TextureRect.new()
	_rush_vignette.texture = catalog.texture("outbound.fx_rush_warning_vignette") if catalog else null
	_rush_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rush_vignette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_rush_vignette.mouse_filter = MOUSE_FILTER_IGNORE
	_rush_vignette.visible = false
	put(self, _rush_vignette, "RushVignette", Rect2(-240, -240, 1200, 1800))

	# --- Event Banner (1080x200 -> 540x100) ---
	_event_banner = Control.new()
	_event_banner.visible = false
	_event_banner.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _event_banner, "EventBanner", Rect2(90, _belt_top_y + 8.0, 540, 100))
	_event_bg = TextureRect.new()
	_event_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_event_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(_event_banner, _event_bg, "Bg", Rect2(0, 0, 540, 100))
	_event_lbl = caption(_event_banner, "Text", Rect2(20, 10, 500, 80), "", 30, Color("fff8e3"))

	# --- FX Layer + Start Countdown ---
	_fx_layer = Control.new()
	_fx_layer.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _fx_layer, "FxLayer", Rect2(0, 0, 720, 1280))

	_cd_wrap = Control.new()
	_cd_wrap.size = Vector2(180, 180)
	_cd_wrap.position = Vector2(270, _fork_y - 220)
	_cd_wrap.pivot_offset = Vector2(90, 90)
	_cd_wrap.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_cd_wrap)
	_cd_badge = TextureRect.new()
	_cd_badge.size = Vector2(180, 180)
	_cd_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cd_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cd_wrap.add_child(_cd_badge)

	# --- Pause Overlay ---
	_pause_overlay = PauseOverlayScript.new()
	_pause_overlay.z_index = 50
	add_child(_pause_overlay)
	_pause_overlay.setup(catalog, _tall_phone)
	_pause_overlay.resumed.connect(_on_pause_resumed)
	_pause_overlay.gave_up.connect(_on_pause_gave_up)


func _run_start_countdown() -> void:
	_starting_cd = true
	_cd_wrap.show()
	for num: int in [3, 2, 1]:
		_cd_badge.texture = catalog.texture("brief.cd%d" % num) if catalog else null
		_cd_wrap.scale = Vector2(0.7, 0.7)
		var tw := create_tween()
		tw.tween_property(_cd_wrap, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		AppState.play_sfx("S13")
		await get_tree().create_timer(0.75).timeout
		if not is_inside_tree():
			return
	_cd_wrap.hide()
	_starting_cd = false
	_spawn_timer = 1.05
	var tw2 := create_tween()
	tw2.tween_interval(2.0)
	tw2.tween_property(_guide_banner, "modulate:a", 0.0, 0.4)
	tw2.tween_callback(func(): _guide_banner.hide())


func _input(event: InputEvent) -> void:
	if _paused or _finished or _starting_cd or not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos := get_local_mouse_position()
		# Ignore taps on top HUD buttons
		if Rect2(_hud.position, _hud.size).has_point(pos):
			return
		_switch_left = not _switch_left
		AppState.play_sfx("S03")
		_sync_switch_visuals(false)


func _sync_switch_visuals(instant: bool) -> void:
	_rail_l.texture = catalog.texture("outbound.belt_fork_rail_left_active" if _switch_left else "outbound.belt_fork_rail_left_inactive") if catalog else null
	_rail_r.texture = catalog.texture("outbound.belt_fork_rail_right_inactive" if _switch_left else "outbound.belt_fork_rail_right_active") if catalog else null
	if _check_l:
		_check_l.visible = _switch_left
	if _check_r:
		_check_r.visible = not _switch_left
	# Design/README: default arrow points right -> 145 deg left, 35 deg right
	var target_deg := 145.0 if _switch_left else 35.0
	if instant:
		_switch_arrow.rotation_degrees = target_deg
	else:
		var tw := create_tween()
		tw.tween_property(_switch_arrow, "rotation_degrees", target_deg, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _paused or _finished or _starting_cd:
		return
	_elapsed += delta
	_time_left = maxf(0.0, _time_left - delta)
	_refresh_timer_only()
	if _time_left <= 0.0:
		_finish_shift("time_up", false)
		return

	# Scroll roller tile continuously
	var bh := _roller_clip.size.y
	_roller_offset = fmod(_roller_offset + _belt_speed * delta, bh)
	_roller_a.position.y = _roller_offset
	_roller_b.position.y = _roller_offset - bh

	# Rush vignette pulse
	if _rush_active:
		_rush_pulse += delta * 6.0
		_rush_vignette.modulate.a = 0.45 + 0.35 * sin(_rush_pulse)

	# Spawn parcels
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_next_box()
		if _rush_queue > 0:
			_rush_queue -= 1
			_spawn_timer = 0.72
			if _rush_queue == 0:
				_spawn_timer = 1.85 # Longer gap after 3-box rush (4-4 spec)
				_end_rush()
		else:
			_spawn_timer = 1.35

	# Advance parcels on belt
	for i: int in range(_boxes.size() - 1, -1, -1):
		var b: Dictionary = _boxes[i]
		var node: Control = b.node
		if b.state == "belt":
			b.y = float(b.y) + _belt_speed * delta
			node.position.y = float(b.y) - 92.0
			if float(b.y) >= _fork_y:
				_resolve_box_at_fork(b)
		elif b.state == "chute":
			b.t = float(b.t) + delta * 3.1
			var u := clampf(float(b.t), 0.0, 1.0)
			var dest_x := 184.0 if bool(b.routed_left) else 536.0
			var dest_y := _truck_base_y + 90.0
			node.position = Vector2(lerpf(360.0, dest_x, u) - 92.0, lerpf(_fork_y, dest_y, u) - 92.0)
			if u >= 1.0:
				_box_arrived_at_truck(b)
				node.queue_free()
				_boxes.remove_at(i)


func _spawn_next_box() -> void:
	if _next_scripted_other:
		_next_scripted_other = false
		_spawn_box("부산 남구", false, false, _belt_top_y + 20.0)
		return
	var is_metro := _rng.randf() < 0.5
	var pool: Array = ShiftRules.METRO_ADDRESSES if is_metro else ShiftRules.OTHER_ADDRESSES
	var addr: String = pool[_rng.randi_range(0, pool.size() - 1)]
	var is_gold := _rng.randf() < 0.12
	_spawn_box(addr, is_metro, is_gold, _belt_top_y + 20.0)


func _spawn_box(addr: String, is_metro: bool, is_gold: bool, start_y: float) -> void:
	# Enlarged 184x184 parcel box; white waybill label spans x=0.219..0.779, y=0.486..0.675 (above barcode)
	var bsz := 184.0
	var wrap := Control.new()
	wrap.mouse_filter = MOUSE_FILTER_IGNORE
	put(_box_layer, wrap, "Box%d" % Time.get_ticks_msec(), Rect2(360.0 - bsz * 0.5, start_y - bsz * 0.5, bsz, bsz))
	var tex_id := "outbound.box_parcel_gold" if is_gold else "outbound.box_parcel_default"
	var img := TextureRect.new()
	img.texture = catalog.texture(tex_id) if catalog else null
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = MOUSE_FILTER_IGNORE
	put(wrap, img, "Img", Rect2(0, 0, bsz, bsz))
	var fsz := 18 if addr.length() > 5 else 20
	var lbl := caption(wrap, "Addr", Rect2(38, 90, 108, 34), addr, fsz, INK)
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	_boxes.append({
		"node": wrap, "addr": addr, "is_metro": is_metro, "gold": is_gold,
		"y": start_y, "state": "belt", "routed_left": true, "ok": false, "t": 0.0,
	})


func _resolve_box_at_fork(b: Dictionary) -> void:
	b.state = "chute"
	b.routed_left = _switch_left
	var ok: bool = (_switch_left == bool(b.is_metro))
	b.ok = ok
	# Stamp check/wrong badge on box
	var bdg := TextureRect.new()
	bdg.texture = catalog.texture("outbound.badge_box_check" if ok else "outbound.badge_box_wrong") if catalog else null
	bdg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bdg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(b.node, bdg, "ResultBadge", Rect2(88, 6, 54, 54))

	if ok:
		_delivered += 1
		_outbound_done += 1
		_combo += 1
		if bool(b.gold):
			_gold_count += 1
		var hit_combo5 := (_combo > 0 and _combo % 5 == 0)
		if hit_combo5:
			_combo5_count += 1
		var cost := ShiftRules.carry_stamina_cost(1, _stamina_reduction)
		var next_hp := ShiftRules.apply_stamina_delta(_health_pct, cost)
		_used_health += (_health_pct - next_hp)
		_health_pct = next_hp
		AppState.play_sfx("S04")
		var ok_msg := ("+1개 · %d연속!\n+₩1,000" % _combo) if hit_combo5 else ("+1개\n%d연속" % _combo)
		_show_feedback(true, ok_msg)
		if not _overtime and _delivered >= _target:
			_overtime = true
			_show_event_banner("outbound.ui_event_banner_outbound_overtime", "출고 잔업! (+₩1,500/개)")
		elif _outbound_done > 0 and _outbound_done % 8 == 0 and not _rush_active:
			_start_rush()
	else:
		_wrong_count += 1
		_combo = 0
		var cost := ShiftRules.mistake_stamina_cost(_stamina_reduction)
		var next_hp := ShiftRules.apply_stamina_delta(_health_pct, cost)
		_used_health += (_health_pct - next_hp)
		_health_pct = next_hp
		AppState.play_sfx("S18")
		_show_feedback(false, "오분류!\n연속 종료")
		if not _first_wrong_coached and not _rush_active:
			_first_wrong_coached = true
			var parts := str(b.addr).split(" ")
			var city := parts[1] if parts.size() > 1 else str(b.addr)
			var zone := "수도권!" if bool(b.is_metro) else "그 외 국내!"
			_show_mistake_coach("%s →\n%s" % [city, zone])

	_refresh_hud()
	if not ok and _alcohol_risk:
		_finish_shift("alcohol_gameover", false)
		return
	if _health_pct <= 0.0:
		_finish_shift("stamina_zero", false)


func _get_cargo_outline_mat() -> ShaderMaterial:
	if _cargo_outline_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
uniform vec4 outline_color : source_color = vec4(0.10, 0.06, 0.04, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.04, 0.02, 0.01, 0.65);
uniform float outline_px = 6.0;
uniform vec2 shadow_offset_px = vec2(18.0, 24.0);
uniform float shadow_blur_px = 12.0;

float sample_alpha(sampler2D tex, vec2 uv) {
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	return texture(tex, uv).a;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a >= 0.98) {
		COLOR = c;
	} else {
		vec2 opx = TEXTURE_PIXEL_SIZE * outline_px;
		float a_out = 0.0;
		for (int i = 0; i < 12; i++) {
			float ang = float(i) * 0.52359877;
			a_out = max(a_out, sample_alpha(TEXTURE, UV + vec2(cos(ang), sin(ang)) * opx));
		}
		float edge = smoothstep(0.20, 0.60, a_out);
		vec4 out_col = vec4(outline_color.rgb, edge * outline_color.a);

		vec2 suv = UV - TEXTURE_PIXEL_SIZE * shadow_offset_px;
		vec2 bpx = TEXTURE_PIXEL_SIZE * shadow_blur_px;
		float sh = sample_alpha(TEXTURE, suv);
		for (int j = 0; j < 8; j++) {
			float ang = float(j) * 0.78539816;
			sh += sample_alpha(TEXTURE, suv + vec2(cos(ang), sin(ang)) * bpx);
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


func _box_arrived_at_truck(b: Dictionary) -> void:
	if not bool(b.ok):
		return
	var tidx := 0 if bool(b.routed_left) else 1
	_truck_counts[tidx] += 1
	var bed: Control = _truck_beds[tidx]
	# Sequential bottom-up (inner cab wall -> tailgate) neatly packed rows, then 2nd tier stacked on top
	var slots := [
		Vector3(0.28, 0.83, 0.72), Vector3(0.72, 0.83, 0.72),
		Vector3(0.28, 0.56, 0.72), Vector3(0.72, 0.56, 0.72),
		Vector3(0.28, 0.29, 0.70), Vector3(0.72, 0.29, 0.70),
		Vector3(0.34, 0.72, 0.68), Vector3(0.67, 0.71, 0.68),
		Vector3(0.34, 0.44, 0.68), Vector3(0.67, 0.43, 0.68),
	]
	var rots := [-2.0, 2.0, -1.5, 2.0, -2.0, 1.5, -3.5, 3.0, -3.0, 3.5]
	var slot_no: int = _truck_counts[tidx] - 1
	var sp: Vector3 = slots[slot_no % slots.size()]
	var sz := bed.size.x * sp.z
	var bx := TextureRect.new()
	bx.texture = catalog.texture("outbound.box_parcel_gold" if bool(b.gold) else "outbound.box_parcel_default") if catalog else null
	bx.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bx.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bx.mouse_filter = MOUSE_FILTER_IGNORE
	bx.material = _get_cargo_outline_mat()
	var px := sp.x * bed.size.x - sz * 0.5
	var py := sp.y * bed.size.y - sz * 0.5
	put(bed, bx, "Parcel%d" % slot_no, Rect2(px, py, sz, sz))
	bx.pivot_offset = Vector2(sz * 0.5, sz * 0.5)
	bx.rotation_degrees = rots[slot_no % rots.size()]
	bx.scale = Vector2(0.45, 0.45)
	var tw := create_tween()
	tw.tween_property(bx, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _truck_counts[tidx] >= 10:
		_depart_truck(tidx)
	_refresh_hud()


func _depart_truck(tidx: int) -> void:
	_truck_counts[tidx] = 0
	var tnode: Control = _truck_nodes[tidx]
	var bed: Control = _truck_beds[tidx]
	var cx := 184.0 if tidx == 0 else 536.0

	var spark := TextureRect.new()
	spark.texture = catalog.texture("outbound.fx_truck_full_spark") if catalog else null
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(_fx_layer, spark, "Spark%d" % Time.get_ticks_msec(), Rect2(cx - 96, _truck_base_y - 20, 192, 128))

	var bub := TextureRect.new()
	bub.texture = catalog.texture("outbound.ui_truck_depart_bubble") if catalog else null
	bub.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bub.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(_fx_layer, bub, "Bub%d" % Time.get_ticks_msec(), Rect2(cx - 80, _truck_base_y - 68, 160, 80))

	var puff := TextureRect.new()
	puff.texture = catalog.texture("outbound.fx_truck_exhaust_puff") if catalog else null
	puff.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	puff.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(_fx_layer, puff, "Puff%d" % Time.get_ticks_msec(), Rect2(cx - 48, _truck_base_y + 240, 96, 96))

	var tw := create_tween()
	tw.tween_property(tnode, "position:y", _truck_base_y + 320.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): clear_list(bed))
	tw.tween_property(tnode, "position:y", _truck_base_y, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var tw2 := create_tween()
	tw2.tween_property(spark, "modulate:a", 0.0, 0.6)
	tw2.parallel().tween_property(bub, "modulate:a", 0.0, 0.85)
	tw2.parallel().tween_property(puff, "modulate:a", 0.0, 0.65)
	tw2.tween_callback(func():
		for n in [spark, bub, puff]:
			if is_instance_valid(n): n.queue_free())


func _start_rush() -> void:
	_rush_active = true
	_rush_queue = 3
	_rush_vignette.show()
	_coach_lbl.text = "물량 폭주!\n집중하십쇼!"
	_coach_wrap.show()
	_show_event_banner("outbound.ui_event_banner_rush", "물량 폭주! 3연속 집중!")


func _end_rush() -> void:
	_rush_active = false
	_rush_vignette.hide()
	_coach_wrap.hide()


func _show_mistake_coach(msg: String) -> void:
	_coach_lbl.text = msg
	_coach_wrap.show()
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_callback(func():
		if not _rush_active and is_instance_valid(_coach_wrap):
			_coach_wrap.hide())


func _show_feedback(ok: bool, msg: String) -> void:
	var tex: Texture2D = catalog.texture("outbound.ui_feedback_ok_panel" if ok else "outbound.ui_feedback_wrong_panel") if catalog else null
	if tex:
		_feedback_box.add_theme_stylebox_override("panel", Style.surface(tex))
	_feedback_lbl.add_theme_color_override("font_color", INK if ok else Color("b51a14"))
	_feedback_lbl.text = msg
	_feedback_box.modulate.a = 1.0
	_feedback_box.scale = Vector2(0.78, 0.78)
	_feedback_box.show()
	if _feedback_tween and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(_feedback_box, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_feedback_tween.tween_interval(1.05)
	_feedback_tween.tween_property(_feedback_box, "modulate:a", 0.0, 0.25)
	_feedback_tween.tween_callback(func(): _feedback_box.hide())


func _show_event_banner(tex_id: String, msg: String) -> void:
	_event_bg.texture = catalog.texture(tex_id) if catalog else null
	_event_lbl.text = msg
	_event_banner.modulate.a = 1.0
	_event_banner.show()
	var tw := create_tween()
	tw.tween_interval(1.3)
	tw.tween_property(_event_banner, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func(): _event_banner.hide())


func _refresh_hud() -> void:
	_goal_lbl.text = ("잔업 +%d" % (_delivered - _target)) if _overtime else ("%d / %d" % [_delivered, _target])
	var hp_i := clampi(int(round(_health_pct)), 0, 100)
	_hp_lbl.text = "%d%%" % hp_i
	_hp_fill.size.x = 516.0 * clampf(_health_pct / 100.0, 0.0, 1.0)
	var hp_tex_id := "outbound.ui_ingame_hp_fill_critical" if hp_i <= 10 else (
			"outbound.ui_ingame_hp_fill_normal" if hp_i >= 30 else "outbound.ui_ingame_hp_fill_warning")
	_hp_fill.texture = catalog.texture(hp_tex_id) if catalog else null
	var names := ["수도권", "그 외 국내"]
	for i: int in 2:
		_truck_lbls[i].text = "%s  %d/10" % [names[i], _truck_counts[i]]
		_truck_fills[i].size.x = 184.0 * clampf(float(_truck_counts[i]) / 10.0, 0.0, 1.0)
		_truck_fills[i].texture = catalog.texture("outbound.ui_truck_load_fill_full" if _truck_counts[i] >= 9 else "outbound.ui_truck_load_fill") if catalog else null
	_refresh_timer_only()


func _refresh_timer_only() -> void:
	var sec := ceili(_time_left)
	_timer_lbl.text = "%02d:%02d" % [sec / 60, sec % 60]
	var urgent := sec <= 10
	_timer_lbl.add_theme_color_override("font_color", Color("c92f25") if urgent else Color("14535a"))
	_timer_bg.texture = catalog.texture("outbound.ui_hud_timer_card_urgent" if urgent else "outbound.ui_hud_timer_card_normal") if catalog else null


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
	if _paused or _finished or _starting_cd:
		return
	AppState.play_sfx("S03")
	_paused = true
	_pause_overlay.open_pause({
		"delivered": _delivered,
		"target": _target,
		"time_left": _time_left,
		"health_pct": _health_pct,
		"overtime": _overtime,
		"alcohol": _alcohol_risk,
	})


func _on_pause_resumed() -> void:
	_paused = false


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
	shift_finished.emit({
		"shift_id": _shift_id,
		"delivered": _delivered,
		"target": _target,
		"bundle4_count": _bundle4_count,
		"combo5_count": _combo5_count,
		"gold_count": _gold_count,
		"wrong_count": _wrong_count,
		"max_bundle": _max_bundle,
		"end_health_pct": _health_pct,
		"used_health": _used_health,
		"reason": reason,
		"gave_up": gave_up,
		"alcohol_consumed": _alcohol_risk,
		"elapsed_sec": _elapsed,
	})
