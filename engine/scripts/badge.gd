extends "res://ui/page.gd"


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
	$Edit.tooltip_text = "이름 변경"
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var edit := StyleBoxEmpty.new()
		edit.content_margin_right = 50
		$Edit.add_theme_stylebox_override(state, edit)
		var link := StyleBoxEmpty.new()
		link.content_margin_right = 28
		link.content_margin_top = 140
		$Enlarge.add_theme_stylebox_override(state, link)
	if Style.image_button($Help, catalog, "badge.help", true, Vector2(24, 22.5)):
		$Help.text = ""
	# The pencil and help have distinct hit areas.
	$Help.tooltip_text = "승급 안내"
	$Help.pressed.connect(_promotion)
	$Edit.pressed.connect(func(): requested.emit("rename"))
	$Enlarge.pressed.connect(_zoom)
	AppState.player_changed.connect(refresh)
	refresh()


func _portrait() -> void:
	var id: String = AppState.player.avatar_asset_id
	Icons.portrait($Photo, catalog, "badge.avatar" if id == "profile.lv1" else id, "badge.ring")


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
	btn.tooltip_text = "닫기"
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


func refresh() -> void:
	var player := AppState.player
	$Edit.text = player.name
	$Edit.add_theme_font_size_override("font_size",22 if player.name.length() > 6 else 30)
	$Rank.text = "Lv.%d %s" % [player.level,player.rank]
	$Health.text = "%d%%" % player.health_pct
	$Battery.value = player.health_pct
	Style.gauge($Battery, catalog, "badge", player.health_pct)
	$Photo.queue_redraw()
	$Rank.add_theme_font_size_override("font_size", 17 if player.level == 4 else 19)


func _promotion() -> void:
	var level: int = AppState.player.level
	var next: String = "최고 직급" if level == 6 else Data.RANKS[level]
	offer("직급 안내","%s → %s\n승급 조건  ·  미정\n해금 내용  ·  미정" % [Data.RANKS[level-1],next],{"닫기":Callable()})
	var card := _detail_panel("badge.guide", Rect2(133, 374, 532, 256))
	var title: Label = card.get_node("Title")
	title.add_theme_font_size_override("font_size", 25)
	Style.place(title, 20, 4, 492, 59)
	var body: Label = card.get_node("Body")
	body.add_theme_font_size_override("font_size", 21)
	body.add_theme_constant_override("line_spacing", 13)
	Style.place(body, 8, 65, 516, 164)
