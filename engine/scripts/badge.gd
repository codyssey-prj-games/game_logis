extends "res://ui/page.gd"

const Dto := preload("res://scripts/api_dto.gd")
var picker_pending := ""
var picker_preview: Control
var picker_caption: Label
var picker_error: Label
var picker_apply: Button
var picker_thumbs := {}
var _badge_data: Dictionary = {}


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
		AppState.play_sfx("S05")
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
		AppState.play_sfx("S05")
		_promotion())
	# 무음 규칙: 사원증 이름 수정 연필 아이콘은 클릭음 없음 (키보드/모달이 피드백).
	$Edit.pressed.connect(func(): requested.emit("rename"))
	$Enlarge.pressed.connect(func():
		AppState.play_sfx("S05")
		_zoom())
	AppState.player_changed.connect(refresh)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_responsive_layout()
	refresh()
	if api and api.is_remote():
		_load_remote_badge()


func _load_remote_badge() -> void:
	var data: Dictionary = await api.fetch_badge_async()
	if not is_inside_tree() or data.has("error"):
		return
	_badge_data = data
	if data.has("player") and data.player is Dictionary:
		AppState.apply_player(data.player)
	refresh()


func _on_viewport_resized() -> void:
	if not is_inside_tree():
		return
	_apply_responsive_layout()
	refresh()


func _apply_responsive_layout() -> void:
	var big := _is_tall_phone()
	var nodes := [$Card, $Close, $Photo, $PickPhoto, $Employee, $Edit, $Rank, $Help, $Battery, $Health, $Qr, $Enlarge]
	for n: Control in nodes:
		if not n.has_meta("orig_pos"):
			n.set_meta("orig_pos", n.position)
			n.set_meta("orig_size", n.size)
	var center := Vector2(360.0, 588.0)
	var k := 1.035 if big else 1.0
	var dy := 36.0 if big else 0.0
	for n: Control in nodes:
		var op: Vector2 = n.get_meta("orig_pos")
		var os: Vector2 = n.get_meta("orig_size")
		n.position = center + (op - center) * k + Vector2(0.0, dy)
		n.size = os * k
	$Edit/Pencil.position = Vector2(236.0, 15.0) * k
	$Edit/Pencil.size = Vector2(48.0, 48.0) * k
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var link := StyleBoxEmpty.new()
		link.content_margin_right = 28.0 * k
		link.content_margin_top = 140.0 * k
		$Enlarge.add_theme_stylebox_override(state, link)
	$Employee.add_theme_font_size_override("font_size", 20 if big else 18)
	$Enlarge.add_theme_font_size_override("font_size", 20 if big else 18)
	$Health.add_theme_font_size_override("font_size", 29 if big else 25)
	$Photo.queue_redraw()
	$Qr.queue_redraw()


func _portrait() -> void:
	var photo_id: String = AppState.player.get("photo_id", "1A")
	Icons.photo_preview($Photo, catalog, photo_id, "badge.ring", true)
	var lens: Texture2D = catalog.texture("badge.photo_picker_default")
	if not lens:
		lens = catalog.texture("badge.magnifier")
	if lens:
		var s: Vector2 = Vector2($Photo.size) / Vector2(144.0, 144.0)
		$Photo.draw_texture_rect(lens, Rect2(100.0 * s.x, 98.0 * s.y, 46.0 * s.x, 46.0 * s.y), false)


func _qr() -> void:
	Style.picture($Qr, catalog.texture("badge.qr_frame"))
	var s: Vector2 = Vector2($Qr.size) / Vector2(132.0, 136.0)
	var qr: Texture2D = catalog.texture("badge.qr")
	if qr:
		$Qr.draw_texture_rect(qr, Rect2(13.0 * s.x, 12.0 * s.y, 106.0 * s.x, 106.0 * s.y), false)
	else:
		Art.render($Qr, "qr")
	var lens: Texture2D = catalog.texture("badge.magnifier")
	if lens:
		$Qr.draw_texture_rect(lens, Rect2(94.0 * s.x, 92.0 * s.y, 44.0 * s.x, 47.0 * s.y), false)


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


func _is_tall_phone() -> bool:
	var canvas := stage_canvas()
	return (canvas.size.x / maxf(1.0, canvas.size.y)) < 0.52


func _draw_vertical_3slice(ctrl: Control, tex: Texture2D, top_src: float, bot_src: float) -> void:
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var w := float(ctrl.size.x)
	var h := float(ctrl.size.y)
	if tw <= 0.0 or th <= 0.0 or w <= 0.0 or h <= 0.0:
		return
	var s := w / tw
	var top_dst := top_src * s
	var bot_dst := bot_src * s
	if top_dst + bot_dst >= h - 2.0:
		ctrl.draw_texture_rect(tex, Rect2(0.0, 0.0, w, h), false)
		return
	var mid_src := th - top_src - bot_src
	var mid_dst := h - top_dst - bot_dst
	ctrl.draw_texture_rect_region(tex, Rect2(0.0, 0.0, w, top_dst), Rect2(0.0, 0.0, tw, top_src))
	ctrl.draw_texture_rect_region(tex, Rect2(0.0, top_dst, w, mid_dst), Rect2(0.0, top_src, tw, mid_src))
	ctrl.draw_texture_rect_region(tex, Rect2(0.0, top_dst + mid_dst, w, bot_dst), Rect2(0.0, th - bot_src, tw, bot_src))


func _draw_horizontal_3slice(ctrl: Control, tex: Texture2D, cap_src: float) -> void:
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var w := float(ctrl.size.x)
	var h := float(ctrl.size.y)
	if tw <= 0.0 or th <= 0.0 or w <= 0.0 or h <= 0.0:
		return
	var cap_dst := minf(cap_src * (h / th), w * 0.45)
	var mid_src := maxf(2.0, tw - cap_src * 2.0)
	ctrl.draw_texture_rect_region(tex, Rect2(0.0, 0.0, cap_dst, h), Rect2(0.0, 0.0, cap_src, th))
	ctrl.draw_texture_rect_region(tex, Rect2(cap_dst, 0.0, maxf(0.0, w - cap_dst * 2.0), h), Rect2(cap_src, 0.0, mid_src, th))
	ctrl.draw_texture_rect_region(tex, Rect2(w - cap_dst, 0.0, cap_dst, h), Rect2(tw - cap_src, 0.0, cap_src, th))


func _open_photo_picker() -> void:
	dismiss()
	freeze_input(true)
	var player := AppState.player
	var level: int = clampi(player.level, 1, 6)
	var saved: String = player.get("photo_id", "1A")
	picker_pending = saved
	picker_thumbs = {}
	var big := _is_tall_phone()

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
	var card_w := 684.0 if big else 630.0
	var card_h := 960.0 if big else 764.0
	var picker_tex: Texture2D = catalog.texture("badge.picker_panel")
	if picker_tex:
		if big:
			card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			card.draw.connect(_draw_vertical_3slice.bind(card, picker_tex, 180.0, 260.0))
		else:
			card.add_theme_stylebox_override("panel", Style.surface(picker_tex))
	else:
		paint(card, PAPER)
	put(popup, card, "Card", Rect2(1560.0 - card_w * 0.5, 2040.0 - card_h * 0.5, card_w, card_h))
	if not picker_tex:
		caption(card, "Title", Rect2(20, 16, card_w - 40.0, 48), "증명사진 고르기", 34 if big else 28)

	var close_sz := 104.0 if big else 96.0
	var close_btn := action(card, "Option0", Rect2(card_w - close_sz + 16.0 if big else 548.0, 2.0, close_sz, close_sz), "×", dismiss, INK, 36, "S03")
	_close_button(close_btn)

	var prev_sz := 156.0 if big else 112.0
	var prev_y := 92.0 if big else 86.0
	picker_preview = Control.new()
	picker_preview.mouse_filter = MOUSE_FILTER_IGNORE
	put(card, picker_preview, "Preview", Rect2((card_w - prev_sz) * 0.5, prev_y, prev_sz, prev_sz))
	picker_preview.draw.connect(func():
		Icons.photo_preview(picker_preview, catalog, picker_pending, "badge.ring", true))
	picker_caption = caption(card, "PreviewCaption",
			Rect2(34.0 if big else 36.0, 254.0 if big else 202.0, card_w - (68.0 if big else 72.0), 40.0 if big else 32.0),
			"", 28 if big else 20, INK)

	var scroll := ScrollContainer.new()
	scroll.name = "GridScroll"
	var scroll_x := 34.0 if big else 36.0
	var scroll_y := 302.0 if big else 240.0
	var scroll_w := card_w - scroll_x * 2.0
	var scroll_h := 496.0 if big else 372.0
	put(card, scroll, "GridScroll", Rect2(scroll_x, scroll_y, scroll_w, scroll_h))
	var content := Control.new()
	content.name = "GridContent"
	var row_stride := 274 if big else 218
	content.custom_minimum_size = Vector2(scroll_w - 18.0, 6 * row_stride + 16)
	scroll.add_child(content)

	var pill_tex: Texture2D = catalog.texture("badge.lv_pill")
	var pill_w := 348.0 if big else 260.0
	var pill_h := 54.0 if big else 38.0
	var slot_w := 192.0 if big else 160.0
	var slot_h := 206.0 if big else 164.0
	var slot_step := 198.0 if big else 176.0
	var slot_x0 := 4.0 if big else 14.0
	var thumb_sz := 164.0 if big else 134.0
	for lv in range(1, 7):
		var locked_lv: bool = lv > level
		var base_y := (lv - 1) * row_stride + 4
		if pill_tex:
			var pill_bg := Panel.new()
			pill_bg.mouse_filter = MOUSE_FILTER_IGNORE
			pill_bg.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			pill_bg.draw.connect(_draw_horizontal_3slice.bind(pill_bg, pill_tex, 32.0))
			if locked_lv:
				pill_bg.modulate = Color(1, 1, 1, 0.55)
			put(content, pill_bg, "LevelBg_%d" % lv, Rect2(8.0, base_y, pill_w, pill_h))
			var lv_lbl := caption(pill_bg, "Level_%d" % lv, Rect2(14.0, 0.0, pill_w - 28.0, pill_h - 4.0),
					"Lv.%d %s" % [lv, Data.RANKS[lv - 1]], 24 if big else 18, Color.WHITE)
			lv_lbl.clip_text = false
		else:
			var lv_lbl := caption(content, "Level_%d" % lv, Rect2(8.0, base_y, pill_w, pill_h),
					"Lv.%d %s" % [lv, Data.RANKS[lv - 1]], 24 if big else 18, Color.WHITE)
			lv_lbl.add_theme_stylebox_override("normal", Style.panel(TEAL, 18, 3))
			if locked_lv:
				lv_lbl.modulate = Color(1, 1, 1, 0.55)
		for v_idx in range(3):
			var photo_id := "%d%s" % [lv, Data.PHOTO_VARIANTS[v_idx]]
			var x := slot_x0 + v_idx * slot_step
			var y := base_y + pill_h + (8.0 if big else 6.0)
			var btn := action(content, "Photo_" + photo_id, Rect2(x, y, slot_w, slot_h), "",
					_pick_photo.bind(photo_id), PAPER, 18, "")
			for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
				btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
			btn.disabled = locked_lv
			var thumb := Control.new()
			thumb.mouse_filter = MOUSE_FILTER_IGNORE
			put(btn, thumb, "Thumb", Rect2((slot_w - thumb_sz) * 0.5, 0.0, thumb_sz, thumb_sz))
			if locked_lv:
				thumb.modulate = Color(1, 1, 1, 0.36)
			thumb.draw.connect(_draw_picker_slot.bind(thumb, photo_id))
			var slot_text := "%s · Lv.%d 잠금" % [photo_id, lv] if locked_lv else photo_id
			var lbl_sz := (20 if locked_lv else 24) if big else 18
			caption(btn, "Label", Rect2(0.0, thumb_sz + (4.0 if big else 2.0), slot_w, 34.0 if big else 26.0), slot_text,
					lbl_sz, Color("7d7265") if locked_lv else INK)
			picker_thumbs[photo_id] = thumb

	picker_error = caption(card, "Error",
			Rect2(scroll_x, 800.0 if big else 616.0, scroll_w, 30.0 if big else 28.0), "", 21 if big else 18, Color("b73827"))
	var btn_w := 276.0 if big else 226.0
	var btn_h := 111.0 if big else 91.0
	var btn_gap := 36.0 if big else 50.0
	var btn_x0 := (card_w - (btn_w * 2.0 + btn_gap)) * 0.5
	var btn_y := 832.0 if big else 650.0
	var cancel_btn := action(card, "Cancel", Rect2(btn_x0, btn_y, btn_w, btn_h), "취소", dismiss, PAPER, 30 if big else 26, "S03")
	if Style.image_button(cancel_btn, catalog, "badge.cancel"):
		cancel_btn.text = ""
	picker_apply = action(card, "Apply", Rect2(btn_x0 + btn_w + btn_gap, btn_y, btn_w, btn_h), "적용", _apply_photo, GOLD, 30 if big else 26, "")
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
	AppState.play_sfx("S05")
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
	if busy or not Rules.valid_photo(picker_pending, AppState.player.level):
		return
	busy = true
	if is_instance_valid(picker_apply):
		picker_apply.disabled = true
	var response: Dictionary = await api.select_photo_async(picker_pending)
	if not is_inside_tree():
		return
	busy = false
	if response.has("error"):
		AppState.play_sfx("S18")
		if is_instance_valid(picker_apply):
			picker_apply.disabled = false
		if is_instance_valid(picker_error):
			picker_error.text = str(response.get("message", "사진을 저장하지 못했어요. 다시 적용해 주세요.")) if api and api.is_remote() else "사진을 저장하지 못했어요. 다시 적용해 주세요."
		return
	AppState.play_sfx("S04")
	AppState.apply_player(response.player)
	dismiss()


func refresh() -> void:
	var player := AppState.player
	var big := _is_tall_phone()
	var emp_no := str(player.get("employee_no", ""))
	$Employee.text = emp_no if not emp_no.is_empty() else "사번 미정"
	$Edit.text = player.name
	var name_len: int = player.name.length()
	$Edit.add_theme_font_size_override("font_size", (33 if name_len > 6 else (38 if name_len > 5 else 47)) if big else (31 if name_len > 6 else (36 if name_len > 5 else 45)))
	$Rank.text = "Lv.%d %s" % [player.level,player.rank]
	$Health.text = "%d%%" % player.health_pct
	$Battery.value = player.health_pct
	Style.gauge($Battery, catalog, "badge", player.health_pct)
	$Photo.queue_redraw()
	$Rank.add_theme_font_size_override("font_size", (19 if player.level == 4 else 21) if big else 18)


func _promotion() -> void:
	var level: int = AppState.player.level
	var body_text: String
	if level >= 6:
		body_text = "%s · 최고 직급\n누적 실적 계속 기록\n랭킹에서 기록을 이어가세요" % Data.RANKS[5]
	else:
		var next_info: Dictionary = Data.PROMOTIONS[level]
		var srv_promo: Dictionary = _badge_data.get("promotion", {}) if _badge_data.get("promotion") is Dictionary else {}
		var cond := "누적 %s개" % _comma(next_info.target)
		if srv_promo.has("remaining_delivered"):
			cond = "앞으로 %s개 (누적 %s개)" % [_comma(int(srv_promo.remaining_delivered)), _comma(next_info.target)]
		if next_info.has("extra"):
			cond = "누적 %s개 + 통합 110개(오분류 ≤5)" % _comma(next_info.target)
		var unlock_txt := str(srv_promo.get("unlock_text", next_info.unlock)) if not str(srv_promo.get("unlock_text", "")).is_empty() else str(next_info.unlock)
		body_text = "%s → %s\n승급 · %s\n해금 · %s" % [Data.RANKS[level - 1], Data.RANKS[level], cond, unlock_txt]
	offer("직급 안내", body_text, {"닫기": Callable()})
	var big := _is_tall_phone()
	var card_w := 602.0 if big else 564.0
	var card_h := 290.0 if big else 271.0
	var card := _detail_panel("badge.guide", Rect2((720.0 - card_w) * 0.5, (1280.0 - card_h) * 0.5, card_w, card_h))
	var close_sz := 92.0 if big else 86.0
	Style.place(card.get_node("Option0"), card_w - close_sz + 18.0, -18.0, close_sz, close_sz)
	var title: Label = card.get_node("Title")
	var hdr_h := floorf(card_h * 0.242)
	title.add_theme_font_size_override("font_size", 37 if big else 34)
	Style.place(title, 22.0, 4.0, card_w - 44.0, hdr_h - 4.0)
	var body: Label = card.get_node("Body")
	var body_w := card_w - 32.0
	var body_sz := 29 if big else 26
	var font: Font = body.get_theme_default_font()
	var lines := body_text.split("\n")
	while body_sz > 20:
		var fits := true
		for ln: String in lines:
			if font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, body_sz).x > body_w - 14.0:
				fits = false
				break
		if fits:
			break
		body_sz -= 1
	body.add_theme_font_size_override("font_size", body_sz)
	body.add_theme_constant_override("line_spacing", 10)
	body.autowrap_mode = TextServer.AUTOWRAP_OFF
	Style.place(body, 16.0, hdr_h + 6.0, body_w, card_h - hdr_h - 24.0)


func _comma(value: int) -> String:
	return Rules.won(value).trim_prefix("₩")
