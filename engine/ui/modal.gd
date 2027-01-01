extends Control

signal confirmed(value: String)
signal cancelled
signal account_action(action: String)
const UiStyle := preload("res://ui/skin.gd")
const HangulIme := preload("res://ui/hangul_ime.gd")
var kind := ""
var busy := false
var catalog: RefCounted
var settings_box: Control
var sound_row: Panel
var vibration_row: Panel
var version_row: Panel
var account_row: Control
var google_link_btn: Button
var google_restore_btn: Button
var credits_btn: Button
var delete_account_btn: Button
var sound_toggle: Button
var vibration_toggle: Button
var version_label: Label
var ime_prev := ""
var ime_cancel_ms := -1000
var ime_ended: Dictionary = {}
var ime_ended_frames := 0
var ime_last_auto: Dictionary = {}
var ime_pending: Array[Dictionary] = []
var ime_guard_busy := false


func _ready() -> void:
	$Card.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.CREAM, 32, 8, 12))
	$Input.add_theme_stylebox_override("normal", UiStyle.panel(Color.WHITE, 14, 4))
	var focus := UiStyle.panel(Color.WHITE, 14, 4)
	focus.border_color = UiStyle.TEAL
	$Input.add_theme_stylebox_override("focus", focus)
	UiStyle.button($Confirm)
	UiStyle.button($Cancel,UiStyle.CREAM)
	$Cancel.pressed.connect(func():
		AppState.play_sfx("S03")
		cancelled.emit())
	$Close.pressed.connect(func():
		AppState.play_sfx("S03")
		cancelled.emit())
	$Dim.gui_input.connect(_on_dim_input)
	$Alert.draw.connect(func(): UiStyle.picture($Alert, catalog.texture("title.alert")))
	$Input.caret_blink = true
	$Input.text_changed.connect(_count)
	$Input.focus_exited.connect(_on_input_focus_exited)
	$Confirm.pressed.connect(_submit)
	UiStyle.display($Heading)
	$Input.text_submitted.connect(func(_text): _submit())
	_build_settings()
	AppState.settings_changed.connect(_sync_settings)


func _make_setting_row(row_name: String, title: String) -> Panel:
	var row := Panel.new()
	row.name = row_name
	row.mouse_filter = MOUSE_FILTER_PASS
	settings_box.add_child(row)
	var lbl := Label.new()
	lbl.name = "Label"
	lbl.text = title
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 25)
	lbl.add_theme_color_override("font_color", UiStyle.INK)
	UiStyle.place(lbl, 26, 0, 220, 78)
	row.add_child(lbl)
	return row


func _build_settings() -> void:
	settings_box = Control.new()
	settings_box.name = "SettingsBox"
	settings_box.visible = false
	settings_box.mouse_filter = MOUSE_FILTER_PASS
	add_child(settings_box)
	sound_row = _make_setting_row("SoundRow", "소리")
	sound_toggle = Button.new()
	sound_toggle.name = "SoundToggle"
	sound_toggle.add_theme_font_size_override("font_size", 22)
	sound_toggle.pressed.connect(func():
		if not AppState.toggle_sound():
			AppState.play_sfx("S18")
			$Message.text = "소리 설정을 저장하지 못했어요."
			$Message.visible = true
		elif not AppState.muted:
			AppState.play_sfx("S17"))
	sound_row.add_child(sound_toggle)
	vibration_row = _make_setting_row("VibrationRow", "진동")
	vibration_toggle = Button.new()
	vibration_toggle.name = "VibrationToggle"
	vibration_toggle.add_theme_font_size_override("font_size", 22)
	vibration_toggle.pressed.connect(func():
		if not AppState.toggle_vibration():
			AppState.play_sfx("S18")
			$Message.text = "진동 설정을 저장하지 못했어요."
			$Message.visible = true
		else:
			AppState.play_sfx("S17"))
	vibration_row.add_child(vibration_toggle)
	version_row = _make_setting_row("VersionRow", "앱 버전")
	version_label = Label.new()
	version_label.name = "VersionLabel"
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	version_label.mouse_filter = MOUSE_FILTER_IGNORE
	version_label.add_theme_font_size_override("font_size", 22)
	version_label.add_theme_color_override("font_color", UiStyle.MUTED)
	version_row.add_child(version_label)
	account_row = Control.new()
	account_row.name = "AccountRow"
	account_row.mouse_filter = MOUSE_FILTER_PASS
	settings_box.add_child(account_row)
	google_link_btn = Button.new()
	google_link_btn.name = "GoogleLink"
	google_link_btn.text = "Google 연결"
	google_link_btn.pressed.connect(func():
		AppState.play_sfx("S05")
		account_action.emit("google_link"))
	account_row.add_child(google_link_btn)
	google_restore_btn = Button.new()
	google_restore_btn.name = "GoogleRestore"
	google_restore_btn.text = "계정 불러오기"
	google_restore_btn.pressed.connect(func():
		AppState.play_sfx("S05")
		account_action.emit("google_restore"))
	account_row.add_child(google_restore_btn)
	credits_btn = Button.new()
	credits_btn.name = "Credits"
	credits_btn.text = "정보 · 라이선스"
	credits_btn.flat = true
	credits_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		credits_btn.add_theme_color_override(st, UiStyle.MUTED)
	credits_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	credits_btn.pressed.connect(func():
		AppState.play_sfx("S05")
		account_action.emit("credits"))
	account_row.add_child(credits_btn)
	delete_account_btn = Button.new()
	delete_account_btn.name = "DeleteAccount"
	delete_account_btn.text = "계정 삭제"
	delete_account_btn.flat = true
	delete_account_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		delete_account_btn.add_theme_color_override(st, UiStyle.DANGER)
	delete_account_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	delete_account_btn.pressed.connect(func():
		AppState.play_sfx("S03")
		account_action.emit("delete_account"))
	account_row.add_child(delete_account_btn)


func _style_toggle(btn: Button, is_on: bool) -> void:
	if catalog and UiStyle.image_button(btn, catalog, "lobby.toggle_on" if is_on else "lobby.toggle_off", false):
		btn.text = ""
	else:
		btn.text = "ON" if is_on else "OFF"
		UiStyle.button(btn, UiStyle.GOLD if is_on else UiStyle.CREAM)


func _sync_settings() -> void:
	if not sound_toggle:
		return
	_style_toggle(sound_toggle, not AppState.muted)
	_style_toggle(vibration_toggle, AppState.vibration)
	version_label.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	if google_link_btn:
		var g_enabled := bool(AppState.features.get("google_login", true))
		var linked := bool(AppState.player.get("google_linked", false))
		google_link_btn.visible = g_enabled
		google_restore_btn.visible = g_enabled
		google_link_btn.text = "Google 연결됨 ✓" if linked else "Google 계정 연결"
		google_link_btn.disabled = linked
		UiStyle.asset_button(google_link_btn, "cream" if linked else "gold")
		UiStyle.asset_button(google_restore_btn, "cream")


func set_settings_notice(msg: String, is_err := false) -> void:
	if kind != "settings":
		return
	$Message.text = msg
	$Message.modulate = Color("fd6140") if is_err else UiStyle.TEAL
	$Message.visible = not msg.is_empty()
	_sync_settings()


func _on_dim_input(event: InputEvent) -> void:
	if kind == "settings" and not busy and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		$Dim.accept_event()
		cancelled.emit()


func open(mode: String, title: String, body: String, action: String, tag := "물류왕   /   MOCK") -> void:
	kind = mode
	busy = false
	$Kicker.text = tag
	$Heading.text = title
	$Input.visible = mode in ["name","rename"]
	$Cancel.visible = mode in ["rename","recover","delete_confirm"]
	$Confirm.visible = mode != "settings"
	$Confirm.add_theme_font_size_override("font_size", 26 if $Cancel.visible else 34)
	$Message.visible = mode != "settings"
	$Message.text = body
	$Message.modulate = Color.WHITE
	$Confirm.text = action
	$Confirm.disabled = false
	$Input.editable = true
	_layout()
	$Dim.modulate.a = 1.0
	$Card.modulate.a = 1.0
	$Card.scale = Vector2.ONE
	show()
	if mode != "settings":
		AppState.play_sfx("S07")
	if $Input.visible:
		_reset_ime_guard()
		call_deferred("_begin_edit")
	elif mode == "settings":
		sound_toggle.grab_focus()
	else:
		$Confirm.grab_focus()


func _reset_ime_guard() -> void:
	ime_prev = ""
	ime_ended.clear()
	ime_ended_frames = 0
	ime_last_auto.clear()
	ime_pending.clear()
	ime_cancel_ms = -1000


func _begin_edit() -> void:
	if not visible or not $Input.visible or busy:
		return
	$Input.grab_focus()
	if $Input.has_method("edit") and not $Input.call("is_editing"):
		$Input.call("edit")
	$Input.caret_column = $Input.text.length()


func _process(_delta: float) -> void:
	if ime_ended.is_empty():
		return
	ime_ended_frames += 1
	if ime_ended_frames >= 2:
		_commit_ime_ended("")


func _input(event: InputEvent) -> void:
	if not visible or not $Input.visible or busy:
		return
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_BACKSPACE, KEY_ESCAPE, KEY_DELETE]:
			ime_cancel_ms = Time.get_ticks_msec()
			ime_last_auto.clear()
		else:
			ime_cancel_ms = -1000
			if event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_HOME, KEY_END, KEY_SPACE]:
				ime_last_auto.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_IME_UPDATE:
		_on_ime_update()


func _snapshot_insert_pos() -> Dictionary:
	var has_sel: bool = $Input.has_selection()
	var pos: int = $Input.get_selection_from_column() if has_sel else $Input.caret_column
	var base_len: int = $Input.text.length() - ($Input.get_selected_text().length() if has_sel else 0)
	return {"pos": pos, "base_len": base_len}


func _queue_ime_commit(committed: String, snap: Dictionary) -> void:
	if committed.is_empty():
		return
	ime_pending.append({
		"text": committed,
		"pos": int(snap.pos),
		"base_len": int(snap.base_len),
	})
	call_deferred("_flush_ime_pending")


func _commit_ime_ended(next_curr: String) -> void:
	if ime_ended.is_empty():
		return
	var ended := ime_ended
	ime_ended = {}
	ime_ended_frames = 0
	var cancelled := Time.get_ticks_msec() - ime_cancel_ms < 250
	var committed := HangulIme.infer_commit(String(ended.prev), next_curr, cancelled)
	_queue_ime_commit(committed, ended)


func _on_ime_update() -> void:
	if not is_node_ready() or not visible or not $Input.visible or busy or ime_guard_busy:
		return
	if OS.has_feature("headless") or not DisplayServer.has_feature(DisplayServer.FEATURE_IME):
		return
	if not $Input.has_focus():
		return
	var curr: String = DisplayServer.ime_get_text()
	var now := Time.get_ticks_msec()
	var cancelled := now - ime_cancel_ms < 250

	if not ime_ended.is_empty():
		if curr.is_empty():
			return
		_commit_ime_ended(curr)
		ime_prev = curr
		return

	if curr.is_empty():
		if not ime_prev.is_empty():
			var snap := _snapshot_insert_pos()
			snap["prev"] = ime_prev
			ime_ended = snap
			ime_ended_frames = 0
			ime_prev = ""
		return

	if ime_prev.is_empty() and not ime_last_auto.is_empty() and now - int(ime_last_auto.ms) <= 150:
		var last_text: String = ime_last_auto.text
		var last_pos: int = int(ime_last_auto.pos)
		var fixed := HangulIme.infer_commit(last_text, curr, cancelled)
		if not fixed.is_empty() and fixed != last_text \
				and $Input.caret_column == last_pos + last_text.length() \
				and $Input.text.substr(last_pos, last_text.length()) == last_text:
			ime_guard_busy = true
			$Input.delete_text(last_pos, last_pos + last_text.length())
			$Input.caret_column = last_pos
			$Input.insert_text_at_caret(fixed)
			$Input.caret_column = mini(last_pos + fixed.length(), $Input.text.length())
			_count($Input.text)
			ime_guard_busy = false
		ime_last_auto.clear()

	var committed := HangulIme.infer_commit(ime_prev, curr, cancelled)
	ime_prev = curr
	if not committed.is_empty():
		_queue_ime_commit(committed, _snapshot_insert_pos())


func _on_input_focus_exited() -> void:
	if not visible or not $Input.visible or busy:
		return
	if not ime_ended.is_empty():
		_commit_ime_ended("")
	elif not ime_prev.is_empty():
		var cancelled := Time.get_ticks_msec() - ime_cancel_ms < 250
		var committed := HangulIme.infer_commit(ime_prev, "", cancelled)
		ime_prev = ""
		_queue_ime_commit(committed, _snapshot_insert_pos())


func _flush_ime_pending() -> void:
	if ime_pending.is_empty() or not visible or not $Input.visible:
		ime_pending.clear()
		return
	var queue := ime_pending.duplicate()
	ime_pending.clear()
	ime_guard_busy = true
	var shift := 0
	var changed := false
	for item: Dictionary in queue:
		var ch: String = item.text
		var pos: int = clampi(int(item.pos) + shift, 0, $Input.text.length())
		var current_text: String = $Input.text
		if current_text.substr(pos, ch.length()) == ch and current_text.length() >= int(item.base_len) + ch.length():
			continue
		var prev_caret: int = $Input.caret_column
		var inserted_at := pos
		if $Input.has_selection():
			inserted_at = $Input.get_selection_from_column()
			$Input.insert_text_at_caret(ch)
		else:
			if $Input.caret_column != pos:
				$Input.caret_column = pos
			$Input.insert_text_at_caret(ch)
			if prev_caret >= pos:
				$Input.caret_column = mini(prev_caret + ch.length(), $Input.text.length())
			else:
				$Input.caret_column = mini(prev_caret, $Input.text.length())
		ime_last_auto = {"text": ch, "pos": inserted_at, "ms": Time.get_ticks_msec()}
		shift += ch.length()
		changed = true
	if changed:
		_count($Input.text)
	ime_guard_busy = false


func relayout() -> void:
	if visible and not kind.is_empty():
		_layout()


func _is_tall_phone() -> bool:
	var vp := get_viewport_rect().size
	return (vp.x / maxf(1.0, vp.y)) < 0.52


func _layout() -> void:
	var rename := kind == "rename"
	var settings := kind == "settings"
	var intro := kind in ["name", "retry", "release", "update"]
	var tall := _is_tall_phone()
	$Dim.color = catalog.dim("badge.dim" if rename else "title.dim" if intro else "lobby.dim")
	$Alert.visible = intro and not $Input.visible
	$Close.visible = rename or settings
	$Heading.visible = true
	$Kicker.visible = rename or (not intro and not settings)
	settings_box.visible = settings
	if settings:
		var settings_tex: Texture2D = catalog.texture("lobby.settings_panel")
		var row_tex: Texture2D = catalog.texture("lobby.settings_row")
		if settings_tex:
			$Card.add_theme_stylebox_override("panel", UiStyle.surface(settings_tex))
			$Heading.visible = false
		else:
			$Card.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.CREAM, 32, 8, 12))
		var show_vib := OS.has_feature("mobile") or OS.is_debug_build()
		var show_google := bool(AppState.features.get("google_login", true))
		var card_w := 676.0 if tall else 604.0
		var card_h := (612.0 if tall else 556.0) - (0.0 if show_vib else (92.0 if tall else 84.0)) - (0.0 if show_google else (80.0 if tall else 72.0))
		var card_x := (720.0 - card_w) * 0.5
		var card_y := 640.0 - card_h * 0.5
		UiStyle.place($Card, card_x, card_y, card_w, card_h)
		UiStyle.place($Heading, card_x + 22.0, card_y + (26.0 if tall else 24.0), card_w - 44.0, 68.0 if tall else 62.0)
		var close_sz := 84.0 if tall else 76.0
		UiStyle.place($Close, card_x + card_w - close_sz - (10.0 if tall else 8.0), card_y + (12.0 if tall else 10.0), close_sz, close_sz)
		if UiStyle.image_button($Close, catalog, "lobby.settings_close", true, Vector2(8, 8)):
			$Close.text = ""
		elif UiStyle.image_button($Close, catalog, "badge.close", true, Vector2(10, 9)):
			$Close.text = ""
		else:
			UiStyle.button($Close, UiStyle.INK, true)
			$Close.text = "×"
		var pad_x := 44.0 if tall else 40.0
		var row_w := card_w - pad_x * 2.0
		var row_h := 80.0 if tall else 72.0
		var row_step := 92.0 if tall else 84.0
		UiStyle.place(settings_box, card_x + pad_x, card_y + (142.0 if tall else 128.0), row_w, 500.0 if tall else 440.0)
		for row: Panel in [sound_row, vibration_row, version_row]:
			row.add_theme_stylebox_override("panel", UiStyle.surface(row_tex) if row_tex else UiStyle.panel(Color.WHITE, 14, 3))
			var rl: Label = row.get_node("Label")
			rl.add_theme_font_size_override("font_size", 28 if tall else 24)
			UiStyle.place(rl, 28 if tall else 26, 0, 260 if tall else 220, row_h)
		var tog_w := 138.0 if tall else 122.0
		var tog_h := 56.0 if tall else 50.0
		var tog_x := row_w - tog_w - (22.0 if tall else 20.0)
		var tog_y := (row_h - tog_h) * 0.5
		UiStyle.place(sound_row, 0, 0, row_w, row_h)
		UiStyle.place(sound_toggle, tog_x, tog_y, tog_w, tog_h)
		vibration_row.visible = show_vib
		UiStyle.place(vibration_row, 0, row_step, row_w, row_h)
		UiStyle.place(vibration_toggle, tog_x, tog_y, tog_w, tog_h)
		var ver_y := row_step * 2.0 if show_vib else row_step
		UiStyle.place(version_row, 0, ver_y, row_w, row_h)
		version_label.add_theme_font_size_override("font_size", 24 if tall else 22)
		UiStyle.place(version_label, row_w - 284.0, 0, 260.0, row_h)
		var acc_y := ver_y + row_step + 4.0
		var acc_btn_h := 72.0 if tall else 64.0
		var acc_gap := 14.0
		var acc_half := (row_w - acc_gap) * 0.5
		var google_h := (acc_btn_h + 8.0) if show_google else 0.0
		var msg_h := 38.0 if tall else 34.0
		# 정보 · 라이선스(왼쪽) / 계정 삭제(오른쪽): 카드 하단 구석. 글자는 작게, 누르는 영역은 넉넉하게 둔다.
		var del_w := 160.0
		var cred_w := 196.0
		var del_h := 60.0 if tall else 56.0
		UiStyle.place(account_row, 0, acc_y, row_w, google_h + msg_h + del_h)
		var acc_font := 24 if tall else 22
		google_link_btn.add_theme_font_size_override("font_size", acc_font)
		google_restore_btn.add_theme_font_size_override("font_size", acc_font)
		credits_btn.add_theme_font_size_override("font_size", 20 if tall else 18)
		delete_account_btn.add_theme_font_size_override("font_size", 20 if tall else 18)
		if show_google:
			UiStyle.place(google_link_btn, 0, 0, acc_half, acc_btn_h)
			UiStyle.place(google_restore_btn, acc_half + acc_gap, 0, acc_half, acc_btn_h)
		UiStyle.place(credits_btn, 0, google_h + msg_h, cred_w, del_h)
		UiStyle.place(delete_account_btn, row_w - del_w, google_h + msg_h, del_w, del_h)
		UiStyle.place($Message, card_x + pad_x, card_y + (142.0 if tall else 128.0) + acc_y + google_h, row_w, msg_h)
		$Message.add_theme_font_size_override("font_size", 21 if tall else 18)
		_sync_settings()
		return
	if not intro and not rename:
		var is_credits := kind == "credits"
		var is_danger := kind in ["delete_confirm", "recover", "save_error", "sound_error"]
		var msg_font := 22 if is_credits else 24
		$Message.add_theme_font_size_override("font_size", msg_font)
		var card_w := 604.0
		var pad_x := 44.0
		var inner_w := card_w - pad_x * 2.0
		var pad_top := 42.0
		var pad_bot := 50.0
		var kicker_h := 32.0
		var heading_h := 54.0
		var msg_h := UiStyle.measure_wrapped_height($Message, inner_w, msg_font, 48.0)
		var gap_k_h := 6.0
		var gap_h_m := 18.0
		var gap_m_b := 30.0
		var btn_h := 82.0
		var card_h := pad_top + kicker_h + gap_k_h + heading_h + gap_h_m + msg_h + gap_m_b + btn_h + pad_bot
		var card_x := (720.0 - card_w) * 0.5
		var card_y := 640.0 - card_h * 0.5
		$Card.add_theme_stylebox_override("panel", UiStyle.modal_panel_asset(is_danger))
		UiStyle.place($Card, card_x, card_y, card_w, card_h)
		var y := card_y + pad_top
		UiStyle.place($Kicker, card_x + pad_x, y, inner_w, kicker_h)
		y += kicker_h + gap_k_h
		UiStyle.place($Heading, card_x + pad_x, y, inner_w, heading_h)
		y += heading_h + gap_h_m
		UiStyle.place($Message, card_x + pad_x, y, inner_w, msg_h)
		y += msg_h + gap_m_b
		if $Cancel.visible:
			var btn_gap := 16.0
			var cancel_w := 196.0
			var confirm_w := inner_w - cancel_w - btn_gap
			UiStyle.place($Cancel, card_x + pad_x, y, cancel_w, btn_h)
			UiStyle.place($Confirm, card_x + pad_x + cancel_w + btn_gap, y, confirm_w, btn_h)
		else:
			var single_w := 440.0
			UiStyle.place($Confirm, card_x + (card_w - single_w) * 0.5, y, single_w, btn_h)
		$Cancel.add_theme_font_size_override("font_size", 26)
		$Confirm.add_theme_font_size_override("font_size", 26 if $Cancel.visible else 28)
		UiStyle.asset_button($Cancel, "cream")
		UiStyle.asset_button($Confirm, "gold")
		return
	var panel_id := "badge.rename" if rename else "title.name" if $Input.visible else "title.error"
	var panel: Texture2D = catalog.texture(panel_id)
	$Card.add_theme_stylebox_override("panel", UiStyle.surface(panel) if panel else UiStyle.panel(UiStyle.CREAM))
	UiStyle.place($Card, 44, 424 if rename else 430, 632, 432 if rename else 419)
	$Message.add_theme_font_size_override("font_size", 22)
	if $Input.visible:
		UiStyle.place($Kicker, 80, 450, 560, 32)
		UiStyle.place($Heading, 80, 482 if rename else 463, 560, 62)
		UiStyle.place($Input, 110, 553, 500, 78)
		UiStyle.place($Message, 94, 634, 532, 74)
		var field: Texture2D = catalog.texture("badge.field" if rename else "title.field")
		if field:
			for state in ["normal", "focus", "read_only"]:
				var box := UiStyle.surface(field)
				box.content_margin_left = 20
				box.content_margin_right = 20
				$Input.add_theme_stylebox_override(state, box)
	else:
		UiStyle.place($Heading, 80, 545, 560, 66)
		UiStyle.place($Message, 94, 611, 532, 75)
	if rename:
		UiStyle.place($Cancel, 119, 717, 226, 91)
		UiStyle.place($Confirm, 375, 717, 226, 91)
		if UiStyle.image_button($Cancel, catalog, "badge.cancel"):
			$Cancel.text = ""
		if UiStyle.image_button($Confirm, catalog, "badge.save"):
			$Confirm.text = ""
		UiStyle.place($Close, 580, 401, 96, 96)
		if UiStyle.image_button($Close, catalog, "badge.close", true, Vector2(14, 12.5)):
			$Close.text = ""
	else:
		var use_recheck := kind in ["update", "release"]
		if use_recheck:
			UiStyle.place($Confirm, 167, 699, 386, 97)
		else:
			UiStyle.place($Confirm, 130, 710 if $Input.visible else 699, 460, 97)
		var slot := "title.confirm" if $Input.visible else ("result.btn_recheck" if use_recheck else "title.retry")
		if UiStyle.image_button($Confirm, catalog, slot):
			$Confirm.text = ""


func _submit() -> void:
	if busy or not visible:
		return
	if $Input.visible:
		if not ime_ended.is_empty():
			_commit_ime_ended("")
		if not OS.has_feature("headless") and DisplayServer.has_feature(DisplayServer.FEATURE_IME):
			var live_ime := DisplayServer.ime_get_text()
			if not live_ime.is_empty():
				ime_prev = live_ime
		if not ime_prev.is_empty():
			_queue_ime_commit(ime_prev, _snapshot_insert_pos())
			ime_prev = ""
		if $Input.has_method("apply_ime") and $Input.has_method("has_ime_text") and $Input.call("has_ime_text"):
			$Input.call("apply_ime")
		_flush_ime_pending()
		if $Input.has_method("unedit"):
			$Input.call("unedit")
	busy = true
	$Confirm.disabled = true
	$Input.editable = false
	confirmed.emit($Input.text)
	if busy or not visible:
		AppState.play_sfx("S04")


func set_nickname(value: String) -> void:
	_reset_ime_guard()
	$Input.text = value
	$Input.caret_column = value.length()
	_count(value)


func _count(value: String) -> void:
	if kind == "rename":
		$Kicker.text = "사원증   /   %d/8자" % value.length()


func reject(message: String) -> void:
	AppState.play_sfx("S18")
	$Message.text = message
	$Message.modulate = Color("fd6140")
	if not $Confirm.get_theme_stylebox("normal") is StyleBoxTexture:
		$Confirm.text = "다시 시도"
	$Confirm.disabled = false
	$Input.editable = true
	busy = false
	call_deferred("_begin_edit")


func close() -> void:
	kind = ""
	_reset_ime_guard()
	hide()
	$Input.clear()
