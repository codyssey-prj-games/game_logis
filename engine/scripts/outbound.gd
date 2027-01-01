extends "res://ui/page.gd"

const ShiftRules := preload("res://scripts/shift_rules.gd")
const PauseOverlayScript := preload("res://scripts/pause_overlay.gd")
const BAY_X_FRAC := [0.226, 0.774]
const BOX_SZ := 196.0
const BOX_HALF := 98.0
const BELT_TRAVEL_MS := 1700.0
const SHAPE_COACH := {1: "파랑 동그라미", 2: "청록 세모", 3: "주황 네모", 4: "노랑 별"}

signal shift_finished(summary: Dictionary)

var plan := {}
var _tall_phone := false
var _wide_tablet := false
var _dock_fill_max_w := 184.0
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
var _from_brief := false
var _outbound_goal := 20
var _truck_departing := [false, false]
var _truck_tweens: Array = [null, null]
var _banner_tween: Tween
var _coach_tween: Tween
var _guide_tween: Tween
var _cd_tween: Tween
var _last_timer_sec := -1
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
var _max_combo := 0
var _combo5_count := 0
var _first_wrong_coached := false

# Belt & Switch
var _switch_left := true # true = metro(left), false = other(right)
var _belt_speed := 220.0
var _roller_offset := 0.0
var _spawn_elapsed := 0.0
var _spawn_base_interval := 1.05
var _rush_queue := 0
var _rush_active := false
var _rush_pulse := 0.0
var _boost_pointer_id := -99 # -99 none, -2 mouse left, >=0 screen touch index
var _boost_active := false
var _boost_pulse := 0.0
var _belt_top_y := 180.0
var _fork_y := 648.0
var _boxes: Array = [] # Array[Dictionary]
var _outbound_plan: Array = []
var _plan_spawn_idx := 0
var _min_gap_ms := ShiftRules.OUTBOUND_MIN_GAP_MS
var _belt_cfg: Dictionary = {}
var _plan_seed := 0
var _plan_mode := "outbound_only"
var _belt_state := {"clock_ms": 0, "remaining_ms": ShiftRules.OUTBOUND_FIRST_JUNCTION_MS, "boost": false}
var _first40_ms := 0
var _first40_hp := 0.0
var _first40_hp_u := 0
var _health_u := 750000
var _used_health_u := 0
var _total_time_ms := 30000
var _elapsed_ms := 0
var _last_event_ms := 0
var _pause_elapsed_ms := 0
var _seq := 0
var _plan_judge_idx := 0
var _unflushed_events := 0
var _last_flush_ticks := 0
var _stamina_outbound_u := 3500
var _stamina_mistake_u := 5000
var _events: Array = []

# Trucks (0 = metro/left, 1 = other/right)
var _bay_xs := [163.0, 557.0]
var _truck_counts := [0, 0]
var _truck_nodes: Array = []
var _truck_beds: Array = []
var _truck_fills: Array = []
var _truck_lbls: Array = []
var _truck_arrows: Array = []
var _truck_checks: Array = []
var _drop_arrow_pulse := 0.0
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
var _switch_tween: Tween
var _box_layer: Control
var _fx_layer: Control
var _feedback_box: Panel
var _feedback_lbl: Label
var _feedback_tween: Tween
var _coach_wrap: Control
var _coach_bubble: Panel
var _coach_lbl: Label
var _boost_badge: TextureRect
var _boost_shadow: TextureRect
var _boost_mat: ShaderMaterial
var _boost_tween: Tween
var _boost_sheen_tween: Tween
var _boost_base_pos := Vector2.ZERO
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
	var aspect := vp.x / maxf(1.0, vp.y)
	_tall_phone = aspect < 0.52
	_wide_tablet = aspect > 0.64
	$BgArt.draw.connect(_draw_bg)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_init_state()
	_build_layout()
	_sync_switch_visuals(true)
	_refresh_hud()
	AppState.play_bgm("B03")
	if _from_handoff:
		# PDF p.27: Integrated handoff skips second countdown; belt already runs, first parcel enters right after wipe completes
		_starting_cd = true
		_cd_wrap.hide()
		_guide_banner.hide()
		_next_scripted_other = false
		AppState.start_loop_sfx("S15", 1.0)
	elif _from_brief:
		# Plan v2.11 BRIEF-02-3: Stage 2 enters directly after Brief 3-2-1 without duplicate countdown
		_starting_cd = false
		_cd_wrap.hide()
		_sync_belt_boxes()
		_spawn_elapsed = 0.0
		_schedule_guide_fade()
		AppState.start_loop_sfx("S15", 1.0)
	else:
		_sync_belt_boxes()
		_run_start_countdown()


func _exit_tree() -> void:
	AppState.stop_loop_sfx()


func _on_viewport_resized() -> void:
	if not is_inside_tree() or _hud == null:
		return
	var vp := get_viewport_rect().size
	var aspect := vp.x / maxf(1.0, vp.y)
	_tall_phone = aspect < 0.52
	_wide_tablet = aspect > 0.64
	var safe := safe_canvas()
	var top_y: float = (safe.position.y + 28.0) if _tall_phone else maxf(12.0, safe.position.y + 12.0)
	_belt_top_y = top_y + 154.0
	_truck_base_y = minf(safe.end.y - 438.0, 930.0) if _tall_phone else minf(safe.end.y - 428.0, 852.0)
	_fork_y = _truck_base_y - 192.0
	_hud.position.y = top_y
	var belt_h := _fork_y - _belt_top_y + 18.0
	_roller_clip.position = Vector2(264, _belt_top_y)
	_roller_clip.size = Vector2(192, belt_h)
	_roller_a.size = Vector2(192, belt_h)
	_roller_b.size = Vector2(192, belt_h)
	var bf: Control = get_node_or_null("BeltFrame")
	if bf:
		bf.position = Vector2(238, _belt_top_y - 4.0)
		bf.size = Vector2(244, belt_h + 12.0)
	var eg: Control = get_node_or_null("EntryGate")
	if eg:
		eg.position = Vector2(230, _belt_top_y - 26.0)
	var rail_w := 296.0 if _wide_tablet else 264.0
	var rail_h := roundf(rail_w * 560.0 / 600.0)
	_rail_l.position = Vector2(378.0 - rail_w, _fork_y - 12.0)
	_rail_l.size = Vector2(rail_w, rail_h)
	_rail_r.position = Vector2(342.0, _fork_y - 12.0)
	_rail_r.size = Vector2(rail_w, rail_h)
	var hub_cy := _fork_y + 32.0
	var hub: Control = get_node_or_null("SwitchHub")
	if hub:
		hub.position = Vector2(360.0 - 76.0, hub_cy - 76.0)
	var arrow_sz := 92.0
	var arrow_piv := Vector2(arrow_sz * 0.527, arrow_sz * 0.500)
	_switch_arrow.position = Vector2(360.0 - arrow_piv.x, hub_cy - arrow_piv.y)
	var canvas_bays := stage_canvas()
	if _wide_tablet:
		_bay_xs = [136.0, 584.0]
	else:
		_bay_xs = [
			canvas_bays.position.x + canvas_bays.size.x * BAY_X_FRAC[0],
			canvas_bays.position.x + canvas_bays.size.x * BAY_X_FRAC[1],
		]
	var keys := ["metro", "other"]
	var tw := 228.0
	var th := 361.0
	var dsh_sz := 64.0 if _tall_phone else (58.0 if _wide_tablet else 52.0)
	var pill_w := 260.0 if _tall_phone else (268.0 if _wide_tablet else 220.0)
	var pill_h := roundf(pill_w * 136.0 / 460.0)
	var track_w := pill_w - 32.0
	_dock_fill_max_w = track_w - 4.0
	for i: int in _truck_nodes.size():
		var twrap: Control = _truck_nodes[i]
		if not _truck_departing[i]:
			twrap.position = Vector2(_bay_xs[i] - tw * 0.5, _truck_base_y)
		else:
			twrap.position.x = _bay_xs[i] - tw * 0.5
		for si: int in 2:
			var sicon: Control = twrap.get_node_or_null("DockShape%d" % si)
			if sicon:
				var bx := (tw * 0.5 - dsh_sz - 2.0) if si == 0 else (tw * 0.5 + 2.0)
				sicon.position = Vector2(bx, th * 0.635 if _tall_phone else th * 0.648)
				sicon.size = Vector2(dsh_sz, dsh_sz)
		var pill: Control = get_node_or_null("DockPill_" + keys[i])
		if pill:
			pill.position = Vector2(_bay_xs[i] - pill_w * 0.5, _truck_base_y + th + (16.0 if _tall_phone else -14.0))
			pill.size = Vector2(pill_w, pill_h)
			var plbl: Label = pill.get_node_or_null("Label")
			if plbl:
				plbl.size = Vector2(pill_w - 20.0, pill_h * 0.55)
				plbl.add_theme_font_size_override("font_size", 28 if (_tall_phone or _wide_tablet) else 22)
			var track_y := roundf(pill_h * 0.65)
			var track_h := roundf(pill_h * 0.22)
			var trk: Control = pill.get_node_or_null("Track")
			if trk:
				trk.position = Vector2(16, track_y)
				trk.size = Vector2(track_w, track_h)
			var fl: Control = pill.get_node_or_null("Fill")
			if fl:
				fl.position = Vector2(18, track_y + 2.0)
				fl.size.y = maxf(8.0, track_h - 4.0)
			var schk: Control = pill.get_node_or_null("SelectedCheck")
			if schk:
				var chk_sz := 44.0 if (_tall_phone or _wide_tablet) else 40.0
				schk.position = Vector2(pill_w - chk_sz * 0.65, -chk_sz * 0.35)
				schk.size = Vector2(chk_sz, chk_sz)
	_coach_wrap.position = Vector2(-72.0 if _wide_tablet else 18.0, _fork_y - 310.0)
	_feedback_box.position = Vector2(556.0 if _wide_tablet else 474.0, _fork_y - 336.0)
	_boost_base_pos = Vector2(604.0 if _wide_tablet else 522.0, _fork_y - 160.0)
	_boost_badge.position = _boost_base_pos + (Vector2(0, 6.0) if _boost_active else Vector2.ZERO)
	if not _boost_active:
		_play_boost_idle_anim()
	_guide_banner.position = Vector2(70, _fork_y + 114.0)
	_event_banner.position = Vector2(90, _belt_top_y + 8.0)
	_cd_wrap.position = Vector2(270, _fork_y - 220.0)
	_refresh_hud()
	$BgArt.queue_redraw()


func begin_after_handoff() -> void:
	_starting_cd = false
	_spawn_elapsed = 0.0
	var p0 := _get_plan_box(_plan_judge_idx)
	_belt_state = {
		"clock_ms": _elapsed_ms,
		"remaining_ms": int(p0.get("gap_ms", ShiftRules.OUTBOUND_FIRST_JUNCTION_MS)),
		"boost": false,
	}
	AppState.start_loop_sfx("S15", 1.35 if _boost_active else 1.0)
	_sync_belt_boxes()


func _draw_bg() -> void:
	var tex: Texture2D = catalog.texture("outbound.bg_outbound_warehouse_v2_3x4") if catalog else null
	if not tex:
		draw_bg_cover($BgArt, "outbound.bg_outbound_warehouse_v2_3x4")
		return
	# Split warehouse floor (0..1930) and asphalt parking bay (1930..2560) so curb aligns right behind truck tops across all 3 resolutions
	var canvas := stage_canvas()
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var curb_src := 1930.0
	var curb_dst := _truck_base_y + 12.0
	var dst_w := canvas.size.x
	var scale_x := dst_w / tw
	var top_h := maxf(10.0, curb_dst - canvas.position.y)
	var src_top_h := minf(curb_src, top_h / scale_x)
	var src_top_y := curb_src - src_top_h
	$BgArt.draw_texture_rect_region(tex, Rect2(canvas.position.x, canvas.position.y, dst_w, top_h),
			Rect2(0, src_top_y, tw, src_top_h))
	var bot_h := maxf(10.0, canvas.end.y - curb_dst)
	if _wide_tablet:
		# Align asphalt parking bay yellow lines dead-center to [136, 584] trucks and seamlessly extend outer gray asphalt
		var bay_span_w := (float(_bay_xs[1]) - float(_bay_xs[0])) / (BAY_X_FRAC[1] - BAY_X_FRAC[0])
		var bay_left := float(_bay_xs[0]) - bay_span_w * BAY_X_FRAC[0]
		var bay_right := bay_left + bay_span_w
		if bay_left > canvas.position.x:
			$BgArt.draw_texture_rect_region(tex, Rect2(canvas.position.x, curb_dst, bay_left - canvas.position.x, bot_h),
					Rect2(0.0, curb_src, tw * 0.04, th - curb_src))
		$BgArt.draw_texture_rect_region(tex, Rect2(bay_left, curb_dst, bay_span_w, bot_h),
				Rect2(0.0, curb_src, tw, th - curb_src))
		if bay_right < canvas.end.x:
			$BgArt.draw_texture_rect_region(tex, Rect2(bay_right, curb_dst, canvas.end.x - bay_right, bot_h),
					Rect2(tw * 0.96, curb_src, tw * 0.04, th - curb_src))
	else:
		$BgArt.draw_texture_rect_region(tex, Rect2(canvas.position.x, curb_dst, dst_w, bot_h),
				Rect2(0, curb_src, tw, th - curb_src))


func _init_state() -> void:
	_shift_id = str(plan.get("shift_id", "shift_%d" % Time.get_ticks_msec()))
	_target = maxi(1, int(plan.get("target", 15)))
	_elapsed = float(plan.get("elapsed", 0.0))
	_elapsed_ms = int(plan.get("elapsed_ms", int(round(_elapsed * 1000.0))))
	_total_time_ms = int(plan.get("total_time_ms", _elapsed_ms + int(round(maxf(5.0, float(plan.get("duration", 30.0))) * 1000.0))))
	_time_left = maxf(0.0, float(_total_time_ms - _elapsed_ms) / 1000.0)
	if plan.has("health_u"):
		_health_u = clampi(int(plan.health_u), 0, Rules.MAX_HP_U)
	elif AppState.player.has("health_u") and not plan.has("health_pct"):
		_health_u = clampi(int(AppState.player.health_u), 0, Rules.MAX_HP_U)
	else:
		_health_u = clampi(int(round(float(plan.get("health_pct", AppState.player.get("health_pct", 75))) * 10000.0)), 0, Rules.MAX_HP_U)
	_health_pct = float(_health_u) / 10000.0
	_used_health_u = int(plan.get("used_health_u", int(round(float(plan.get("used_health", 0.0)) * 10000.0))))
	_used_health = float(_used_health_u) / 10000.0
	var scost: Dictionary = plan.get("stamina_cost", {})
	if not scost.is_empty():
		_stamina_outbound_u = int(scost.get("outbound_u", 3500))
		_stamina_mistake_u = int(scost.get("mistake_u", 5000))
	_stamina_reduction = int(plan.get("stamina_reduction", 0))
	_alcohol_risk = bool(plan.get("alcohol_risk", false))
	_first_shift = bool(plan.get("first_shift", false))
	_from_handoff = bool(plan.get("from_handoff", false))
	_from_brief = bool(plan.get("from_brief", false))
	_delivered = int(plan.get("delivered", 0))
	_outbound_goal = maxi(1, _target - _delivered) if _from_handoff else _target
	_bundle4_count = int(plan.get("bundle4_count", 0))
	_gold_count = int(plan.get("gold_count", 0))
	_wrong_count = int(plan.get("wrong_count", 0))
	_max_bundle = int(plan.get("max_bundle", 0))
	_first40_ms = int(plan.get("first40_ms", 0))
	_first40_hp = float(plan.get("first40_hp", 0.0))
	_first40_hp_u = int(plan.get("first40_hp_u", int(round(_first40_hp * 10000.0))))
	_events = plan.get("events", []).duplicate(true)
	_seq = int(plan.get("seq", _events.size()))
	_last_event_ms = _elapsed_ms
	_pause_elapsed_ms = 0
	_unflushed_events = 0
	_last_flush_ticks = Time.get_ticks_msec()
	var bc: Dictionary = plan.get("belt_config", {})
	_belt_cfg = bc.duplicate(true)
	_min_gap_ms = int(bc.get("min_gap_ms", ShiftRules.OUTBOUND_MIN_GAP_MS))
	_plan_seed = int(plan.get("seed", int(Time.get_ticks_usec()) & 0x7FFFFFFF))
	_plan_mode = str(plan.get("mode", "outbound_only"))
	var raw_plan: Array = plan.get("outbound_plan", [])
	if not raw_plan.is_empty():
		_outbound_plan = raw_plan.duplicate(true)
	else:
		_outbound_plan = ShiftRules.outbound_plan_for(_plan_seed, maxi(30000, _total_time_ms), _plan_mode)
	_plan_spawn_idx = 0
	_plan_judge_idx = 0
	var first_box := _get_plan_box(0)
	var first_gap := int(first_box.get("gap_ms", ShiftRules.OUTBOUND_FIRST_JUNCTION_MS))
	_belt_state = {"clock_ms": _elapsed_ms, "remaining_ms": first_gap, "boost": false}
	_spawn_base_interval = float(ShiftRules.OUTBOUND_NORMAL_GAP_MS) / 1000.0
	_switch_left = str(first_box.get("route", "dock_01")) == "dock_01"


func _build_layout() -> void:
	var safe := safe_canvas()
	var top_y: float = (safe.position.y + 28.0) if _tall_phone else maxf(12.0, safe.position.y + 12.0)
	_belt_top_y = top_y + 154.0
	_truck_base_y = minf(safe.end.y - 438.0, 930.0) if _tall_phone else minf(safe.end.y - 428.0, 852.0)
	# Keep fork-to-truck gap fixed at 192px so curved rails connect cleanly to truck tops on all 3 resolutions
	_fork_y = _truck_base_y - 192.0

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
	caption(gcard, "Title", Rect2(8, 3, 204, 24), "출고 목표", 19 if _tall_phone else 18, Color("6e553e"))
	_goal_lbl = caption(gcard, "Goal", Rect2(8, 26, 204, 38), "0 / %d" % _target, 26 if _tall_phone else 24, INK)
	Style.display(_goal_lbl)

	# Timer card (560x176 -> 220x69)
	_timer_bg = TextureRect.new()
	_timer_bg.texture = catalog.texture("outbound.ui_hud_timer_card_normal") if catalog else null
	_timer_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_timer_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_timer_bg.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, _timer_bg, "TimerCard", Rect2(250, 14, 220, 69))
	caption(_timer_bg, "Title", Rect2(8, 3, 204, 24), "남은 시간", 19 if _tall_phone else 18, Color("6e553e"))
	_timer_lbl = caption(_timer_bg, "Timer", Rect2(8, 26, 204, 38), "00:30", 26 if _tall_phone else 24, Color("14535a"))
	Style.display(_timer_lbl)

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

	# HP bar with left '체력' label centered cleanly inside panel
	caption(_hud, "HpTitle", Rect2(20, 92, 54, 40), "체력", 22 if _tall_phone else 20, INK)
	var htrack := TextureRect.new()
	htrack.texture = catalog.texture("outbound.ui_ingame_hp_track") if catalog else null
	htrack.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	htrack.stretch_mode = TextureRect.STRETCH_SCALE
	htrack.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, htrack, "HpTrack", Rect2(78, 100, 468, 26))
	_hp_fill = TextureRect.new()
	_hp_fill.texture = catalog.texture("outbound.ui_ingame_hp_fill_normal") if catalog else null
	_hp_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hp_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_hp_fill.mouse_filter = MOUSE_FILTER_IGNORE
	put(_hud, _hp_fill, "HpFill", Rect2(80, 102, 464, 22))
	_hp_lbl = caption(_hud, "HpLbl", Rect2(552, 92, 114, 40), "75%", 25 if _tall_phone else 22, INK)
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
	entry_gate.z_index = 8
	put(self, entry_gate, "EntryGate", Rect2(230, _belt_top_y - 26.0, 260, 58))

	# --- Option 1 Curved Glowing Fork Rails (600x560 exact 1:1 ratio — never distorted) ---
	var rail_w := 296.0 if _wide_tablet else 264.0
	var rail_h := roundf(rail_w * 560.0 / 600.0)
	_rail_l = TextureRect.new()
	_rail_l.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rail_l.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rail_l.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _rail_l, "RailLeft", Rect2(378.0 - rail_w, _fork_y - 12.0, rail_w, rail_h))

	_rail_r = TextureRect.new()
	_rail_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rail_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rail_r.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _rail_r, "RailRight", Rect2(342.0, _fork_y - 12.0, rail_w, rail_h))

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

	# --- 2 Bottom Open Top-Down Trucks (480x760 -> 228x361, aligned to 22.6% / 77.4% parking bays) ---
	_truck_nodes.clear()
	_truck_beds.clear()
	_truck_fills.clear()
	_truck_lbls.clear()
	_truck_arrows.clear()
	_truck_checks.clear()
	var canvas_bays := stage_canvas()
	if _wide_tablet:
		# Keep trucks inside outer yellow bays while aligned directly under 1:1 curved fork rail exits
		_bay_xs = [136.0, 584.0]
	else:
		_bay_xs = [
			canvas_bays.position.x + canvas_bays.size.x * BAY_X_FRAC[0],
			canvas_bays.position.x + canvas_bays.size.x * BAY_X_FRAC[1],
		]
	$BgArt.queue_redraw()
	var specs := [
		{"key": "metro", "name": "1번 도크", "cx": _bay_xs[0], "shapes": [1, 2]},
		{"key": "other", "name": "2번 도크", "cx": _bay_xs[1], "shapes": [3, 4]},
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

		# v2.10 High-contrast paired dock shape badges on painted cab roof (larger on 630/960)
		var dsh_sz := 64.0 if _tall_phone else (58.0 if _wide_tablet else 52.0)
		for si: int in 2:
			var shape_num: int = sp.shapes[si]
			var sicon := TextureRect.new()
			sicon.texture = catalog.texture("outbound.icon_dock_shape_%02d" % shape_num) if catalog else null
			sicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sicon.mouse_filter = MOUSE_FILTER_IGNORE
			var bx := (tw * 0.5 - dsh_sz - 2.0) if si == 0 else (tw * 0.5 + 2.0)
			put(twrap, sicon, "DockShape%d" % si, Rect2(bx, th * 0.635 if _tall_phone else th * 0.648, dsh_sz, dsh_sz))

		# Compact Dock Pill (enlarged on 630 & 960 for readability) — clean count only ("7 / 10")
		var pill_w := 260.0 if _tall_phone else (268.0 if _wide_tablet else 220.0)
		var pill_h := roundf(pill_w * 136.0 / 460.0)
		var track_w := pill_w - 32.0
		_dock_fill_max_w = track_w - 4.0
		var pill := Panel.new()
		pill.mouse_filter = MOUSE_FILTER_IGNORE
		var ptex: Texture2D = catalog.texture("outbound.ui_outbound_dock_pill") if catalog else null
		if ptex:
			pill.add_theme_stylebox_override("panel", Style.surface(ptex))
		else:
			paint(pill, Color("1f3246"), 14)
		put(self, pill, "DockPill_" + sp.key, Rect2(float(sp.cx) - pill_w * 0.5, _truck_base_y + th + (16.0 if _tall_phone else -14.0), pill_w, pill_h))
		var lbl := caption(pill, "Label", Rect2(10, 4, pill_w - 20.0, pill_h * 0.55), "0 / 10", 28 if (_tall_phone or _wide_tablet) else 22, INK)
		_truck_lbls.append(lbl)

		var track_y := roundf(pill_h * 0.65)
		var track_h := roundf(pill_h * 0.22)
		var ltrack := TextureRect.new()
		ltrack.texture = catalog.texture("outbound.ui_truck_load_track") if catalog else null
		ltrack.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ltrack.stretch_mode = TextureRect.STRETCH_SCALE
		ltrack.mouse_filter = MOUSE_FILTER_IGNORE
		put(pill, ltrack, "Track", Rect2(16, track_y, track_w, track_h))
		var lfill := TextureRect.new()
		lfill.texture = catalog.texture("outbound.ui_truck_load_fill") if catalog else null
		lfill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lfill.stretch_mode = TextureRect.STRETCH_SCALE
		lfill.mouse_filter = MOUSE_FILTER_IGNORE
		put(pill, lfill, "Fill", Rect2(18, track_y + 2.0, 0, maxf(8.0, track_h - 4.0)))
		_truck_fills.append(lfill)

		var darrow := TextureRect.new()
		darrow.texture = catalog.texture("outbound.fx_drop_arrow_" + sp.key) if catalog else null
		darrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		darrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		darrow.mouse_filter = MOUSE_FILTER_IGNORE
		put(twrap, darrow, "DropArrow", Rect2(tw * 0.5 - 30.0, -8.0, 60, 68))
		_truck_arrows.append(darrow)
		var schk := TextureRect.new()
		schk.texture = catalog.texture("outbound.icon_truck_selected_check") if catalog else null
		schk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		schk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		schk.mouse_filter = MOUSE_FILTER_IGNORE
		var chk_sz := 44.0 if (_tall_phone or _wide_tablet) else 40.0
		put(pill, schk, "SelectedCheck", Rect2(pill_w - chk_sz * 0.65, -chk_sz * 0.35, chk_sz, chk_sz))
		schk.pivot_offset_ratio = Vector2(0.5, 0.5)
		_truck_checks.append(schk)
		_truck_nodes.append(twrap)

	# --- Boxes Layer ---
	_box_layer = Control.new()
	_box_layer.name = "Boxes"
	_box_layer.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _box_layer, "Boxes", Rect2(0, 0, 720, 1280))

	# --- Left Boss Card (김반장, always visible) & Right Starburst Feedback + Boost (x2) ---
	var boss_x := -72.0 if _wide_tablet else 18.0
	_coach_wrap = Control.new()
	_coach_wrap.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _coach_wrap, "BossCoach", Rect2(boss_x, _fork_y - 310.0, 200, 304))
	var cframe := TextureRect.new()
	cframe.texture = catalog.texture("outbound.ui_boss_coach_frame") if catalog else null
	cframe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cframe.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(_coach_wrap, cframe, "Frame", Rect2(0, 0, 176, 198))
	var cbust := TextureRect.new()
	cbust.texture = catalog.texture("brief.boss_lv1") if catalog else null
	cbust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cbust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(cframe, cbust, "Bust", Rect2(20, 14, 136, 130))
	caption(cframe, "Name", Rect2(18, 154, 140, 30), "김반장", 21, INK)
	_coach_bubble = Panel.new()
	_coach_bubble.visible = false
	var cbtex: Texture2D = catalog.texture("outbound.ui_boss_coach_bubble") if catalog else null
	if cbtex:
		_coach_bubble.add_theme_stylebox_override("panel", Style.surface(cbtex))
	put(_coach_wrap, _coach_bubble, "Bubble", Rect2(0, 202, 198, 96))
	_coach_lbl = caption(_coach_bubble, "Text", Rect2(12, 22, 174, 64), "물량 폭주!\n집중하십쇼!", 20, INK)

	var fb_x := 556.0 if _wide_tablet else 474.0
	_feedback_box = Panel.new()
	_feedback_box.visible = false
	_feedback_box.z_index = 12
	_feedback_box.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _feedback_box, "Feedback", Rect2(fb_x, _fork_y - 336.0, 234, 162))
	_feedback_box.pivot_offset = Vector2(117, 81)
	_feedback_lbl = caption(_feedback_box, "Text", Rect2(24, 24, 186, 114), "", 26 if _tall_phone else 24, INK)
	Style.display(_feedback_lbl)

	var boost_x := 604.0 if _wide_tablet else 522.0
	_boost_base_pos = Vector2(boost_x, _fork_y - 160.0)
	var boost_tex: Texture2D = catalog.texture("outbound.ui_boost_indicator_x2") if catalog else null
	_boost_badge = TextureRect.new()
	_boost_badge.name = "BoostIndicator"
	_boost_badge.texture = boost_tex
	_boost_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boost_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_boost_badge.mouse_filter = MOUSE_FILTER_PASS
	_boost_badge.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_boost_badge.modulate = Color.WHITE
	put(self, _boost_badge, "BoostIndicator", Rect2(_boost_base_pos, Vector2(144, 144)))
	_boost_badge.pivot_offset_ratio = Vector2(0.5, 0.5)
	# Silhouette-matched 3D arcade push-button drop shadow (collapses down when pressed)
	_boost_shadow = TextureRect.new()
	_boost_shadow.name = "Shadow"
	_boost_shadow.texture = boost_tex
	_boost_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boost_shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_boost_shadow.mouse_filter = MOUSE_FILTER_IGNORE
	_boost_shadow.show_behind_parent = true
	_boost_shadow.modulate = Color(0.08, 0.05, 0.03, 0.52)
	put(_boost_badge, _boost_shadow, "Shadow", Rect2(0, 8, 144, 144))
	# Alpha-masked glossy diagonal sheen + active electric overcharge shader (no mismatched wireframe rings)
	var bsh := Shader.new()
	bsh.code = "shader_type canvas_item;\nuniform float sheen_pos = -0.6;\nuniform float boost_on = 0.0;\nuniform float boost_t = 0.0;\nvoid fragment() {\n\tvec4 c = COLOR;\n\tif (c.a > 0.05) {\n\t\tfloat diag = UV.x * 0.72 + UV.y * 0.42;\n\t\tfloat band = smoothstep(0.15, 0.0, abs(diag - sheen_pos));\n\t\tc.rgb += vec3(0.42, 0.39, 0.28) * band * (1.0 - boost_on);\n\t\tfloat pulse = 0.5 + 0.5 * sin(boost_t * 14.0);\n\t\tc.rgb += vec3(0.20, 0.14, 0.02) * boost_on * (0.55 + 0.45 * pulse);\n\t}\n\tCOLOR = c;\n}\n"
	_boost_mat = ShaderMaterial.new()
	_boost_mat.shader = bsh
	_boost_badge.material = _boost_mat
	_play_boost_idle_anim()

	# --- Guide Tap Banner (1160x160 -> 580x80) ---
	_guide_banner = TextureRect.new()
	_guide_banner.texture = catalog.texture("outbound.ui_guide_tap_banner") if catalog else null
	_guide_banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_guide_banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_guide_banner.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _guide_banner, "GuideTap", Rect2(70, _fork_y + 114.0, 580, 80))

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
	_event_banner.z_index = 15
	_event_banner.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _event_banner, "EventBanner", Rect2(90, _belt_top_y + 8.0, 540, 100))
	_event_bg = TextureRect.new()
	_event_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_event_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(_event_banner, _event_bg, "Bg", Rect2(0, 0, 540, 100))
	_event_lbl = caption(_event_banner, "Text", Rect2(56, 8, 428, 72), "", 30, INK)
	_event_lbl.add_theme_color_override("font_outline_color", Color("fff7d6"))
	_event_lbl.add_theme_constant_override("outline_size", 4)
	Style.display(_event_lbl)

	# --- FX Layer + Start Countdown ---
	_fx_layer = Control.new()
	_fx_layer.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, _fx_layer, "FxLayer", Rect2(0, 0, 720, 1280))

	_cd_wrap = Control.new()
	_cd_wrap.size = Vector2(180, 180)
	_cd_wrap.position = Vector2(270, _fork_y - 220)
	_cd_wrap.pivot_offset_ratio = Vector2(0.5, 0.5)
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
	_pause_overlay.shutter_opening.connect(func(): AppState.play_sfx("S14"))
	_pause_overlay.resumed.connect(_on_pause_resumed)
	_pause_overlay.gave_up.connect(_on_pause_gave_up)


func _run_start_countdown() -> void:
	_starting_cd = true
	_cd_wrap.show()
	for num: int in [3, 2, 1]:
		_cd_badge.texture = catalog.texture("brief.cd%d" % num) if catalog else null
		_cd_wrap.scale = Vector2(0.7, 0.7)
		if _cd_tween and _cd_tween.is_valid():
			_cd_tween.kill()
		_cd_tween = _cd_wrap.create_tween()
		_cd_tween.tween_property(_cd_wrap, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		AppState.play_sfx("S13")
		await get_tree().create_timer(0.75).timeout
		if not is_inside_tree():
			return
	_cd_wrap.hide()
	_starting_cd = false
	_spawn_elapsed = 0.0
	_spawn_base_interval = 1.05
	_schedule_guide_fade()
	AppState.start_loop_sfx("S15", 1.0)


func _schedule_guide_fade() -> void:
	if _guide_banner == null or not _guide_banner.visible:
		return
	if _guide_tween and _guide_tween.is_valid():
		_guide_tween.kill()
	_guide_tween = _guide_banner.create_tween()
	_guide_tween.tween_interval(2.0)
	_guide_tween.tween_property(_guide_banner, "modulate:a", 0.0, 0.4)
	_guide_tween.tween_callback(func(): _guide_banner.hide())


func _boost_hit_rect() -> Rect2:
	if _boost_badge == null:
		return Rect2()
	return Rect2(_boost_badge.position - Vector2(26.0, 26.0), _boost_badge.size + Vector2(52.0, 52.0))


func _handle_pointer(pointer_id: int, pressed: bool, pos: Vector2) -> void:
	if pressed:
		# v2.11 #4: Exclude top HUD, right boost button, and bottom trucks/docks from direction switch
		if Rect2(_hud.position, _hud.size).has_point(pos):
			return
		if _boost_hit_rect().has_point(pos):
			_boost_pointer_id = pointer_id
			_set_boost(true)
			return
		if pos.y >= _truck_base_y:
			return
		# Immediate 0ms direction switch on press-down (works even while another finger holds x2 boost)
		_flush_due_plan_boxes(_elapsed_ms)
		if _finished:
			return
		_switch_left = not _switch_left
		var ev_ms := clampi(maxi(_elapsed_ms, _last_event_ms), 0, maxi(0, _total_time_ms - 1))
		_record_event({"elapsed_ms": ev_ms, "type": "switch_toggle"})
		AppState.play_sfx("S17")
		AppState.vibrate(12)
		_sync_switch_visuals(false)
	else:
		if pointer_id == _boost_pointer_id:
			_boost_pointer_id = -99
			_set_boost(false)


func _input(event: InputEvent) -> void:
	if _paused or _finished or _starting_cd or not visible:
		return
	if event is InputEventScreenTouch:
		var local_pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		_handle_pointer(event.index, event.pressed, local_pos)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Avoid double-triggering from mobile touch->mouse emulation
		if event.device == -1:
			return
		_handle_pointer(-2, event.pressed, get_local_mouse_position())


func _play_boost_idle_anim() -> void:
	if _boost_badge == null or not is_inside_tree():
		return
	if _boost_tween and _boost_tween.is_valid():
		_boost_tween.kill()
	if _boost_sheen_tween and _boost_sheen_tween.is_valid():
		_boost_sheen_tween.kill()
	if _boost_mat:
		_boost_mat.set_shader_parameter("boost_on", 0.0)
	_boost_badge.position = _boost_base_pos
	_boost_badge.scale = Vector2.ONE
	if _boost_shadow:
		_boost_shadow.position = Vector2(0.0, 8.0)
	# godot-animation: single-owner looping float bob + planted shadow + periodic glossy sheen sweep
	_boost_tween = _boost_badge.create_tween().set_loops()
	_boost_tween.set_parallel(true)
	_boost_tween.tween_property(_boost_badge, "position:y", _boost_base_pos.y - 4.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_boost_tween.tween_property(_boost_badge, "scale", Vector2(1.035, 1.035), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _boost_shadow:
		_boost_tween.tween_property(_boost_shadow, "position:y", 12.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_boost_tween.chain().tween_property(_boost_badge, "position:y", _boost_base_pos.y, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_boost_tween.tween_property(_boost_badge, "scale", Vector2.ONE, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _boost_shadow:
		_boost_tween.tween_property(_boost_shadow, "position:y", 8.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _boost_mat:
		_boost_sheen_tween = _boost_badge.create_tween().set_loops()
		_boost_sheen_tween.tween_method(func(v: float): _boost_mat.set_shader_parameter("sheen_pos", v), -0.45, 1.45, 0.58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		_boost_sheen_tween.tween_interval(1.65)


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
			"phase": "outbound", "health_u": _health_u, "delivered": _delivered, "misses": _wrong_count,
		})


func _set_boost(active: bool, record_event := true, flush_first := true, exact_ms := -1) -> void:
	if _boost_active == active:
		return
	if flush_first and record_event and not _starting_cd and not _finished:
		_flush_due_plan_boxes(_elapsed_ms)
		if _finished:
			return
	_boost_active = active
	_boost_pulse = 0.0
	AppState.set_loop_sfx_pitch(1.35 if active else 1.0)
	if not _starting_cd and not _finished:
		var ev_ms := exact_ms if exact_ms >= 0 else clampi(maxi(_elapsed_ms, _last_event_ms), 0, maxi(0, _total_time_ms - 1))
		var cur_gap := int(_get_plan_box(_plan_judge_idx).get("gap_ms", ShiftRules.OUTBOUND_NORMAL_GAP_MS))
		_belt_state = ShiftRules.belt_apply_boost(_belt_state, cur_gap, ev_ms, active, _min_gap_ms)
		if record_event:
			_record_event({"elapsed_ms": ev_ms, "type": "boost_start" if active else "boost_end"})
	if _boost_badge == null:
		return
	if _boost_tween and _boost_tween.is_valid():
		_boost_tween.kill()
	if _boost_sheen_tween and _boost_sheen_tween.is_valid():
		_boost_sheen_tween.kill()
	if active:
		if _boost_mat:
			_boost_mat.set_shader_parameter("boost_on", 1.0)
			_boost_mat.set_shader_parameter("sheen_pos", -0.6)
		# Crisp arcade push-down into shadow -> energetic electric throb
		_boost_tween = _boost_badge.create_tween()
		_boost_tween.set_parallel(true)
		_boost_tween.tween_property(_boost_badge, "position:y", _boost_base_pos.y + 6.0, 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_boost_tween.tween_property(_boost_badge, "scale", Vector2(0.92, 0.92), 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if _boost_shadow:
			_boost_tween.tween_property(_boost_shadow, "position:y", 2.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_boost_tween.set_parallel(false)
		_boost_tween.tween_callback(func():
			if not _boost_active or not is_instance_valid(_boost_badge):
				return
			_boost_tween = _boost_badge.create_tween().set_loops()
			_boost_tween.tween_property(_boost_badge, "scale", Vector2(1.03, 1.03), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_boost_tween.tween_property(_boost_badge, "scale", Vector2(0.96, 0.96), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))
	else:
		if _boost_mat:
			_boost_mat.set_shader_parameter("boost_on", 0.0)
		# Spring rebound back to elevated idle button
		_boost_tween = _boost_badge.create_tween()
		_boost_tween.set_parallel(true)
		_boost_tween.tween_property(_boost_badge, "position:y", _boost_base_pos.y, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_boost_tween.tween_property(_boost_badge, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if _boost_shadow:
			_boost_tween.tween_property(_boost_shadow, "position:y", 8.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_boost_tween.set_parallel(false)
		_boost_tween.tween_callback(func():
			if not _boost_active and is_instance_valid(_boost_badge):
				_play_boost_idle_anim())


func _sync_switch_visuals(instant: bool) -> void:
	_rail_l.texture = catalog.texture("outbound.belt_fork_rail_left_active" if _switch_left else "outbound.belt_fork_rail_left_inactive") if catalog else null
	_rail_r.texture = catalog.texture("outbound.belt_fork_rail_right_inactive" if _switch_left else "outbound.belt_fork_rail_right_active") if catalog else null
	if _truck_arrows.size() >= 2:
		_truck_arrows[0].visible = _switch_left
		_truck_arrows[1].visible = not _switch_left
	if _truck_checks.size() >= 2:
		for ci: int in 2:
			var chk: TextureRect = _truck_checks[ci]
			var show_chk := (ci == 0 and _switch_left) or (ci == 1 and not _switch_left)
			chk.visible = show_chk
			if show_chk and not instant:
				chk.scale = Vector2(0.55, 0.55)
				var ctw := chk.create_tween()
				ctw.tween_property(chk, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Design/README: default arrow points right -> 145 deg left, 35 deg right
	var target_deg := 145.0 if _switch_left else 35.0
	if _switch_tween and _switch_tween.is_valid():
		_switch_tween.kill()
	if instant:
		_switch_arrow.rotation_degrees = target_deg
	else:
		_switch_tween = create_tween()
		_switch_tween.tween_property(_switch_arrow, "rotation_degrees", target_deg, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _paused or _finished:
		return
	var speed_mult := 2.0 if _boost_active else 1.0
	# Scroll roller tile & pulse drop arrow even during handoff reveal / countdown so conveyor is alive from frame 0
	var bh := _roller_clip.size.y
	if bh > 1.0:
		var travel_px := maxf(120.0, (_fork_y - 2.0) - (_belt_top_y - 42.0))
		var roller_px_s := (travel_px / (BELT_TRAVEL_MS / 1000.0)) * speed_mult
		_roller_offset = fmod(_roller_offset + roller_px_s * delta, bh)
		_roller_a.position.y = _roller_offset
		_roller_b.position.y = _roller_offset - bh
	_drop_arrow_pulse += delta * 5.0
	for a_idx: int in _truck_arrows.size():
		var arr_n: Control = _truck_arrows[a_idx]
		if arr_n.visible:
			arr_n.position.y = -8.0 + 4.0 * sin(_drop_arrow_pulse)
	if _starting_cd:
		return

	_elapsed += delta
	_elapsed_ms = mini(_total_time_ms, int(round(_elapsed * 1000.0)))
	_time_left = maxf(0.0, float(_total_time_ms - _elapsed_ms) / 1000.0)
	_refresh_timer_only()

	if _boost_active and _boost_mat:
		_boost_pulse += delta
		_boost_mat.set_shader_parameter("boost_t", _boost_pulse)

	# Rush vignette pulse
	if _rush_active:
		_rush_pulse += delta * 6.0
		_rush_vignette.modulate.a = 0.45 + 0.35 * sin(_rush_pulse)

	# Judge boxes strictly on server belt_due_ms clock so server replay matches 100%
	_flush_due_plan_boxes(_elapsed_ms)
	if _finished:
		return

	if _unflushed_events > 0 and (Time.get_ticks_msec() - _last_flush_ticks >= 10000 or _unflushed_events >= 20):
		_flush_checkpoints()

	if _elapsed_ms >= _total_time_ms:
		_finish_shift("time_up", false)
		return

	# Sync belt parcels 1:1 with server belt_state so no parcel ever stalls mid-belt or misses fork judgement
	_sync_belt_boxes()

	# Advance parcels in chute (and any manual QA belt box with plan_idx < 0)
	for i: int in range(_boxes.size() - 1, -1, -1):
		var b: Dictionary = _boxes[i]
		var node: Control = b.node
		if b.state == "belt":
			if int(b.get("plan_idx", -1)) < 0:
				b.y = minf(_fork_y - 2.0, float(b.y) + _belt_speed * speed_mult * delta)
				node.position.y = float(b.y) - BOX_HALF
		elif b.state == "chute":
			b.t = float(b.t) + delta * 3.1 * speed_mult
			var u := clampf(float(b.t), 0.0, 1.0)
			var dest_x := float(_bay_xs[0]) if bool(b.routed_left) else float(_bay_xs[1])
			var p0 := Vector2(360.0, _fork_y + 12.0)
			var p1 := Vector2(dest_x, _fork_y + 38.0)
			var p2 := Vector2(dest_x, _truck_base_y + 36.0)
			var pt := p0.lerp(p1, u).lerp(p1.lerp(p2, u), u)
			node.pivot_offset_ratio = Vector2(0.5, 0.5)
			if bool(b.ok):
				node.position = pt - Vector2(BOX_HALF, BOX_HALF)
				var dir_sign := -1.0 if bool(b.routed_left) else 1.0
				node.rotation_degrees = dir_sign * 10.0 * sin(u * PI)
				var sc := lerpf(1.0, 0.72, u * u)
				node.scale = Vector2(sc, sc)
			else:
				var miss_dir := -1.0 if bool(b.routed_left) else 1.0
				node.position = pt + Vector2(miss_dir * 46.0 * u * u, -24.0 * sin(u * PI)) - Vector2(BOX_HALF, BOX_HALF)
				node.rotation_degrees = miss_dir * 34.0 * u
				node.modulate.a = clampf(1.0 - maxf(0.0, (u - 0.45) / 0.55), 0.0, 1.0)
			if u >= 1.0:
				_box_arrived_at_truck(b)
				node.queue_free()
				_boxes.remove_at(i)


func _get_plan_box(idx: int) -> Dictionary:
	while _outbound_plan.size() <= idx:
		_outbound_plan.append(ShiftRules.outbound_plan_box(_plan_seed, _outbound_plan.size(), _plan_mode, _belt_cfg))
	return _outbound_plan[idx]


func _current_remaining_virtual_ms(gap_ms: int) -> float:
	var now_ms := minf(float(_total_time_ms), _elapsed * 1000.0)
	var spent_ms := maxf(0.0, now_ms - float(int(_belt_state.get("clock_ms", 0))))
	var eff_gap := float(ShiftRules.boosted_gap_ms(gap_ms, _min_gap_ms)) if _boost_active else float(gap_ms)
	var consumed := (spent_ms * float(gap_ms) / maxf(1.0, eff_gap)) if _boost_active else spent_ms
	return maxf(0.0, float(_belt_state.get("remaining_ms", gap_ms)) - consumed)


func _clear_belt_boxes() -> void:
	for i: int in range(_boxes.size() - 1, -1, -1):
		var b: Dictionary = _boxes[i]
		if b.state == "belt":
			if is_instance_valid(b.node):
				b.node.queue_free()
			_boxes.remove_at(i)


func _ensure_belt_box(plan_idx: int, pbox: Dictionary, target_y: float) -> void:
	var box_id := str(pbox.get("id", "b%d" % plan_idx))
	var clamped_y := minf(_fork_y - 2.0, target_y)
	for b: Dictionary in _boxes:
		if b.state == "belt" and (int(b.get("plan_idx", -1)) == plan_idx or str(b.get("id", "")) == box_id):
			b.plan_idx = plan_idx
			b.y = clamped_y
			b.node.position.y = clamped_y - BOX_HALF
			return
	var route := str(pbox.get("route", "dock_01"))
	var is_dock1 := (route == "dock_01")
	var is_gold := bool(pbox.get("golden", false))
	var shape_id := (1 + ((plan_idx + 1) % 2)) if is_dock1 else (3 + ((plan_idx + 1) % 2))
	_spawn_box(route, is_dock1, is_gold, clamped_y, box_id, shape_id, plan_idx)
	_plan_spawn_idx = maxi(_plan_spawn_idx, plan_idx + 1)


func _sync_belt_boxes() -> void:
	# Purge any stale plan box already passed by _plan_judge_idx so no ghost box can ever stall on belt
	for i: int in range(_boxes.size() - 1, -1, -1):
		var b: Dictionary = _boxes[i]
		var pidx := int(b.get("plan_idx", -1))
		if b.state == "belt" and pidx >= 0 and pidx < _plan_judge_idx:
			if is_instance_valid(b.node):
				b.node.queue_free()
			_boxes.remove_at(i)
	var p0 := _get_plan_box(_plan_judge_idx)
	var gap0 := int(p0.get("gap_ms", ShiftRules.OUTBOUND_NORMAL_GAP_MS))
	var is_rush := bool(p0.get("rush", false))
	if is_rush and not _rush_active:
		_start_rush()
	elif not is_rush and _rush_active:
		_end_rush()
	var spawn_y := _belt_top_y - 42.0
	var fork_edge := _fork_y - 2.0
	var travel_px := maxf(120.0, fork_edge - spawn_y)
	var v_virtual := travel_px / BELT_TRAVEL_MS
	var cur_rem := _current_remaining_virtual_ms(gap0)
	var y0 := fork_edge - cur_rem * v_virtual
	if y0 >= spawn_y - 24.0:
		_ensure_belt_box(_plan_judge_idx, p0, y0)
	var cum_gap_ms := 0.0
	for ahead: int in range(1, 5):
		var pk := _get_plan_box(_plan_judge_idx + ahead)
		cum_gap_ms += float(int(pk.get("gap_ms", ShiftRules.OUTBOUND_NORMAL_GAP_MS)))
		var yk := y0 - cum_gap_ms * v_virtual
		if yk < spawn_y - 24.0:
			break
		_ensure_belt_box(_plan_judge_idx + ahead, pk, yk)


func _spawn_next_box(start_y := -9999.0) -> void:
	var sy := (_belt_top_y - 42.0) if start_y < -5000.0 else start_y
	_plan_spawn_idx = maxi(_plan_spawn_idx, _plan_judge_idx)
	var pbox := _get_plan_box(_plan_spawn_idx)
	var pidx := _plan_spawn_idx
	_plan_spawn_idx += 1
	var route := str(pbox.get("route", "dock_01"))
	var is_dock1 := (route == "dock_01")
	var is_gold := bool(pbox.get("golden", false))
	var is_rush := bool(pbox.get("rush", false))
	var box_id := str(pbox.get("id", "b%d" % pidx))
	if is_rush and not _rush_active:
		_start_rush()
	elif not is_rush and _rush_active:
		_end_rush()
	var shape_id := (1 + ((pidx + 1) % 2)) if is_dock1 else (3 + ((pidx + 1) % 2))
	_spawn_box(route, is_dock1, is_gold, sy, box_id, shape_id, pidx)


func _shape_for_address(addr: String, is_metro: bool) -> int:
	if is_metro:
		var idx := ShiftRules.METRO_ADDRESSES.find(addr)
		return 1 + posmod(maxi(0, idx), 2)
	var idx2 := ShiftRules.OTHER_ADDRESSES.find(addr)
	return 3 + posmod(maxi(0, idx2), 2)


func _spawn_box(addr: String, is_metro: bool, is_gold: bool, start_y: float, box_id := "", shape_override := 0, plan_idx := -1) -> void:
	# Option 2-B box with huge pure shape centered inside expanded white waybill (no region text)
	var bsz := BOX_SZ
	var shape_id := shape_override if shape_override > 0 else _shape_for_address(addr, is_metro)
	var wrap := Control.new()
	wrap.mouse_filter = MOUSE_FILTER_IGNORE
	put(_box_layer, wrap, "Box%d" % Time.get_ticks_msec(), Rect2(360.0 - BOX_HALF, start_y - BOX_HALF, bsz, bsz))
	var tex_id := "outbound.box_parcel_gold" if is_gold else "outbound.box_parcel_default"
	var img := TextureRect.new()
	img.texture = catalog.texture(tex_id) if catalog else null
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = MOUSE_FILTER_IGNORE
	put(wrap, img, "Img", Rect2(0, 0, bsz, bsz))
	var shape := TextureRect.new()
	shape.texture = catalog.texture("outbound.icon_box_shape_%02d" % shape_id) if catalog else null
	shape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shape.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shape.mouse_filter = MOUSE_FILTER_IGNORE
	put(wrap, shape, "Shape", Rect2(BOX_HALF - 31.0, bsz * 0.635 - 31.0, 62, 62))
	_boxes.append({
		"id": box_id if not box_id.is_empty() else ("b%d" % _boxes.size()),
		"plan_idx": plan_idx,
		"node": wrap, "addr": addr, "is_metro": is_metro, "gold": is_gold,
		"shape_id": shape_id, "y": start_y, "state": "belt", "routed_left": true, "ok": false, "t": 0.0,
	})


func _flush_due_plan_boxes(up_to_ms: int) -> void:
	while not _finished:
		var pbox := _get_plan_box(_plan_judge_idx)
		var gap_ms := int(pbox.get("gap_ms", ShiftRules.OUTBOUND_NORMAL_GAP_MS))
		var due_ms := ShiftRules.belt_due_ms(_belt_state, gap_ms, _min_gap_ms)
		if due_ms >= _total_time_ms or due_ms > up_to_ms:
			break
		var judged_idx := _plan_judge_idx
		var box_id := str(pbox.get("id", "b%d" % judged_idx))
		_plan_judge_idx += 1
		_plan_spawn_idx = maxi(_plan_spawn_idx, _plan_judge_idx)
		var next_gap := int(_get_plan_box(_plan_judge_idx).get("gap_ms", ShiftRules.OUTBOUND_NORMAL_GAP_MS))
		_belt_state = {"clock_ms": due_ms, "remaining_ms": next_gap, "boost": _boost_active}
		# Match existing visual box on belt or spawn one right at fork
		var matched: Dictionary = {}
		for b: Dictionary in _boxes:
			if b.state == "belt" and (int(b.get("plan_idx", -1)) == judged_idx or str(b.get("id", "")) == box_id):
				matched = b
				break
		if matched.is_empty():
			var route := str(pbox.get("route", "dock_01"))
			var is_dock1 := (route == "dock_01")
			var shape_id := (1 + ((judged_idx + 1) % 2)) if is_dock1 else (3 + ((judged_idx + 1) % 2))
			_spawn_box(route, is_dock1, bool(pbox.get("golden", false)), _fork_y, box_id, shape_id, judged_idx)
			matched = _boxes.back()
		_resolve_box_at_fork(matched, due_ms)


func _resolve_box_at_fork(b: Dictionary, exact_ms := -1) -> void:
	b.state = "chute"
	b.routed_left = _switch_left
	var ok: bool = (_switch_left == bool(b.is_metro))
	b.ok = ok
	var ev_ms := exact_ms if exact_ms >= 0 else clampi(maxi(_elapsed_ms, _last_event_ms), 0, maxi(0, _total_time_ms - 1))
	_record_event({
		"elapsed_ms": ev_ms,
		"type": "outbound_judgement",
		"box_id": str(b.get("id", "")),
		"switch_route": "dock_01" if _switch_left else "dock_02",
	})
	# Stamp check/wrong badge at top-right corner of parcel box
	var bdg := TextureRect.new()
	bdg.texture = catalog.texture("outbound.badge_box_check" if ok else "outbound.badge_box_wrong") if catalog else null
	bdg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bdg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(b.node, bdg, "ResultBadge", Rect2(BOX_SZ - 52.0, -4.0, 54, 54))
	bdg.pivot_offset_ratio = Vector2(0.5, 0.5)
	bdg.scale = Vector2(0.4, 0.4)
	var bdg_tw := bdg.create_tween()
	bdg_tw.tween_property(bdg, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if ok:
		var prev_delivered := _delivered
		_delivered += 1
		_outbound_done += 1
		_combo += 1
		_max_combo = maxi(_max_combo, _combo)
		if bool(b.gold):
			_gold_count += 1
		var hit_combo5 := (_combo > 0 and _combo % 5 == 0)
		if hit_combo5:
			_combo5_count += 1
		var cost_u := ShiftRules.outbound_stamina_cost_u(_stamina_reduction, _stamina_outbound_u)
		var next_hp_u := ShiftRules.apply_stamina_delta_u(_health_u, cost_u)
		_used_health_u += (_health_u - next_hp_u)
		_health_u = next_hp_u
		_health_pct = float(_health_u) / 10000.0
		_used_health = float(_used_health_u) / 10000.0
		if _first40_ms == 0 and prev_delivered < 40 and _delivered >= 40:
			_first40_ms = _last_event_ms
			_first40_hp_u = _used_health_u
			_first40_hp = _used_health
		AppState.play_sfx("S20")
		if hit_combo5 or bool(b.gold):
			AppState.play_sfx("S24")
		var ok_msg := ("+1개 · %d연속!\n+₩1,000" % _combo) if hit_combo5 else ("+1개\n%d연속" % _combo)
		_show_feedback(true, ok_msg, hit_combo5)
		if not _overtime and _delivered >= _target:
			_overtime = true
			AppState.play_sfx("S24")
			_show_event_banner("outbound.ui_event_banner_outbound_overtime", "출고 잔업! (+₩1,500/개)")
	else:
		_wrong_count += 1
		_combo = 0
		var cost_u := ShiftRules.mistake_stamina_cost_u(_stamina_reduction, _stamina_mistake_u)
		var next_hp_u := ShiftRules.apply_stamina_delta_u(_health_u, cost_u)
		_used_health_u += (_health_u - next_hp_u)
		_health_u = next_hp_u
		_health_pct = float(_health_u) / 10000.0
		_used_health = float(_used_health_u) / 10000.0
		# Release x2 boost on misroute so speed drops back to normal (and record boost_end for exact server replay)
		var boost_released := false
		if _boost_active and not _alcohol_risk and _health_u > 0 and ev_ms < _total_time_ms:
			_boost_pointer_id = -99
			_set_boost(false, true, false, ev_ms)
			boost_released = true
		AppState.play_sfx("S18")
		AppState.vibrate(65)
		_show_feedback(false, "오분류!\n가속 해제!" if boost_released else "오분류!\n연속 종료")
		if not _first_wrong_coached and not _rush_active:
			_first_wrong_coached = true
			var sid := int(b.get("shape_id", 1 if bool(b.is_metro) else 3))
			var shape_name: String = SHAPE_COACH.get(sid, "이 도형")
			var dock_side := "1번 도크!" if bool(b.is_metro) else "2번 도크!"
			_show_mistake_coach("%s →\n%s" % [shape_name, dock_side])

	_refresh_hud()
	if not ok and _alcohol_risk:
		_finish_shift("alcohol_gameover", false)
		return
	if _health_u <= 0:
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


func _box_arrived_at_truck(b: Dictionary) -> void:
	if not bool(b.ok):
		return
	var tidx := 0 if bool(b.routed_left) else 1
	_truck_counts[tidx] += 1
	var bed: Control = _truck_beds[tidx]
	# Sequential bottom-up (inner cab wall -> tailgate) neatly packed 2-column rows on both 1st and 2nd tiers
	var slots := [
		Vector3(0.28, 0.83, 0.72), Vector3(0.72, 0.83, 0.72),
		Vector3(0.28, 0.56, 0.72), Vector3(0.72, 0.56, 0.72),
		Vector3(0.28, 0.29, 0.72), Vector3(0.72, 0.29, 0.72),
		Vector3(0.28, 0.77, 0.70), Vector3(0.72, 0.77, 0.70),
		Vector3(0.28, 0.50, 0.70), Vector3(0.72, 0.50, 0.70),
	]
	var rots := [-1.0, 1.0, -1.0, 1.0, -1.0, 1.0, -1.5, 1.5, -1.5, 1.5]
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
	var sid := int(b.get("shape_id", 1 if tidx == 0 else 3))
	var bshape := TextureRect.new()
	bshape.texture = catalog.texture("outbound.icon_box_shape_%02d" % sid) if catalog else null
	bshape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bshape.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bshape.mouse_filter = MOUSE_FILTER_IGNORE
	put(bx, bshape, "Shape", Rect2(sz * 0.30, sz * 0.44, sz * 0.40, sz * 0.40))
	bx.pivot_offset_ratio = Vector2(0.5, 0.5)
	bx.rotation_degrees = rots[slot_no % rots.size()]
	bx.scale = Vector2(0.45, 0.45)
	var tw := bx.create_tween()
	tw.tween_property(bx, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _truck_counts[tidx] >= 10:
		_depart_truck(tidx)
	_refresh_hud()


func _depart_truck(tidx: int) -> void:
	_truck_counts[tidx] = 0
	_truck_departing[tidx] = true
	AppState.play_sfx("S22")
	AppState.vibrate(45)
	var tnode: Control = _truck_nodes[tidx]
	var bed: Control = _truck_beds[tidx]
	# Snapshot only already-loaded boxes so boxes arriving during departure stay on the next truck (Plan #4-3)
	var departing_items: Array = bed.get_children().duplicate()
	var cx := float(_bay_xs[tidx])

	var spark := TextureRect.new()
	spark.texture = catalog.texture("outbound.fx_truck_full_spark") if catalog else null
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(_fx_layer, spark, "Spark%d" % Time.get_ticks_msec(), Rect2(cx - 96, _truck_base_y - 20, 192, 128))
	spark.pivot_offset_ratio = Vector2(0.5, 0.5)
	spark.scale = Vector2(0.5, 0.5)

	var bub := TextureRect.new()
	bub.texture = catalog.texture("outbound.ui_truck_depart_bubble") if catalog else null
	bub.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bub.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(_fx_layer, bub, "Bub%d" % Time.get_ticks_msec(), Rect2(cx - 80, _truck_base_y - 68, 160, 80))
	bub.pivot_offset_ratio = Vector2(0.5, 0.8)
	bub.scale = Vector2(0.6, 0.6)

	var puff := TextureRect.new()
	puff.texture = catalog.texture("outbound.fx_truck_exhaust_puff") if catalog else null
	puff.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	puff.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	put(_fx_layer, puff, "Puff%d" % Time.get_ticks_msec(), Rect2(cx - 48, _truck_base_y + 240, 96, 96))
	puff.pivot_offset_ratio = Vector2(0.5, 0.5)
	puff.scale = Vector2(0.6, 0.6)

	var sl_tex: Texture2D = catalog.texture("outbound.fx_truck_depart_speedlines") if catalog else null
	var dsl: TextureRect = null
	if sl_tex:
		dsl = TextureRect.new()
		dsl.texture = sl_tex
		dsl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dsl.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dsl.mouse_filter = MOUSE_FILTER_IGNORE
		put(_fx_layer, dsl, "DepartSL%d" % Time.get_ticks_msec(), Rect2(cx - 110, _truck_base_y - 36, 220, 180))

	if _truck_tweens[tidx] and _truck_tweens[tidx].is_valid():
		_truck_tweens[tidx].kill()
	var tw := tnode.create_tween()
	_truck_tweens[tidx] = tw
	tw.tween_property(tnode, "position:y", _truck_base_y + 320.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		for old_item in departing_items:
			if is_instance_valid(old_item):
				old_item.queue_free())
	tw.tween_interval(0.06)
	tw.tween_property(tnode, "position:y", _truck_base_y, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _truck_departing[tidx] = false)

	var tw_spark := spark.create_tween()
	tw_spark.set_parallel(true)
	tw_spark.tween_property(spark, "scale", Vector2(1.25, 1.25), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_spark.tween_property(spark, "modulate:a", 0.0, 0.40).set_delay(0.20)
	tw_spark.set_parallel(false)
	tw_spark.tween_callback(spark.queue_free)

	var tw_bub := bub.create_tween()
	tw_bub.set_parallel(true)
	tw_bub.tween_property(bub, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_bub.tween_property(bub, "position:y", bub.position.y - 24.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_bub.tween_property(bub, "modulate:a", 0.0, 0.35).set_delay(0.50)
	tw_bub.set_parallel(false)
	tw_bub.tween_callback(bub.queue_free)

	var tw_puff := puff.create_tween()
	tw_puff.set_parallel(true)
	tw_puff.tween_property(puff, "scale", Vector2(1.35, 1.35), 0.50).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_puff.tween_property(puff, "position:y", puff.position.y - 28.0, 0.55)
	tw_puff.tween_property(puff, "modulate:a", 0.0, 0.45).set_delay(0.18)
	tw_puff.set_parallel(false)
	tw_puff.tween_callback(puff.queue_free)

	if dsl:
		var tw_dsl := dsl.create_tween()
		tw_dsl.set_parallel(true)
		tw_dsl.tween_property(dsl, "position:y", dsl.position.y + 80.0, 0.35)
		tw_dsl.tween_property(dsl, "modulate:a", 0.0, 0.35)
		tw_dsl.set_parallel(false)
		tw_dsl.tween_callback(dsl.queue_free)


func _start_rush() -> void:
	_rush_active = true
	_rush_queue = 3
	_rush_pulse = 0.0
	_rush_vignette.modulate.a = 0.0
	_rush_vignette.show()
	_coach_lbl.text = "물량 폭주!\n집중하십쇼!"
	_coach_bubble.modulate.a = 1.0
	_coach_bubble.show()
	_show_event_banner("outbound.ui_event_banner_rush", "물량 폭주! 3연속 집중!")


func _end_rush() -> void:
	_rush_active = false
	_rush_vignette.modulate.a = 1.0
	_rush_vignette.hide()
	_coach_bubble.hide()


func _show_mistake_coach(msg: String) -> void:
	_coach_lbl.text = msg
	_coach_bubble.modulate.a = 1.0
	_coach_bubble.show()
	if _coach_tween and _coach_tween.is_valid():
		_coach_tween.kill()
	_coach_tween = _coach_bubble.create_tween()
	_coach_tween.tween_interval(1.6)
	_coach_tween.tween_property(_coach_bubble, "modulate:a", 0.0, 0.20)
	_coach_tween.tween_callback(func():
		if not _rush_active and is_instance_valid(_coach_bubble):
			_coach_bubble.hide()
			_coach_bubble.modulate.a = 1.0)


func _show_feedback(ok: bool, msg: String, emphasize := false) -> void:
	var tex: Texture2D = catalog.texture("outbound.ui_feedback_ok_panel" if ok else "outbound.ui_feedback_wrong_panel") if catalog else null
	if tex:
		_feedback_box.add_theme_stylebox_override("panel", Style.surface(tex))
	_feedback_lbl.add_theme_color_override("font_color", INK if ok else Color("b51a14"))
	_feedback_lbl.text = msg
	_feedback_box.pivot_offset_ratio = Vector2(0.5, 0.5)
	_feedback_box.modulate.a = 1.0
	_feedback_box.scale = Vector2(0.72, 0.72)
	_feedback_box.show()
	if _feedback_tween and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_tween = _feedback_box.create_tween()
	var peak := Vector2(1.12, 1.12) if emphasize else Vector2.ONE
	_feedback_tween.tween_property(_feedback_box, "scale", peak, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if emphasize:
		_feedback_tween.tween_property(_feedback_box, "scale", Vector2.ONE, 0.10)
	_feedback_tween.tween_interval(1.05)
	_feedback_tween.tween_property(_feedback_box, "modulate:a", 0.0, 0.25)
	_feedback_tween.tween_callback(func(): _feedback_box.hide())


func _show_event_banner(tex_id: String, msg: String) -> void:
	_event_bg.texture = catalog.texture(tex_id) if catalog else null
	var is_overtime := tex_id.ends_with("overtime")
	_event_lbl.add_theme_color_override("font_color", INK if is_overtime else Color("fff8e3"))
	_event_lbl.add_theme_color_override("font_outline_color", Color("fff7d6") if is_overtime else Color("3a120d"))
	_event_lbl.add_theme_constant_override("outline_size", 4 if is_overtime else 6)
	_event_lbl.text = msg
	_event_banner.modulate.a = 1.0
	_event_banner.show()
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = _event_banner.create_tween()
	_banner_tween.tween_interval(1.3)
	_banner_tween.tween_property(_event_banner, "modulate:a", 0.0, 0.35)
	_banner_tween.tween_callback(func(): _event_banner.hide())


func _refresh_hud() -> void:
	if _overtime:
		_goal_lbl.text = "잔업 +%d" % maxi(0, _delivered - _target)
	elif _from_handoff:
		_goal_lbl.text = "%d / %d" % [_outbound_done, _outbound_goal]
	else:
		_goal_lbl.text = "%d / %d" % [_delivered, _target]
	var hp_i := Rules.hp_display_pct(_health_u)
	_hp_lbl.text = "%d%%" % hp_i
	_hp_fill.size.x = 464.0 * clampf(float(_health_u) / float(Rules.MAX_HP_U), 0.0, 1.0)
	var hp_tex_id := "outbound.ui_ingame_hp_fill_critical" if hp_i <= 10 else (
			"outbound.ui_ingame_hp_fill_normal" if hp_i >= 30 else "outbound.ui_ingame_hp_fill_warning")
	_hp_fill.texture = catalog.texture(hp_tex_id) if catalog else null
	for i: int in 2:
		_truck_lbls[i].text = "%d / 10" % _truck_counts[i]
		_truck_fills[i].size.x = _dock_fill_max_w * clampf(float(_truck_counts[i]) / 10.0, 0.0, 1.0)
		_truck_fills[i].texture = catalog.texture("outbound.ui_truck_load_fill_full" if _truck_counts[i] >= 9 else "outbound.ui_truck_load_fill") if catalog else null
	_refresh_timer_only()


func _refresh_timer_only() -> void:
	var sec := ceili(_time_left)
	if sec == _last_timer_sec:
		return
	_last_timer_sec = sec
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
	# DECISIONS.md #4: Deadline takes precedence if pause and time-up collide
	if _elapsed_ms >= _total_time_ms or _time_left <= 0.0:
		_finish_shift("time_up", false)
		return
	_flush_due_plan_boxes(_elapsed_ms)
	if _finished:
		return
	AppState.play_sfx("S05")
	AppState.stop_loop_sfx()
	_paused = true
	_boost_pointer_id = -99
	# Server ends boost automatically when pause event is recorded (no separate boost_end needed)
	_set_boost(false, false, false)
	_pause_elapsed_ms = clampi(maxi(_elapsed_ms, _last_event_ms), 0, maxi(0, _total_time_ms - 1))
	_record_event({"elapsed_ms": _pause_elapsed_ms, "type": "pause"})
	_flush_checkpoints()
	_hud.set_focus_behavior_recursive(Control.FOCUS_BEHAVIOR_DISABLED)
	_hud.set_mouse_behavior_recursive(Control.MOUSE_BEHAVIOR_DISABLED)
	_pause_overlay.open_pause({
		"job_name": "물류왕",
		"delivered": _outbound_done if _from_handoff else _delivered,
		"target": _outbound_goal if _from_handoff else _target,
		"time_left": _time_left,
		"health_pct": float(Rules.hp_display_pct(_health_u)),
		"overtime": _overtime,
		"alcohol": _alcohol_risk,
	})


func _on_pause_resumed() -> void:
	_paused = false
	AppState.start_loop_sfx("S15", 1.0)
	_record_event({"elapsed_ms": _pause_elapsed_ms, "type": "resume"})
	_sync_belt_boxes()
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
	if reason == "time_up":
		_flush_due_plan_boxes(_total_time_ms - 1)
		if _finished:
			return
	_finished = true
	AppState.stop_loop_sfx()
	AppState.fade_out_bgm(0.25)
	AppState.stop_sfx_except([])
	if not gave_up:
		AppState.play_sfx("S26")
	_boost_pointer_id = -99
	_set_boost(false, false)
	shift_finished.emit({
		"shift_id": _shift_id,
		"mode": str(plan.get("mode", "outbound_only")),
		"delivered": _delivered,
		"target": _target,
		"bundle4_count": _bundle4_count,
		"combo5_count": _combo5_count,
		"gold_count": _gold_count,
		"wrong_count": _wrong_count,
		"max_bundle": _max_bundle,
		"max_combo": _max_combo,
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
