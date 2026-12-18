extends "res://ui/page.gd"

var picker_pending := ""
var picker_preview: Control
var picker_caption: Label
var picker_error: Label
var picker_apply: Button
var picker_buttons := {}


func build() -> void:
	$Backdrop.color = catalog.dim("badge.dim")
	var panel: Texture2D = catalog.texture("badge.panel")
	if panel:
		$Card.add_theme_stylebox_override("panel", Style.surface(panel))
	for label in [$Employee, $Rank]:
		var base: Texture2D = catalog.texture("badge.empno" if label == $Employee else "badge.rank")
		if base:
			label.add_theme_stylebox_override("normal", Style.surface(base))
	_close_button($Close)
	$Photo.draw.connect(_portrait)
	$Qr.draw.connect(_qr)
	$Edit/Pencil.draw.connect(func(): Style.picture($Edit/Pencil, catalog.texture("badge.pencil")))
	$PickPhoto.pressed.connect(func():
		AppState.play_sfx("S03")
		_open_photo_picker())
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var edit := StyleBoxEmpty.new()
		edit.content_margin_right = 54
		$Edit.add_theme_stylebox_override(state, edit)
		$PickPhoto.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		var link := StyleBoxEmpty.new()
		link.content_margin_right = 28
		link.content_margin_top = 140
		$Enlarge.add_theme_stylebox_override(state, link)
	$PickPhoto.text = ""
	if Style.image_button($Help, catalog, "badge.help", true, Vector2(12, 20)):
		$Help.text = ""
	# The pencil and help have distinct hit areas.
	$Help.pressed.connect(func():
		AppState.play_sfx("S03")
		_promotion())
	$Edit.pressed.connect(func():
		AppState.play_sfx("S03")
		requested.emit("rename"))
	$Enlarge.pressed.connect(func():
		AppState.play_sfx("S03")
		_zoom())
	AppState.player_changed.connect(refresh)
	refresh()


func _portrait() -> void:
	var photo_id: String = AppState.player.get("photo_id", "1A")
	Icons.photo_preview($Photo, catalog, photo_id, "badge.ring", true)
	var lens: Texture2D = catalog.texture("badge.magnifier")
	if lens:
		$Photo.draw_texture_rect(lens, Rect2(102, 100, 44, 47), false)


func _qr() -> void:
	Style.picture($Qr, catalog.texture("badge.qr_frame"))
	var qr: Texture2D = catalog.texture("badge.qr")
	if qr:
		$Qr.draw_texture_rect(qr, Rect2(13, 12, 106, 106), false)
	else:
		Art.render($Qr, "qr")
	var lens: Texture2D = catalog.texture("badge.magnifier")
	if lens:
		$Qr.draw_texture_rect(lens, Rect2(94, 92, 44, 47), false)


func _close_button(btn: Button) -> void:
	if Style.image_button(btn, catalog, "badge.close", true, Vector2(14, 12.5)):
		btn.text = ""


func freeze_input(locked: bool) -> void:
	super.freeze_input(locked)
	$Close.visible = not locked


func _detail_panel(id: String, bounds: Rect2) -> Panel:
	var card: Panel = popup.get_node("Card")
	Style.place(card, bounds.position.x - popup.position.x, bounds.position.y - popup.position.y,
			bounds.size.x, bounds.size.y)
	popup.color = catalog.dim("badge.dim")
	var base: Texture2D = catalog.texture(id)
	if base:
		card.add_theme_stylebox_override("panel", Style.surface(base))
	var close: Button = card.get_node("Option0")
	_close_button(close)
	Style.place(close, bounds.size.x - 79, -19, 96, 96)
	return card


func _zoom() -> void:
	offer("다운로드 QR · 샘플", "주소 확정 후 제공됩니다.", {"닫기": Callable()})
	var card := _detail_panel("badge.zoom", Rect2(70, 339, 580, 601))
	Style.place(card.get_node("Title"), 50, 29, 480, 58)
	Style.place(card.get_node("Body"), 30, 512, 520, 54)
	var box := Rect2(87, 96, 406, 406)
	var qr: Texture2D = catalog.texture("badge.qr")
	if qr:
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.texture = qr
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		put(card, icon, "Icon", box)
	else:
		illustration(card, box, "qr")


func _open_photo_picker() -> void:
	dismiss()
	freeze_input(true)
	var player := AppState.player
	var level: int = player.level
	var saved: String = player.get("photo_id", "1A")
	picker_pending = saved
	picker_buttons = {}
	popup = ColorRect.new()
	popup.color = catalog.dim("badge.dim")
	popup.mouse_behavior_recursive = MOUSE_BEHAVIOR_ENABLED
	popup.focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	put(self, popup, "Options", Rect2(-1200, -1400, 3120, 4080))
	var unlocked_ids: Array[String] = ["1A"]
	for lv in range(2, level + 1):
		for variant: String in Data.PHOTO_VARIANTS:
			unlocked_ids.append("%d%s" % [lv, variant])
	var rows := ceili(float(unlocked_ids.size()) / 3.0)
	var grid_h := mini(rows * 150 + 12, 392)
	var card_h := 290 + grid_h + 168
	var card := Panel.new()
	paint(card, PAPER)
	put(popup, card, "Card", Rect2(1245, 2040 - card_h * 0.5, 630, card_h))
	caption(card, "Title", Rect2(20, 22, 590, 54), "증명사진 고르기", 30)
	var note := caption(card, "Note", Rect2(28, 74, 574, 58),
			"현재 레벨까지 해금된 사진을 선택해 주세요.\n승급해도 기존 사진은 유지됩니다.", 18, TEAL)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close_btn := action(card, "Option0", Rect2(551, -19, 96, 96), "×", dismiss, INK, 36)
	_close_button(close_btn)

	picker_preview = Control.new()
	picker_preview.mouse_filter = MOUSE_FILTER_IGNORE
	put(card, picker_preview, "Preview", Rect2(263, 140, 104, 104))
	picker_preview.draw.connect(func():
		Icons.photo_preview(picker_preview, catalog, picker_pending, "badge.ring", true))
	picker_caption = caption(card, "PreviewCaption", Rect2(30, 248, 570, 34), "", 20, INK)

	var scroll := ScrollContainer.new()
	scroll.name = "GridScroll"
	put(card, scroll, "GridScroll", Rect2(32, 290, 566, grid_h))
	var content := Control.new()
	content.name = "GridContent"
	content.custom_minimum_size = Vector2(548, rows * 150 + 12)
	scroll.add_child(content)

	for idx in range(unlocked_ids.size()):
		var photo_id: String = unlocked_ids[idx]
		var col := idx % 3
		@warning_ignore("integer_division")
		var row := idx / 3
		var x := 188 if unlocked_ids.size() == 1 else col * 184 + 4
		var y := row * 150 + 6
		var btn := action(content, "Photo_" + photo_id, Rect2(x, y, 172, 138), "", _pick_photo.bind(photo_id), PAPER, 18)
		var thumb := Control.new()
		thumb.mouse_filter = MOUSE_FILTER_IGNORE
		put(btn, thumb, "Thumb", Rect2(44, 10, 84, 84))
		thumb.draw.connect(Icons.photo_preview.bind(thumb, catalog, photo_id, "badge.ring", false))
		caption(btn, "Tag", Rect2(4, 96, 164, 34), photo_id, 18, INK)
		var check_lbl := caption(btn, "Check", Rect2(130, 6, 34, 34), "✓", 22, Color.WHITE)
		check_lbl.add_theme_stylebox_override("normal", Style.panel(TEAL, 17, 0))
		check_lbl.visible = photo_id == saved
		picker_buttons[photo_id] = btn

	var bottom_y := 290 + grid_h
	picker_error = caption(card, "Error", Rect2(32, bottom_y + 6, 566, 38), "", 18, Color("b73827"))
	var cancel_btn := action(card, "Cancel", Rect2(64, bottom_y + 52, 226, 91), "취소", dismiss, PAPER, 26)
	if Style.image_button(cancel_btn, catalog, "badge.cancel"):
		cancel_btn.text = ""
	picker_apply = action(card, "Apply", Rect2(340, bottom_y + 52, 226, 91), "적용", _apply_photo, GOLD, 26)
	if Style.image_button(picker_apply, catalog, "badge.save"):
		picker_apply.text = ""
	_refresh_picker()


func _pick_photo(photo_id: String) -> void:
	if not Rules.valid_photo(photo_id, AppState.player.level):
		return
	picker_pending = photo_id
	picker_error.text = ""
	_refresh_picker()


func dismiss() -> void:
	picker_preview = null
	picker_caption = null
	picker_error = null
	picker_apply = null
	picker_buttons = {}
	super.dismiss()


func _refresh_picker() -> void:
	var saved: String = AppState.player.get("photo_id", "1A")
	if picker_preview:
		picker_preview.queue_redraw()
	if picker_caption:
		picker_caption.text = "미리보기 %s%s" % [picker_pending, "  ·  현재 사진" if picker_pending == saved else ""]
	if picker_apply:
		picker_apply.disabled = not Rules.valid_photo(picker_pending, AppState.player.level)
	for id in picker_buttons:
		var btn: Button = picker_buttons[id]
		var selected: bool = id == picker_pending
		var style := Style.panel(Color("d6f5ec") if selected else PAPER, 14, 5 if selected else 3, 2)
		style.border_color = TEAL if selected else Color("b9ab91")
		for state in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(state, style)
		var check_lbl: Label = btn.get_node("Check")
		check_lbl.visible = id == saved


func _apply_photo() -> void:
	if not Rules.valid_photo(picker_pending, AppState.player.level):
		return
	var response: Dictionary = api.select_photo(picker_pending)
	if response.has("error"):
		AppState.play_sfx("S18")
		picker_error.text = "사진을 저장하지 못했어요. 다시 적용해 주세요."
		return
	AppState.apply_player(response.player)
	dismiss()


func refresh() -> void:
	var player := AppState.player
	$Edit.text = player.name
	var name_len: int = player.name.length()
	$Edit.add_theme_font_size_override("font_size", 31 if name_len > 6 else (36 if name_len > 5 else 45))
	$Rank.text = "Lv.%d %s" % [player.level,player.rank]
	$Health.text = "%d%%" % player.health_pct
	$Battery.value = player.health_pct
	Style.gauge($Battery, catalog, "badge", player.health_pct)
	$Photo.queue_redraw()
	$Rank.add_theme_font_size_override("font_size", 17 if player.level == 4 else 18)


func _promotion() -> void:
	var level: int = AppState.player.level
	var body_text: String
	if level >= 6:
		body_text = "%s · 최고 직급\n누적 실적 계속 기록\n랭킹에서 기록을 이어가세요" % Data.RANKS[5]
	else:
		var next_info: Dictionary = Data.PROMOTIONS[level]
		var cond := "누적 %s개 (시험값)" % _comma(next_info.target)
		if next_info.has("extra"):
			cond = "누적 %s개 + C구역 60개 초과" % _comma(next_info.target)
		body_text = "%s → %s\n승급 · %s\n해금 · %s" % [Data.RANKS[level - 1], Data.RANKS[level], cond, next_info.unlock]
	offer("직급 안내", body_text, {"닫기": Callable()})
	var card := _detail_panel("badge.guide", Rect2(133, 374, 532, 256))
	var title: Label = card.get_node("Title")
	title.add_theme_font_size_override("font_size", 25)
	Style.place(title, 20, 4, 492, 59)
	var body: Label = card.get_node("Body")
	body.add_theme_font_size_override("font_size", 19)
	body.add_theme_constant_override("line_spacing", 11)
	Style.place(body, 14, 65, 504, 166)


func _comma(value: int) -> String:
	return Rules.won(value).trim_prefix("₩")
