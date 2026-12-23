extends Control

const Style := preload("res://ui/skin.gd")
const INK := Color("2b1e17")
const PAPER := Color("fff8e3")
const GOLD := Color("ffd448")
const TEAL := Color("166a6e")
const RED := Color("b83226")

signal resumed
signal gave_up

var catalog
var _tall_phone := false
var _state := "hidden" # hidden | pause | confirm | countdown
var _countdown_token := 0
var _overtime := false
var _alcohol := false

var _shutter: TextureRect
var _pause_card: Panel
var _confirm_card: Panel
var _status_lbl: Label
var _confirm_body: Label
var _confirm_warn: Label
var _confirm_giveup_btn: Button
var _confirm_lock_token := 0
var _cd_wrap: Control
var _cd_badge: TextureRect
var _cd_tween: Tween
var _shutter_tween: Tween


func setup(cat, tall_phone: bool) -> void:
	catalog = cat
	_tall_phone = tall_phone
	name = "PauseOverlay"
	position = Vector2(-240, -240)
	size = Vector2(1200, 1800)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _build_ui() -> void:
	for c in get_children():
		c.queue_free()
	# Shutter background covering entire viewport
	_shutter = TextureRect.new()
	_shutter.name = "Shutter"
	_shutter.position = Vector2.ZERO
	_shutter.size = Vector2(1200, 1800)
	_shutter.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shutter.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_shutter.mouse_filter = MOUSE_FILTER_STOP
	var sh_tex: Texture2D = catalog.texture("pause.bg_pause_shutter_3x4") if catalog else null
	if sh_tex:
		_shutter.texture = sh_tex
	else:
		var bg := ColorRect.new()
		bg.color = Color("242b33")
		bg.size = Vector2(1200, 1800)
		_shutter.add_child(bg)
	add_child(_shutter)

	var cx := 600.0
	var cy := 880.0

	# --- 1) Pause modal (1080x1260 -> 1:1 aspect 0.857) ---
	var pw := 590.0 if _tall_phone else 540.0
	var ph := roundf(pw * 1260.0 / 1080.0)
	_pause_card = Panel.new()
	_pause_card.name = "PauseCard"
	_pause_card.position = Vector2(cx - pw * 0.5, cy - ph * 0.5)
	_pause_card.size = Vector2(pw, ph)
	var ptex: Texture2D = catalog.texture("pause.ui_pause_modal_panel") if catalog else null
	if ptex:
		_pause_card.add_theme_stylebox_override("panel", Style.surface(ptex))
	else:
		_pause_card.add_theme_stylebox_override("panel", Style.panel(PAPER, 22, 4))
	add_child(_pause_card)

	if not ptex:
		_make_label(_pause_card, "Heading", Rect2(24, ph * 0.14, pw - 48, 56), "일시정지", 36 if _tall_phone else 32, INK)
	_status_lbl = _make_label(_pause_card, "Status", Rect2(48, ph * 0.332, pw - 96, ph * 0.114), "", 23 if _tall_phone else 21, INK)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_make_label(_pause_card, "SubNote", Rect2(44, ph * 0.464, pw - 88, 38), "작업장을 가리고 시계를 멈췄어요", 22 if _tall_phone else 20, INK)

	# Resume button: 720x168 (1:1) — snug below expanded 2-line status box
	var rw := 446.0 if _tall_phone else 406.0
	var rh := roundf(rw * 168.0 / 720.0)
	var resume_btn := Button.new()
	resume_btn.name = "Resume"
	resume_btn.position = Vector2((pw - rw) * 0.5, ph * 0.534)
	resume_btn.size = Vector2(rw, rh)
	if catalog and Style.image_button(resume_btn, catalog, "pause.btn_resume"):
		resume_btn.text = ""
	else:
		Style.button(resume_btn, GOLD)
		resume_btn.text = "이어하기"
		resume_btn.add_theme_font_size_override("font_size", 28)
	resume_btn.pressed.connect(_start_resume_countdown)
	_pause_card.add_child(resume_btn)

	# Give up button: 720x152 (1:1)
	var gh := roundf(rw * 152.0 / 720.0)
	var giveup_btn := Button.new()
	giveup_btn.name = "GiveUp"
	giveup_btn.position = Vector2((pw - rw) * 0.5, ph * 0.534 + rh + 16.0)
	giveup_btn.size = Vector2(rw, gh)
	if catalog and Style.image_button(giveup_btn, catalog, "pause.btn_giveup"):
		giveup_btn.text = ""
	else:
		Style.button(giveup_btn, PAPER)
		giveup_btn.text = "근무 포기"
		giveup_btn.add_theme_font_size_override("font_size", 26)
	giveup_btn.pressed.connect(_show_confirm)
	_pause_card.add_child(giveup_btn)

	_make_label(_pause_card, "BottomHint", Rect2(44, ph * 0.872, pw - 88, 36), "이어하기 누르면 3 · 2 · 1 후 재개!", 20 if _tall_phone else 18, Color("6e5b4b"))

	# --- 2) Give-up confirm modal (1080x1180 -> 1:1, enlarged for >=body-sized warning text) ---
	var cw := 648.0 if _tall_phone else 604.0
	var ch := roundf(cw * 1180.0 / 1080.0)
	_confirm_card = Panel.new()
	_confirm_card.name = "ConfirmCard"
	_confirm_card.position = Vector2(cx - cw * 0.5, cy - ch * 0.5)
	_confirm_card.size = Vector2(cw, ch)
	_confirm_card.visible = false
	var ctex: Texture2D = catalog.texture("pause.ui_giveup_confirm_panel") if catalog else null
	if ctex:
		_confirm_card.add_theme_stylebox_override("panel", Style.surface(ctex))
	else:
		_confirm_card.add_theme_stylebox_override("panel", Style.panel(PAPER, 22, 4))
	add_child(_confirm_card)

	if not ctex:
		_make_label(_confirm_card, "Heading", Rect2(24, ch * 0.08, cw - 48, 56), "근무를 포기할까요?", 34 if _tall_phone else 30, Color("fff8e3"))
	# Main warning ABOVE the baked pink box (y=0.205..0.335)
	_confirm_body = _make_label(_confirm_card, "Body", Rect2(40, ch * 0.205, cw - 80, ch * 0.125),
			"이번 판 급여와 운반 기록은 남지 않아요.\n사용한 체력은 돌아오지 않아요.", 23 if _tall_phone else 21, INK)
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Conditional bullet notices INSIDE the expanded v2.10 pale-pink box — generous left/right margin & >= Body size
	_confirm_warn = _make_label(_confirm_card, "WarnBullets", Rect2(cw * 0.122, ch * 0.354, cw * 0.756, ch * 0.220),
			"", 23 if _tall_phone else 21, Color("8f2920"))
	_confirm_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_confirm_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Keep working: 720x168 (1:1) — snug below the expanded coral warning box
	var crw := 436.0 if _tall_phone else 404.0
	var crh := roundf(crw * 168.0 / 720.0)
	var keep_btn := Button.new()
	keep_btn.name = "KeepWorking"
	keep_btn.position = Vector2((cw - crw) * 0.5, ch * 0.602)
	keep_btn.size = Vector2(crw, crh)
	if catalog and Style.image_button(keep_btn, catalog, "pause.btn_keep_working"):
		keep_btn.text = ""
	else:
		Style.button(keep_btn, TEAL, true)
		keep_btn.text = "계속 근무"
		keep_btn.add_theme_font_size_override("font_size", 28)
	keep_btn.pressed.connect(func():
		AppState.play_sfx("S05")
		# Plan v2.11 SHIFT-11: '계속 근무' resumes immediately via 3-2-1 without re-opening pause card
		_start_resume_countdown())
	_confirm_card.add_child(keep_btn)

	# Confirm give up: 620x152 (1:1) — guarded with 0.6s input lock against accidental double-tap
	var fw := 378.0 if _tall_phone else 350.0
	var fh := roundf(fw * 152.0 / 620.0)
	_confirm_giveup_btn = Button.new()
	_confirm_giveup_btn.name = "ConfirmGiveUp"
	_confirm_giveup_btn.position = Vector2((cw - fw) * 0.5, ch * 0.602 + crh + 16.0)
	_confirm_giveup_btn.size = Vector2(fw, fh)
	if catalog and Style.image_button(_confirm_giveup_btn, catalog, "pause.btn_confirm_giveup"):
		_confirm_giveup_btn.text = ""
	else:
		Style.button(_confirm_giveup_btn, RED, true)
		_confirm_giveup_btn.text = "포기하기"
		_confirm_giveup_btn.add_theme_font_size_override("font_size", 26)
	_confirm_giveup_btn.pressed.connect(func():
		AppState.play_sfx("S04")
		_state = "hidden"
		visible = false
		gave_up.emit())
	_confirm_card.add_child(_confirm_giveup_btn)

	# --- 3) Countdown badge wrap ---
	_cd_wrap = Control.new()
	_cd_wrap.name = "CountdownWrap"
	_cd_wrap.size = Vector2(200, 200)
	_cd_wrap.position = Vector2(cx - 100.0, cy - 100.0)
	_cd_wrap.pivot_offset_ratio = Vector2(0.5, 0.5)
	_cd_wrap.visible = false
	add_child(_cd_wrap)

	_cd_badge = TextureRect.new()
	_cd_badge.size = Vector2(200, 200)
	_cd_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cd_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cd_wrap.add_child(_cd_badge)


func _make_label(parent: Node, node_name: String, rect: Rect2, text: String, sz: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.name = node_name
	lbl.position = rect.position
	lbl.size = rect.size
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	parent.add_child(lbl)
	return lbl


func open_pause(info: Dictionary) -> void:
	_countdown_token += 1
	if _cd_tween and _cd_tween.is_valid():
		_cd_tween.kill()
	_overtime = bool(info.get("overtime", false))
	_alcohol = bool(info.get("alcohol", false))
	var job_name := str(info.get("job_name", "근무"))
	var delivered := int(info.get("delivered", 0))
	var target := int(info.get("target", 20))
	var time_left := maxf(0.0, float(info.get("time_left", 0.0)))
	var hp := clampi(int(round(float(info.get("health_pct", 100.0)))), 0, 100)
	var mins := int(time_left) / 60
	var secs := int(time_left) % 60
	var head := ("%s · 잔업 +%d개" % [job_name, maxi(0, delivered - target)]) if _overtime else ("%s %d / %d개" % [job_name, delivered, target])
	_status_lbl.text = "%s\n남은 시간 %02d:%02d  ·  체력 %d%%" % [head, mins, secs, hp]
	_state = "pause"
	_pause_card.show()
	_confirm_card.hide()
	_cd_wrap.hide()
	if _shutter_tween and _shutter_tween.is_valid():
		_shutter_tween.kill()
	_shutter.position.y = 0.0
	_pause_card.scale = Vector2.ONE
	_pause_card.modulate.a = 1.0
	visible = true


func _show_confirm() -> void:
	AppState.play_sfx("S03")
	var bullets: Array[String] = []
	if _overtime:
		bullets.append("• 잔업 중 포기 시: 기본 급여도 받지 못해요.")
	if _alcohol:
		bullets.append("• 술 적용 중 포기: 음주 조건은 복구 안 돼요.")
	if bullets.is_empty():
		bullets.append("• 지금 포기하면 이번 판 진행 내역이 모두 초기화됩니다.")
		bullets.append("• 일반 근무 포기 시 급여와 성장 기록이 남지 않아요.")
	_confirm_warn.text = "\n".join(bullets)
	_confirm_warn.show()
	_state = "confirm"
	_pause_card.hide()
	_confirm_card.show()
	# Prevent accidental double-tap from immediately confirming give-up
	_confirm_lock_token += 1
	var tok := _confirm_lock_token
	_confirm_giveup_btn.disabled = true
	_confirm_giveup_btn.modulate.a = 0.55
	var t := get_tree().create_timer(0.6)
	t.timeout.connect(func():
		if is_instance_valid(_confirm_giveup_btn) and tok == _confirm_lock_token and _state == "confirm":
			_confirm_giveup_btn.disabled = false
			_confirm_giveup_btn.modulate.a = 1.0)


func _start_resume_countdown() -> void:
	AppState.play_sfx("S04")
	_countdown_token += 1
	var tok := _countdown_token
	_state = "countdown"
	_pause_card.hide()
	_confirm_card.hide()
	_cd_wrap.show()
	for num: int in [3, 2, 1]:
		var tex: Texture2D = catalog.texture("brief.cd%d" % num) if catalog else null
		_cd_badge.texture = tex
		_cd_wrap.scale = Vector2(0.7, 0.7)
		if _cd_tween and _cd_tween.is_valid():
			_cd_tween.kill()
		_cd_tween = _cd_wrap.create_tween()
		_cd_tween.tween_property(_cd_wrap, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		AppState.play_sfx("S13")
		await get_tree().create_timer(0.75).timeout
		if not is_inside_tree() or tok != _countdown_token:
			return
	_cd_wrap.hide()
	if _shutter_tween and _shutter_tween.is_valid():
		_shutter_tween.kill()
	_shutter_tween = create_tween()
	_shutter_tween.tween_property(_shutter, "position:y", -size.y, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await _shutter_tween.finished
	if not is_inside_tree() or tok != _countdown_token:
		return
	_shutter.position.y = 0.0
	_state = "hidden"
	visible = false
	resumed.emit()


func interrupt_by_os() -> void:
	if _state == "countdown" or _state == "confirm":
		_countdown_token += 1
		_state = "pause"
		_cd_wrap.hide()
		_confirm_card.hide()
		_pause_card.show()


func handle_back() -> bool:
	if not visible:
		return false
	if _state == "confirm":
		_state = "pause"
		_confirm_card.hide()
		_pause_card.show()
		return true
	if _state == "countdown":
		interrupt_by_os()
		return true
	return true
