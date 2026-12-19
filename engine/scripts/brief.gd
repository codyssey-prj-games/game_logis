extends "res://ui/page.gd"

const Gear := preload("res://scripts/equipment.gd")
var started := false
var failed := false
var textured_start := false


func build() -> void:
	_apply_art()
	var player := AppState.player
	var is_first: bool = bool(player.get("first_shift", false))
	var target: int = Data.SHIFT.first_target if is_first else Data.SHIFT.target
	var base_duration: int = Data.SHIFT.first_duration if is_first else Data.SHIFT.duration
	var bonus: int = Gear.time_bonus(player.equipped_ids)
	$Line.text = _wrap_korean(Data.manager_line(player.level, player.equipped_ids), $Line)
	$Target.text = "물건 %d개" % target
	$Duration.text = "%d초" % (base_duration + bonus)
	if bonus > 0:
		$TimeBonus.text = "장비 보너스 +%d초" % bonus
		$TimeBonus.show()
		$Duration.position.y = 706.0
	else:
		$TimeBonus.hide()
		$Duration.position.y = 714.0
	$Start.pressed.connect(_prepare)
	$FailBox/Retry.pressed.connect(func():
		AppState.play_sfx("S04")
		_prepare())
	$FailBox/BackLobby.pressed.connect(func():
		AppState.play_sfx("S05")
		closed.emit())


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
	var boss_tex: Texture2D = catalog.texture("brief.boss_lv1")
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
	if wide:
		var sz := Vector2(336, 156)
		wrap.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
		wrap.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		wrap.size = sz
		wrap.position = Vector2(360.0 - sz.x * 0.5, 600.0 - sz.y * 0.5)
		wrap.pivot_offset = sz * 0.5
		badge.position = Vector2.ZERO
		badge.size = sz
	else:
		# Clip circular badge to its opaque bounds (14..265, 14..271 of 280px) so upper highlight pill never bleeds outside.
		var clip_sz := Vector2(162, 165)
		var mask := StyleBoxFlat.new()
		mask.bg_color = Color.WHITE
		mask.set_corner_radius_all(81)
		wrap.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		wrap.add_theme_stylebox_override("panel", mask)
		wrap.size = clip_sz
		wrap.position = Vector2(360.0 - clip_sz.x * 0.5, 600.0 - clip_sz.y * 0.5)
		wrap.pivot_offset = clip_sz * 0.5
		badge.position = Vector2(-9, -9)
		badge.size = Vector2(180, 180)
	badge.texture = tex
	wrap.scale = Vector2(0.75, 0.75)
	var tw := create_tween()
	tw.tween_property(wrap, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _prepare() -> void:
	if busy:
		return
	if started:
		AppState.play_sfx("S05")
		closed.emit()
		return
	if not Rules.can_work(AppState.player.health_pct):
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
	_show_countdown_badge("brief.cd_go", true)
	AppState.play_sfx("S14")
	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree():
		return
	$Countdown.hide()
	started = true
	$Note.text = "근무 시작 완료 · 작업장(컨베이어벨트) 연결 예정"
	$Note.show()
	Style.place($Start, 225, 808, 270, 89)
	if catalog and Style.image_button($Start, catalog, "brief.back_lobby"):
		$Start.text = ""
	else:
		$Start.text = "로비로 돌아가기"
	$Start.disabled = false
	$Close.disabled = false
	busy = false
