extends "res://ui/page.gd"

const Gear := preload("res://scripts/equipment.gd")
const Dto := preload("res://scripts/api_dto.gd")
var started := false
var failed := false
var textured_start := false
var boss_info := {}
var shift_plan := {}
var _cached_line := ""
var _cd_tween: Tween
var _offer_id := ""
var _can_start := true
var _blocked_reason := ""
var _prepared_shift_id := ""
var _prepare_token := ""
var started_shift := {}
var _brief_req := 0


func build() -> void:
	var player := AppState.player
	var lv := int(player.get("level", 1))
	boss_info = Data.boss_for_level(lv)
	shift_plan = Data.shift_plan(player)
	_apply_art()
	Style.display($Target)
	Style.display($Duration)
	$Line.add_theme_constant_override("line_spacing", 6)
	var target: int = int(shift_plan.target)
	var base_duration: int = int(shift_plan.duration)
	var bonus: int = Gear.time_bonus(player.equipped_ids)
	$Name.text = str(boss_info.name)
	$Job.text = str(boss_info.job)
	$Target.text = "물건 %d개" % target
	$ShiftMode.text = str(shift_plan.label)
	$Duration.text = "%d초" % (base_duration + bonus)
	if bonus > 0:
		$TimeBonus.text = "장비 보너스 +%d초" % bonus
		$TimeBonus.show()
	else:
		$TimeBonus.hide()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_responsive_layout()
	$Start.pressed.connect(_prepare)
	$FailBox/Retry.pressed.connect(func():
		AppState.play_sfx("S04")
		_prepare())
	$FailBox/BackLobby.pressed.connect(func():
		AppState.play_sfx("S03")
		_cancel_prepared_if_any()
		closed.emit())
	if api and api.is_remote():
		_load_remote_briefing()


func _cancel_prepared_if_any() -> void:
	if api and api.is_remote() and not _prepared_shift_id.is_empty() and not started:
		var sid := _prepared_shift_id
		_prepared_shift_id = ""
		_prepare_token = ""
		api.shift_cancel_async(sid)


func back() -> void:
	if busy:
		return
	_cancel_prepared_if_any()
	super.back()


func _load_remote_briefing() -> void:
	_brief_req += 1
	var token := _brief_req
	_offer_id = ""
	$Start.disabled = true
	$FailBox.hide()
	$Note.text = "브리핑 확인 중..."
	$Note.show()
	var data: Dictionary = await api.fetch_briefing_async()
	if not is_inside_tree() or token != _brief_req:
		return
	if data.has("error"):
		$Start.hide()
		$FailBox/FailMsg.text = str(data.get("message", Dto.error_message(str(data.error))))
		$FailBox.show()
		$Note.hide()
		failed = true
		return
	if data.has("player") and data.player is Dictionary:
		AppState.apply_player(data.player)
	var off: Dictionary = data.get("offer", {}) if data.get("offer") is Dictionary else {}
	_offer_id = str(off.get("offer_id", ""))
	var goal := int(off.get("goal", shift_plan.get("target", 80)))
	var total_s := int(round(float(off.get("total_time_ms", 120000)) / 1000.0))
	var extra_s := int(round(float(off.get("extra_time_ms", 0)) / 1000.0))
	var srv_mode := str(off.get("mode", "integrated"))
	var mode_label := "분류 전용 · 첫 근무" if srv_mode == "sorting_only" else ("출고 전용 · 2회차" if srv_mode == "outbound_only" else "통합 · 분류→출고")
	$Target.text = "물건 %d개" % goal
	$ShiftMode.text = mode_label
	$Duration.text = "%d초" % total_s
	if extra_s > 0:
		$TimeBonus.text = "장비 보너스 +%d초" % extra_s
		$TimeBonus.show()
	else:
		$TimeBonus.hide()
	var boss_d: Dictionary = data.get("boss", {}) if data.get("boss") is Dictionary else {}
	if not boss_d.is_empty():
		boss_info["name"] = str(boss_d.get("name", boss_info.get("name", "")))
		boss_info["portrait"] = str(boss_d.get("asset_id", boss_info.get("portrait", "brief.boss_lv1")))
		$Name.text = str(boss_info.name)
		var line := str(boss_d.get("line", ""))
		if not line.is_empty():
			_cached_line = line
	_can_start = bool(data.get("can_start", true))
	_blocked_reason = "" if data.get("blocked_reason") == null else str(data.get("blocked_reason"))
	_apply_responsive_layout()
	$Start.show()
	if not _can_start:
		$Start.disabled = true
		$Note.text = Dto.error_message(_blocked_reason)
		$Note.show()
	else:
		$Start.disabled = false
		$Note.hide()


func _on_viewport_resized() -> void:
	if not is_inside_tree():
		return
	_apply_responsive_layout()


func _apply_responsive_layout() -> void:
	var canvas := stage_canvas()
	var tall_phone := (canvas.size.x / maxf(1.0, canvas.size.y)) < 0.52
	var nodes := [
		$Card, $Title, $Close, $Manager, $Name, $Job, $Speech, $Line,
		$GoalBox, $TimeBox, $GoalTitle, $TimeTitle, $Target, $ShiftMode,
		$Duration, $TimeBonus, $Note, $Start, $FailBox,
	]
	for n: Control in nodes:
		if not n.has_meta("orig_pos"):
			n.set_meta("orig_pos", n.position)
			n.set_meta("orig_size", n.size)
	var center := Vector2(360.0, 604.0)
	var k := 1.045 if tall_phone else 1.0
	var dy := 18.0 if tall_phone else 0.0
	for n: Control in nodes:
		var op: Vector2 = n.get_meta("orig_pos")
		var os: Vector2 = n.get_meta("orig_size")
		if n == $Duration and not $TimeBonus.visible:
			op = Vector2(op.x, 716.0)
		n.position = center + (op - center) * k + Vector2(0.0, dy)
		n.size = os * k
	$Name.add_theme_font_size_override("font_size", 25 if tall_phone else 22)
	$Job.add_theme_font_size_override("font_size", 21 if tall_phone else 18)
	$Line.add_theme_font_size_override("font_size", 23 if tall_phone else 20)
	$Target.add_theme_font_size_override("font_size", 36 if tall_phone else 33)
	$ShiftMode.add_theme_font_size_override("font_size", 22 if tall_phone else 19)
	$Duration.add_theme_font_size_override("font_size", 36 if tall_phone else 33)
	$TimeBonus.add_theme_font_size_override("font_size", 22 if tall_phone else 19)
	$Note.add_theme_font_size_override("font_size", 23 if tall_phone else 21)
	$FailBox/FailMsg.add_theme_font_size_override("font_size", 27 if tall_phone else 25)
	var fail_w := float($FailBox.size.x)
	var fail_h := float($FailBox.size.y)
	$FailBox/FailMsg.position = Vector2(0.0, 0.0)
	$FailBox/FailMsg.size = Vector2(fail_w, 34.0 * k)
	var btn_w := 270.0 * k
	var btn_h := 89.0 * k
	var btn_y := 34.0 * k
	$FailBox/Retry.position = Vector2(10.0 * k, btn_y)
	$FailBox/Retry.size = Vector2(btn_w, minf(btn_h, fail_h - btn_y))
	$FailBox/BackLobby.position = Vector2(fail_w - 10.0 * k - btn_w, btn_y)
	$FailBox/BackLobby.size = Vector2(btn_w, minf(btn_h, fail_h - btn_y))
	if _cached_line.is_empty():
		var player := AppState.player
		var lv := int(player.get("level", 1))
		_cached_line = Data.manager_line(lv, player.equipped_ids)
	$Line.text = _wrap_korean(_cached_line, $Line)
	if catalog:
		_build_manager_portrait()


func _apply_art() -> void:
	if not catalog:
		_fallback_art()
		return
	$Backdrop.color = catalog.dim("brief.dim")
	var clip_tex: Texture2D = catalog.texture("brief.clipboard")
	if clip_tex:
		$Card.add_theme_stylebox_override("panel", Style.surface(clip_tex))
		$Title.hide()
	else:
		paint($Card, PAPER)
	if Style.image_button($Close, catalog, "brief.close"):
		$Close.text = ""
	var speech_tex: Texture2D = catalog.texture("brief.speech_bubble")
	if speech_tex:
		$Speech.add_theme_stylebox_override("panel", Style.surface(speech_tex))
	else:
		paint($Speech, Color("fffdf4"))
	var goal_tex: Texture2D = catalog.texture("brief.postit_goal")
	if goal_tex:
		$GoalBox.add_theme_stylebox_override("panel", Style.surface(goal_tex))
		$GoalTitle.hide()
	else:
		paint($GoalBox, Color("fff4cf"))
	var time_tex: Texture2D = catalog.texture("brief.postit_time")
	if time_tex:
		$TimeBox.add_theme_stylebox_override("panel", Style.surface(time_tex))
		$TimeTitle.hide()
	else:
		paint($TimeBox, Color("def7f2"))
	if Style.image_button($Start, catalog, "brief.start"):
		textured_start = true
		$Start.text = ""
		var dis_tex: Texture2D = catalog.texture("brief.start_disabled")
		if dis_tex:
			$Start.add_theme_stylebox_override("disabled", Style.surface(dis_tex))
	if Style.image_button($FailBox/Retry, catalog, "brief.retry"):
		$FailBox/Retry.text = ""
	if Style.image_button($FailBox/BackLobby, catalog, "brief.back_lobby"):
		$FailBox/BackLobby.text = ""
	_build_manager_portrait()


func _fallback_art() -> void:
	paint($GoalBox, Color("fff4cf"))
	paint($TimeBox, Color("def7f2"))
	paint($Speech, Color("fffdf4"))
	$Manager.draw.connect(func():
		Icons.profile($Manager)
		$Manager.draw_rect(Rect2(15, 13, 71, 20), GOLD)
		$Manager.draw_rect(Rect2(8, 28, 85, 8), INK))


func _build_manager_portrait() -> void:
	clear_list($Manager)
	var portrait_id: String = str(boss_info.get("portrait", "brief.boss_lv1"))
	var boss_tex: Texture2D = catalog.texture(portrait_id)
	if not boss_tex:
		boss_tex = catalog.texture("brief.boss_lv1")
	var frame_tex: Texture2D = catalog.texture("brief.portrait_frame")
	if not boss_tex:
		_fallback_art()
		return
	var sz: Vector2 = $Manager.size
	var inset := 5.0
	var inner := sz.x - inset * 2.0
	var mask := Panel.new()
	mask.mouse_filter = MOUSE_FILTER_IGNORE
	mask.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var circle := StyleBoxFlat.new()
	circle.bg_color = Color("f6ecd4")
	circle.set_corner_radius_all(roundi(inner * 0.5))
	mask.add_theme_stylebox_override("panel", circle)
	put($Manager, mask, "Mask", Rect2(inset, inset, inner, inner))
	var bust := TextureRect.new()
	bust.texture = boss_tex
	bust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bust.mouse_filter = MOUSE_FILTER_IGNORE
	put(mask, bust, "Bust", Rect2(-3, 2, inner + 6.0, inner + 6.0))
	if frame_tex:
		var frame := TextureRect.new()
		frame.texture = frame_tex
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.mouse_filter = MOUSE_FILTER_IGNORE
		put($Manager, frame, "Frame", Rect2(Vector2.ZERO, sz))


func _wrap_korean(text: String, label: Label) -> String:
	var font: Font = label.get_theme_default_font()
	var fsize: int = label.get_theme_font_size("font_size")
	var max_w: float = label.size.x - 16.0
	var words := text.split(" ")
	var lines := PackedStringArray()
	var current := ""
	for w: String in words:
		var candidate := w if current.is_empty() else current + " " + w
		if not current.is_empty() and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w:
			lines.append(current)
			current = w
		else:
			current = candidate
	if not current.is_empty():
		lines.append(current)
	return "\n".join(lines)


func _show_countdown_badge(asset_id: String, wide := false) -> void:
	var tex: Texture2D = catalog.texture(asset_id) if catalog else null
	var wrap: Panel = $Countdown/BadgeWrap
	var badge: TextureRect = $Countdown/BadgeWrap/Badge
	var sz := Vector2(336, 156) if wide else Vector2(180, 180)
	wrap.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
	wrap.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	wrap.size = sz
	wrap.position = Vector2(360.0 - sz.x * 0.5, 600.0 - sz.y * 0.5)
	wrap.pivot_offset = sz * 0.5
	badge.position = Vector2.ZERO
	badge.size = sz
	badge.texture = tex
	wrap.scale = Vector2(0.75, 0.75)
	var tw := create_tween()
	tw.tween_property(wrap, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _prepare() -> void:
	if busy:
		return
	if started:
		AppState.play_sfx("S03")
		closed.emit()
		return
	if not Rules.can_work_player(AppState.player):
		AppState.play_sfx("S18")
		offer("체력 충전 필요!", "탕비실에서 체력을 회복해 주세요.", {"로비로 돌아가기": closed.emit})
		return
	if not failed:
		AppState.play_sfx("S04")
	failed = false
	$FailBox.hide()
	$Start.show()
	busy = true
	$Close.disabled = true
	$Start.disabled = true
	$Note.text = "작업장 준비 중..."
	$Note.show()
	if api and api.is_remote():
		if _offer_id.is_empty():
			await _load_remote_briefing()
			if not is_inside_tree():
				return
			if _offer_id.is_empty() or not _can_start:
				busy = false
				$Close.disabled = false
				return
		var prep: Dictionary = await api.shift_prepare_async(_offer_id)
		if not is_inside_tree():
			return
		if prep.has("error"):
			busy = false
			failed = true
			$Close.disabled = false
			$Start.disabled = false
			$Start.hide()
			$FailBox/FailMsg.text = str(prep.get("message", Dto.error_message(str(prep.error))))
			$FailBox.show()
			$Note.hide()
			AppState.play_sfx("S18")
			if str(prep.error) == "OFFER_EXPIRED":
				_offer_id = ""
			return
		_prepared_shift_id = str(prep.get("shift_id", ""))
		_prepare_token = str(prep.get("prepare_token", _prepared_shift_id))
		$Note.hide()
		$Countdown.show()
		for seconds: int in [3, 2, 1]:
			_show_countdown_badge("brief.cd%d" % seconds, false)
			AppState.play_sfx("S13")
			await get_tree().create_timer(0.95).timeout
			if not is_inside_tree():
				_cancel_prepared_if_any()
				return
		var st_res: Dictionary = await api.shift_start_async(_prepared_shift_id, _prepare_token)
		if not is_inside_tree():
			return
		if st_res.has("error"):
			$Countdown.hide()
			_cancel_prepared_if_any()
			busy = false
			failed = true
			$Close.disabled = false
			$Start.disabled = false
			$Start.hide()
			$FailBox/FailMsg.text = str(st_res.get("message", Dto.error_message(str(st_res.error))))
			$FailBox.show()
			AppState.play_sfx("S18")
			return
		if st_res.has("player") and st_res.player is Dictionary:
			AppState.apply_player(st_res.player)
		started_shift = {
			"shift_id": _prepared_shift_id,
			"config": prep.get("config", {}),
			"shift": st_res.get("shift", prep.get("shift", {})),
			"checkpoint": st_res.get("checkpoint", {}),
			"started_at": str(st_res.get("started_at", "")),
		}
		_prepared_shift_id = ""
		_prepare_token = ""
		AppState.play_sfx("S14")
		$Countdown.hide()
		started = true
		busy = false
		requested.emit("play")
		return
	await get_tree().create_timer(0.4).timeout
	if not is_inside_tree():
		return
	if api.scenario == "prepare_failure":
		api.scenario = ""
		busy = false
		failed = true
		$Close.disabled = false
		$Start.disabled = false
		$Start.hide()
		$FailBox.show()
		$Note.hide()
		AppState.play_sfx("S18")
		return
	$Note.hide()
	$Countdown.show()
	for seconds: int in [3, 2, 1]:
		_show_countdown_badge("brief.cd%d" % seconds, false)
		AppState.play_sfx("S13")
		await get_tree().create_timer(0.95).timeout
		if not is_inside_tree():
			return
	# Plan v2.11 BRIEF-02-3: 3-2-1 only, no GO splash or extra wait — shutter SFX and start immediately
	AppState.play_sfx("S14")
	$Countdown.hide()
	started = true
	busy = false
	requested.emit("play")
