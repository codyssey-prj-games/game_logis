extends "res://ui/page.gd"

var picker_pending := ""
var picker_preview: Control
var picker_caption: Label
var picker_error: Label
var picker_apply: Button
var picker_thumbs := {}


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
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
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
	$Help.pressed.connect(func():
		AppState.play_sfx("S03")
		_promotion())
	# 무음 규칙: 사원증 이름 수정 연필 아이콘은 클릭음 없음 (키보드/모달이 피드백).
	$Edit.pressed.connect(func(): requested.emit("rename"))
	$Enlarge.pressed.connect(func():
		AppState.play_sfx("S03")
		_zoom())
	AppState.player_changed.connect(refresh)
	refresh()


func _portrait() -> void:
	var photo_id: String = AppState.player.get("photo_id", "1A")
	Icons.photo_preview($Photo, catalog, photo_id, "badge.ring", true)
	var lens: Texture2D = catalog.texture("badge.photo_picker_default")
	if not lens:
		lens = catalog.texture("badge.magnifier")
	if lens:
		$Photo.draw_texture_rect(lens, Rect2(100, 98, 46, 46), false)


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
	var level: int = clampi(player.level, 1, 6)
	var saved: String = player.get("photo_id", "1A")
	picker_pending = saved
	picker_thumbs = {}

	popup = ColorRect.new()
	popup.color = catalog.dim("badge.dim")
	popup.mouse_behavior_recursive = MOUSE_BEHAVIOR_ENABLED
	popup.focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	# 무음 규칙: 모달 바깥 어두운 배경 탭 닫기는 무음.
	popup.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			popup.accept_event()
			dismiss())
	put(self, popup, "Options", Rect2(-1200, -1400, 3120, 4080))

	var card := Panel.new()
	var picker_tex: Texture2D = catalog.texture("badge.picker_panel")
	if picker_tex:
		card.add_theme_stylebox_override("panel", Style.surface(picker_tex))
	else:
		paint(card, PAPER)
	var card_w := 630.0
	var card_h := 764.0
	put(popup, card, "Card", Rect2(1245, 2040 - card_h * 0.5, card_w, card_h))
	if not picker_tex:
		caption(card, "Title", Rect2(20, 16, 590, 48), "증명사진 고르기", 28)

	var close_btn := action(card, "Option0", Rect2(548, 2, 96, 96), "×", dismiss, INK, 36, "S05")
	_close_button(close_btn)

	picker_preview = Control.new()
	picker_preview.mouse_filter = MOUSE_FILTER_IGNORE
	put(card, picker_preview, "Preview", Rect2(259, 86, 112, 112))
	picker_preview.draw.connect(func():
		Icons.photo_preview(picker_preview, catalog, picker_pending, "badge.ring", true))
	picker_caption = caption(card, "PreviewCaption", Rect2(36, 202, 558, 32), "", 20, INK)

	var scroll := ScrollContainer.new()
	scroll.name = "GridScroll"
	put(card, scroll, "GridScroll", Rect2(36, 240, 558, 372))
	var content := Control.new()
	content.name = "GridContent"
	var row_stride := 218
	content.custom_minimum_size = Vector2(540, 6 * row_stride + 16)
	scroll.add_child(content)

	var pill_tex: Texture2D = catalog.texture("badge.lv_pill")
	for lv in range(1, 7):
		var locked_lv: bool = lv > level
		var base_y := (lv - 1) * row_stride + 4
		var lv_lbl := caption(content, "Level_%d" % lv, Rect2(8, base_y, 260, 38),
				"Lv.%d %s" % [lv, Data.RANKS[lv - 1]], 16, Color.WHITE)
		if pill_tex:
			lv_lbl.add_theme_stylebox_override("normal", Style.surface(pill_tex))
		else:
			lv_lbl.add_theme_stylebox_override("normal", Style.panel(TEAL, 18, 3))
		if locked_lv:
			lv_lbl.modulate = Color(1, 1, 1, 0.55)
		for v_idx in range(3):
			var photo_id := "%d%s" % [lv, Data.PHOTO_VARIANTS[v_idx]]
			var x := 14 + v_idx * 176
			var y := base_y + 44
			var btn := action(content, "Photo_" + photo_id, Rect2(x, y, 160, 164), "",
					_pick_photo.bind(photo_id), PAPER, 18, "")
			for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
				btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
			btn.disabled = locked_lv
			var thumb := Control.new()
			thumb.mouse_filter = MOUSE_FILTER_IGNORE
			put(btn, thumb, "Thumb", Rect2(13, 0, 134, 134))
			if locked_lv:
				thumb.modulate = Color(1, 1, 1, 0.36)
			thumb.draw.connect(_draw_picker_slot.bind(thumb, photo_id))
			var slot_text := "%s · Lv.%d 잠금" % [photo_id, lv] if locked_lv else photo_id
			caption(btn, "Label", Rect2(0, 136, 160, 26), slot_text,
					15 if locked_lv else 17, Color("7d7265") if locked_lv else INK)
			picker_thumbs[photo_id] = thumb

	picker_error = caption(card, "Error", Rect2(36, 616, 558, 28), "", 17, Color("b73827"))
	var cancel_btn := action(card, "Cancel", Rect2(64, 650, 226, 91), "취소", dismiss, PAPER, 26, "S05")
	if Style.image_button(cancel_btn, catalog, "badge.cancel"):
		cancel_btn.text = ""
	picker_apply = action(card, "Apply", Rect2(340, 650, 226, 91), "적용", _apply_photo, GOLD, 26, "")
	if Style.image_button(picker_apply, catalog, "badge.apply"):
		picker_apply.text = ""
	elif Style.image_button(picker_apply, catalog, "badge.save"):
		picker_apply.text = ""
	_refresh_picker()


func _draw_picker_slot(thumb: Control, photo_id: String) -> void:
	var selected: bool = photo_id == picker_pending
	var ring_key := "badge.slot_selected" if selected else "badge.slot_default"
	Icons.photo_preview(thumb, catalog, photo_id, ring_key, false)


func _pick_photo(photo_id: String) -> void:
	if not Rules.valid_photo(photo_id, AppState.player.level):
		return
	# 무음 규칙: 이미 선택된 슬롯 재터치는 무음.
	if picker_pending == photo_id:
		return
	AppState.play_sfx("S03")
	picker_pending = photo_id
	picker_error.text = ""
	_refresh_picker()


func dismiss() -> void:
	picker_preview = null
	picker_caption = null
	picker_error = null
	picker_apply = null
	picker_thumbs = {}
	super.dismiss()


func _refresh_picker() -> void:
	var saved: String = AppState.player.get("photo_id", "1A")
	if picker_preview:
		picker_preview.queue_redraw()
	if picker_caption:
		picker_caption.text = "미리보기 %s%s" % [picker_pending, "  ·  현재 사진" if picker_pending == saved else ""]
	if picker_apply:
		picker_apply.disabled = not Rules.valid_photo(picker_pending, AppState.player.level)
	for id: String in picker_thumbs:
		var thumb: Control = picker_thumbs[id]
		thumb.queue_redraw()


func _apply_photo() -> void:
	if not Rules.valid_photo(picker_pending, AppState.player.level):
		return
	var response: Dictionary = api.select_photo(picker_pending)
	if response.has("error"):
		AppState.play_sfx("S18")
		picker_error.text = "사진을 저장하지 못했어요. 다시 적용해 주세요."
		return
	AppState.play_sfx("S04")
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
	var card := _detail_panel("badge.guide", Rect2(94, 512, 532, 256))
	var title: Label = card.get_node("Title")
	title.add_theme_font_size_override("font_size", 25)
	Style.place(title, 20, 4, 492, 59)
	var body: Label = card.get_node("Body")
	body.add_theme_font_size_override("font_size", 19)
	body.add_theme_constant_override("line_spacing", 11)
	Style.place(body, 14, 65, 504, 166)


func _comma(value: int) -> String:
	return Rules.won(value).trim_prefix("₩")
