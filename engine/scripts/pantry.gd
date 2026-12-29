extends "res://ui/page.gd"

const Dto := preload("res://scripts/api_dto.gd")
const FILTERS := [
	{"id": "all", "label": "전체"},
	{"id": "basic", "label": "기본"},
	{"id": "alcohol", "label": "술·안주"},
	{"id": "fun", "label": "병맛"},
]
var stock: Control
var product_cards := {}
var serial := 0
var toast_token := 0
var drop_token := 0
var last_toast := ""
var _filter := "all"
var _filter_bar: Control
var _filter_btns := {}
var _drop_tween: Tween
var _toast_tween: Tween
var _inner_x := 20.0
var _inner_w := 680.0
var _glass_y := 366.0
var _glass_h := 626.0
var _chute_y := 1082.0
var _chute_h := 122.0
var _toast_gap_mid := 1050.0
var _alc_banner_h := 118.0
var _alc_header_chip: Panel
var _card_h := 300.0
var _row_stride := 312.0
var _tall_phone := false
var _wide_tablet := false
var _remote_pantry: Dictionary = {}
var _pantry_req := 0


func build() -> void:
	$BgArt.draw.connect(_draw_bg)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_chrome()
	_build_hud_overlay()
	$Rest.pressed.connect(func():
		AppState.play_sfx("S03")
		_rest_options())
	stock = Control.new()
	stock.name = "Products"
	stock.size_flags_horizontal = SIZE_EXPAND_FILL
	$Stock.add_child(stock)
	_build_filter_bar()
	if api and api.is_remote():
		_apply_responsive_layout()
		_rebuild_cards()
		refresh()
		_load_remote_pantry()
	else:
		api.refresh_rest_day()
		AppState.apply_player(api.profile)
		_apply_responsive_layout()
		_rebuild_cards()
		refresh()


func _load_remote_pantry() -> void:
	_pantry_req += 1
	var token := _pantry_req
	var data: Dictionary = await api.fetch_pantry_async()
	if not is_inside_tree() or token != _pantry_req:
		return
	if data.has("error"):
		_show_status(str(data.get("message", "탕비실 정보를 불러오지 못했어요.")))
		return
	_remote_pantry = data
	if data.has("player") and data.player is Dictionary and not data.player.is_empty():
		AppState.apply_player(data.player)
	_rebuild_cards()
	refresh()


func _product_catalog() -> Dictionary:
	if _remote_pantry.has("products") and _remote_pantry.products is Dictionary and not _remote_pantry.products.is_empty():
		return _remote_pantry.products
	return Data.PRODUCTS


func _product_icon(id: String, product: Dictionary) -> Texture2D:
	if not catalog:
		return null
	var icon_id := str(product.get("icon", ""))
	if not icon_id.is_empty():
		var tex: Texture2D = catalog.texture(icon_id)
		if tex:
			return tex
	var fallback_id := str(Data.PRODUCTS.get(id, {}).get("icon", ""))
	return catalog.texture(fallback_id) if not fallback_id.is_empty() else null


func _on_viewport_resized() -> void:
	if not is_inside_tree():
		return
	_apply_responsive_layout()
	_rebuild_cards()
	$BgArt.queue_redraw()
	refresh()


func _pantry_bg_rect() -> Rect2:
	var canvas := stage_canvas()
	var safe := safe_canvas()
	var top_pad := maxf(0.0, safe.position.y - canvas.position.y)
	var aspect := canvas.size.x / maxf(1.0, canvas.size.y)
	var bg_h := canvas.size.y - top_pad
	var bg_w: float
	if aspect < 0.70:
		# 630x1400 & 720x1280: relax aspect horizontally just enough so entire inner bezel (8.5%..91.5%) stays unclipped
		bg_w = minf(bg_h * (1920.0 / 2560.0), (canvas.size.x - 32.0) / 0.83)
	else:
		# 960x1280 (3:4 tablet) & wider: keep exact 1:1 original aspect ratio
		bg_w = bg_h * (1920.0 / 2560.0)
	var bg_size := Vector2(bg_w, bg_h)
	return Rect2(Vector2(canvas.get_center().x - bg_w * 0.5, canvas.position.y + top_pad), bg_size)


func _build_filter_bar() -> void:
	_filter_bar = Control.new()
	_filter_bar.name = "FilterBar"
	add_child(_filter_bar)
	_filter_btns.clear()
	for f: Dictionary in FILTERS:
		var fid: String = f.id
		var btn := Button.new()
		btn.name = "Filter_" + fid
		btn.text = str(f.label)
		btn.pressed.connect(func():
			if _filter == fid:
				return
			AppState.play_sfx("S03")
			_filter = fid
			$Stock.scroll_vertical = 0
			_sync_filter_bar()
			_rebuild_cards()
			refresh())
		_filter_bar.add_child(btn)
		_filter_btns[fid] = btn


func _sync_filter_bar() -> void:
	if _filter_bar == null:
		return
	var act_tex: Texture2D = catalog.texture("pantry.filter_chip_active") if catalog else null
	var def_tex: Texture2D = catalog.texture("pantry.filter_chip_default") if catalog else null
	for f: Dictionary in FILTERS:
		var fid: String = f.id
		var btn: Button = _filter_btns.get(fid)
		if btn == null:
			continue
		var active := (_filter == fid)
		var tex := act_tex if active else def_tex
		if tex:
			var sb := Style.surface(tex)
			for st: String in ["normal", "hover", "pressed", "focus"]:
				btn.add_theme_stylebox_override(st, sb)
		else:
			Style.button(btn, GOLD if active else PAPER)
		var col := INK if active else Color("4a3828")
		btn.add_theme_color_override("font_color", col)
		btn.add_theme_color_override("font_hover_color", col)
		btn.add_theme_color_override("font_pressed_color", col)
		btn.add_theme_font_size_override("font_size", 22 if _tall_phone else 19)


func _matches_filter(product: Dictionary) -> bool:
	var grp := str(product.get("group", ""))
	match _filter:
		"basic":
			return grp == "기본"
		"alcohol":
			return grp in ["술", "안주"]
		"fun":
			return grp == "병맛"
		_:
			return true


func _apply_responsive_layout() -> void:
	var bg_rect := _pantry_bg_rect()
	var bg_pos := bg_rect.position
	var bg_size := bg_rect.size
	# Strictly inside dark metal bezels (11.4%..88.6% of BG width)
	_inner_x = bg_pos.x + bg_size.x * 0.114
	_inner_w = bg_size.x * 0.772
	# Vertical 3-slice coordinates using uniform scale s = bg_w / 1920 so top marquee, rest slot & bottom chute stay 1:1
	var s := bg_size.x / 1920.0
	var bg_end_y := bg_pos.y + bg_size.y
	var marquee_top := bg_pos.y + 166.0 * s
	var sign_h := floorf(136.0 * s)
	var hud_y := bg_pos.y + 306.0 * s
	var hud_h := floorf(114.0 * s)
	var slot_top := bg_pos.y + 537.0 * s
	var slot_h := floorf(94.0 * s)
	var glass_top := bg_pos.y + 732.0 * s
	var glass_bot := bg_end_y - 568.0 * s
	var chute_top := bg_end_y - 400.0 * s
	var chute_bot := bg_end_y - 151.0 * s
	_glass_y = glass_top + 4.0
	_glass_h = (glass_bot - glass_top) - 8.0
	_chute_y = chute_top
	_chute_h = chute_bot - chute_top
	# Top marquee: balanced horizontal inset inside cream bezel; align Back visible left edge to '체력' start
	$Sign.hide()
	var canvas := stage_canvas()
	var aspect := canvas.size.x / maxf(1.0, canvas.size.y)
	var compact := aspect < 0.52
	_tall_phone = compact
	_wide_tablet = aspect > 0.64
	var hdr_pad := 14.0 if compact else 18.0
	var hdr_x := _inner_x + hdr_pad
	var hdr_w := _inner_w - hdr_pad * 2.0
	var back_w := floorf(sign_h * (116.0 / 118.0))
	var back_inset_x := floorf(back_w * (4.0 / 116.0)) + 2.0
	var title_gap := 12.0
	$Back.position = Vector2(hdr_x - back_inset_x, marquee_top)
	$Back.size = Vector2(back_w, sign_h)
	$Title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	$Title.position = Vector2(hdr_x - back_inset_x + back_w + title_gap, marquee_top)
	$Title.size = Vector2(hdr_w - back_w - title_gap + back_inset_x, sign_h - 4.0)
	$Title.add_theme_font_size_override("font_size", 40 if compact else 36)
	if _alc_header_chip:
		var ch_w := 178.0 if compact else 156.0
		var ch_h := minf(sign_h - 14.0, 50.0 if compact else 44.0)
		_alc_header_chip.position = Vector2(hdr_x + hdr_w - ch_w, marquee_top + (sign_h - ch_h) * 0.5)
		_alc_header_chip.size = Vector2(ch_w, ch_h)
		var ic: TextureRect = _alc_header_chip.get_node_or_null("Icon19")
		var tx: Label = _alc_header_chip.get_node_or_null("Text")
		var ic_sz := ch_h - 10.0
		if ic:
			ic.position = Vector2(8.0, 5.0)
			ic.size = Vector2(ic_sz, ic_sz)
		if tx:
			tx.position = Vector2(12.0 + ic_sz, 0.0)
			tx.size = Vector2(ch_w - ic_sz - 18.0, ch_h)
			tx.add_theme_font_size_override("font_size", 22 if compact else 19)
	# HUD strip directly on cream bezel (630 uses larger fonts while staying inside 1:1 bezel height)
	$Hud.position = Vector2(hdr_x, hud_y)
	$Hud.size = Vector2(hdr_w, hud_h)
	var div_rel_x := floorf(hdr_w * (0.49 if compact else 0.53))
	var hud_mid_y := hud_h * 0.55
	var top_rule: ColorRect = $Hud.get_node_or_null("TopRule")
	if top_rule:
		top_rule.position = Vector2(0.0, 0.0)
		top_rule.size = Vector2(hdr_w, 2.0)
	var hp_lbl: Label = $Hud.get_node_or_null("HpLabel")
	var div_line: ColorRect = $Hud.get_node_or_null("Divider")
	var bal_lbl: Label = $Hud.get_node_or_null("BalLabel")
	var hp_lbl_w := 56.0 if compact else 48.0
	if hp_lbl:
		hp_lbl.position = Vector2(0.0, 4.0)
		hp_lbl.size = Vector2(hp_lbl_w, hud_h - 4.0)
		hp_lbl.add_theme_font_size_override("font_size", 24 if compact else 20)
	var health_w := 72.0 if compact else 70.0
	var health_x := hdr_x + div_rel_x - health_w - 6.0
	var batt_x := hdr_x + hp_lbl_w + 8.0
	var batt_h := 22.0 if compact else 20.0
	$Battery.position = Vector2(batt_x, hud_y + hud_mid_y - batt_h * 0.5)
	$Battery.size = Vector2(maxf(80.0, health_x - batt_x - 8.0), batt_h)
	$Health.position = Vector2(health_x, hud_y + 4.0)
	$Health.size = Vector2(health_w, hud_h - 4.0)
	$Health.add_theme_font_size_override("font_size", 25 if compact else 21)
	if div_line:
		var div_h := floorf(hud_h * 0.56)
		div_line.position = Vector2(div_rel_x, hud_mid_y - div_h * 0.5)
		div_line.size = Vector2(2.0, div_h)
	var bal_lbl_x := div_rel_x + (12.0 if compact else 16.0)
	var bal_lbl_w := 104.0 if compact else 86.0
	if bal_lbl:
		bal_lbl.position = Vector2(bal_lbl_x, 4.0)
		bal_lbl.size = Vector2(bal_lbl_w, hud_h - 4.0)
		bal_lbl.add_theme_font_size_override("font_size", 23 if compact else 20)
	var won_sz := 30.0 if compact else 28.0
	var won_x := hdr_x + bal_lbl_x + bal_lbl_w + (6.0 if compact else 8.0)
	$WonIcon.position = Vector2(won_x, hud_y + hud_mid_y - won_sz * 0.5)
	$WonIcon.size = Vector2(won_sz, won_sz)
	var bal_val_x := won_x + won_sz + 4.0
	$Balance.position = Vector2(bal_val_x, hud_y + 4.0)
	$Balance.size = Vector2(maxf(80.0, hdr_x + hdr_w - bal_val_x), hud_h - 4.0)
	$Balance.add_theme_font_size_override("font_size", 25 if compact else 22)
	# Rest (AD) bar neatly inset vertically inside the metallic slot and slightly wider left-to-right
	var rest_x := bg_pos.x + bg_size.x * 0.102
	var rest_w := bg_size.x * 0.796
	$Rest.position = Vector2(rest_x, slot_top)
	$Rest.size = Vector2(rest_w, slot_h)
	_fit_rest_font()
	# Alcohol banner stays hidden (moved into scrollable alcohol shelf sticker + top header chip so cards never shift)
	$AlcoholBanner.hide()
	var filter_h := 50.0 if _tall_phone else 44.0
	var filter_gap := 8.0
	_glass_y = glass_top + filter_h + 10.0
	_glass_h = (glass_bot - _glass_y) - 4.0
	if _filter_bar:
		_filter_bar.position = Vector2(_inner_x + 10.0, glass_top + 6.0)
		_filter_bar.size = Vector2(_inner_w - 20.0, filter_h)
		var fw := floorf((_filter_bar.size.x - filter_gap * 3.0) / 4.0)
		for fi: int in FILTERS.size():
			var fbtn: Button = _filter_btns.get(FILTERS[fi].id)
			if fbtn:
				fbtn.position = Vector2(fi * (fw + filter_gap), 0.0)
				fbtn.size = Vector2(fw, filter_h)
		_sync_filter_bar()
	$Case.position = Vector2(_inner_x, glass_top)
	$Case.size = Vector2(_inner_w, glass_bot - glass_top)
	$Stock.position = Vector2(_inner_x, _glass_y)
	$Stock.size = Vector2(_inner_w, _glass_h)
	# Status / Toast right between glass showcase & dispenser chute
	_toast_gap_mid = (glass_bot + chute_top) * 0.5
	$Status.position = Vector2(_inner_x, _toast_gap_mid - 30.0)
	$Status.size = Vector2(_inner_w, 60.0)
	$Toast.position = Vector2(_inner_x, _toast_gap_mid - 38.0)
	$Toast.size = Vector2(_inner_w, 76.0)
	$Toast/ToastText.position = Vector2(16.0, 8.0)
	$Toast/ToastText.size = Vector2(_inner_w - 32.0, 60.0)
	# Dispenser chute & enlarged dropped snack icon
	var chute_w := minf(bg_size.x * 0.625, _inner_w)
	$Outlet.position = Vector2(360.0 - chute_w * 0.5, _chute_y)
	$Outlet.size = Vector2(chute_w, _chute_h)
	var drop_sz := clampf(_chute_h * 1.32, 136.0, 184.0)
	$Drop.position = Vector2(360.0 - drop_sz * 0.5, _chute_y + (_chute_h - drop_sz) * 0.5)
	$Drop.size = Vector2(drop_sz, drop_sz)


func _rebuild_cards() -> void:
	clear_list(stock)
	product_cards.clear()
	# With vertical 3-slice BG: 630 glass is ~1030px tall -> 3 roomy rows (~330px/card); 720/960 -> 2 roomy rows (~301..344px/card)
	var canvas := stage_canvas()
	var tall_phone := (canvas.size.x / maxf(1.0, canvas.size.y)) < 0.52
	var visible_rows := 3 if _glass_h >= 940.0 else 2
	var row_gap := 14.0 if tall_phone else 12.0
	_card_h = floorf((_glass_h - 12.0 - row_gap * (visible_rows - 1)) / float(visible_rows))
	_row_stride = _card_h + row_gap
	var scroll_inner_w := _inner_w - 24.0
	var cols := 3 if _wide_tablet else 2
	var col_gap := 10.0 if cols == 3 else 12.0
	var card_w := floorf((scroll_inner_w - col_gap * float(cols - 1)) / float(cols))
	var products_dict := _product_catalog()
	var visible_ids: Array[String] = []
	for pid: String in products_dict:
		if _matches_filter(products_dict[pid]):
			visible_ids.append(pid)
	var rows := ceili(float(visible_ids.size()) / float(cols))
	stock.custom_minimum_size = Vector2(scroll_inner_w, rows * _row_stride + 14.0)
	# Card internal vertical zones scaled cleanly from card_h (inner cream art well = 7.2%..49.6%)
	var well_top := _card_h * 0.0723
	var well_bot := _card_h * 0.4957
	var well_h := well_bot - well_top
	# Snack PNGs have >=10.5% transparent pad top & bottom -> size = well_h * 1.12 keeps visible art strictly inside well
	var icon_sz := floorf(minf(well_h * 1.12, card_w * (0.64 if tall_phone else 0.58)))
	var icon_y := floorf(well_top + (well_h - icon_sz) * 0.5)
	var name_y := floorf(well_bot + (6.0 if tall_phone else 5.0))
	var name_h := floorf(_card_h * 0.125)
	var rec_y := name_y + name_h + (1.0 if tall_phone else 0.0)
	var rec_h := floorf(_card_h * 0.10)
	var price_h := 58.0 if tall_phone else clampf(floorf(_card_h * 0.18), 46.0, 56.0)
	var price_y := floorf(_card_h - price_h - (16.0 if tall_phone else 14.0))
	var price_w := card_w - 30.0
	var i := 0
	for id: String in visible_ids:
		var product: Dictionary = products_dict[id]
		var col := i % cols
		var row := i / cols
		var card := Button.new()
		card.name = id
		card.text = ""
		card.pressed.connect(_on_product_pressed.bind(id))
		card.draw.connect(_draw_snack_card.bind(card))
		card.button_down.connect(card.queue_redraw)
		card.button_up.connect(card.queue_redraw)
		put(stock, card, id, Rect2(4.0 + col * (card_w + col_gap), 4.0 + row * _row_stride, card_w, _card_h))
		product_cards[id] = card
		var icon_tex: Texture2D = _product_icon(id, product)
		if icon_tex:
			var icon := TextureRect.new()
			icon.texture = icon_tex
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = MOUSE_FILTER_IGNORE
			put(card, icon, "Art", Rect2((card_w - icon_sz) * 0.5, icon_y, icon_sz, icon_sz))
		else:
			illustration(card, Rect2((card_w - 110.0) * 0.5, well_top + 6.0, 110.0, 110.0), id)
		var name_max := 32 if tall_phone else 24
		var name_lbl := caption(card, "Product", Rect2(8.0, name_y, card_w - 16.0, name_h), product.name,
				name_max, Color("2b1e17"))
		_fit_single_line(name_lbl, card_w - 18.0, name_max, 22 if tall_phone else 18)
		var rec_max := 24 if tall_phone else 18
		var rec_lbl := caption(card, "Recovery", Rect2(8.0, rec_y, card_w - 16.0, rec_h), "",
				rec_max, Color("b63222") if product.group == "술" else TEAL)
		rec_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var price_box := Panel.new()
		price_box.mouse_filter = MOUSE_FILTER_IGNORE
		price_box.draw.connect(_draw_price_box.bind(price_box))
		put(card, price_box, "PriceBox", Rect2((card_w - price_w) * 0.5, price_y, price_w, price_h))
		caption(price_box, "Price", Rect2(4.0, 0.0, price_w - 8.0, price_h), "",
				28 if tall_phone else 21, Color("2b1e17"))
		if bool(product.get("water", false)):
			var bw := 148.0 if tall_phone else 132.0
			var bh := roundf(bw * 56.0 / 204.0)
			var wbadge := Panel.new()
			wbadge.name = "WaterBadge"
			wbadge.mouse_filter = MOUSE_FILTER_IGNORE
			var wtex: Texture2D = catalog.texture("pantry.badge_water") if catalog else null
			if wtex:
				wbadge.add_theme_stylebox_override("panel", Style.surface(wtex))
			else:
				paint(wbadge, TEAL, 12)
			put(card, wbadge, "WaterBadge", Rect2(card_w - bw - 8.0, 8.0, bw, bh))
			var wlbl := caption(wbadge, "BadgeText", Rect2(4.0, 0.0, bw - 8.0, bh), "무료 · 30%", 20 if tall_phone else 18, Color("fffdf0"))
			wlbl.add_theme_color_override("font_outline_color", Color("133b37"))
			wlbl.add_theme_constant_override("outline_size", 3)
		if col == 1 and catalog:
			var shelf_tex: Texture2D = catalog.texture("pantry.shelf")
			if shelf_tex:
				var shelf := TextureRect.new()
				shelf.texture = shelf_tex
				shelf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				shelf.stretch_mode = TextureRect.STRETCH_SCALE
				shelf.mouse_filter = MOUSE_FILTER_IGNORE
				put(stock, shelf, "Shelf_%d" % row, Rect2(4.0, 4.0 + row * _row_stride + _card_h + 1.0, scroll_inner_w - 8.0, 10.0))
		i += 1


func _fit_single_line(label: Label, max_w: float, max_size: int, min_size: int) -> void:
	var font: Font = label.get_theme_default_font()
	var sz := max_size
	while sz > min_size and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_w:
		sz -= 1
	label.add_theme_font_size_override("font_size", sz)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _fit_rest_font() -> void:
	var font: Font = $Rest.get_theme_default_font()
	var max_w := maxf(100.0, float($Rest.size.x) - 20.0)
	var max_sz := mini(34, int(floorf(float($Rest.size.y) * 0.64)))
	var sz := max_sz
	while sz > 18 and font.get_string_size($Rest.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_w:
		sz -= 1
	$Rest.add_theme_font_size_override("font_size", sz)


func _draw_bg() -> void:
	var tex: Texture2D = catalog.texture("pantry.bg") if catalog else null
	if not tex:
		return
	var rect := _pantry_bg_rect()
	rect.position -= $BgArt.position
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var w := rect.size.x
	var h := rect.size.y
	if tw <= 0.0 or th <= 0.0 or w <= 0.0 or h <= 0.0:
		return
	var s := w / tw
	var top_src_h := 810.0
	var bot_src_h := 620.0
	var top_dst_h := top_src_h * s
	var bot_dst_h := bot_src_h * s
	if top_dst_h + bot_dst_h >= h - 4.0:
		$BgArt.draw_texture_rect(tex, rect, false)
		return
	var mid_src_h := th - top_src_h - bot_src_h
	var mid_dst_h := h - top_dst_h - bot_dst_h
	$BgArt.draw_texture_rect_region(tex, Rect2(rect.position.x, rect.position.y, w, top_dst_h),
			Rect2(0.0, 0.0, tw, top_src_h))
	$BgArt.draw_texture_rect_region(tex, Rect2(rect.position.x, rect.position.y + top_dst_h, w, mid_dst_h),
			Rect2(0.0, top_src_h, tw, mid_src_h))
	$BgArt.draw_texture_rect_region(tex, Rect2(rect.position.x, rect.position.y + top_dst_h + mid_dst_h, w, bot_dst_h),
			Rect2(0.0, th - bot_src_h, tw, bot_src_h))


func _build_hud_overlay() -> void:
	var top_rule := ColorRect.new()
	top_rule.name = "TopRule"
	top_rule.color = Color(0.50, 0.42, 0.33, 0.42)
	top_rule.mouse_filter = MOUSE_FILTER_IGNORE
	$Hud.add_child(top_rule)
	var hp_lbl := caption($Hud, "HpLabel", Rect2(8, 4, 50, 50), "체력", 20, Color("2b1e17"))
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hp_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	var div := ColorRect.new()
	div.name = "Divider"
	div.color = Color(0.50, 0.42, 0.33, 0.48)
	div.mouse_filter = MOUSE_FILTER_IGNORE
	$Hud.add_child(div)
	var bal_lbl := caption($Hud, "BalLabel", Rect2(356, 4, 88, 50), "보유 잔고", 20, Color("4a3a2e"))
	bal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bal_lbl.mouse_filter = MOUSE_FILTER_IGNORE


func _apply_chrome() -> void:
	var has_bg := catalog != null and catalog.texture("pantry.bg") != null
	if has_bg:
		$Case.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		var case_style := StyleBoxFlat.new()
		case_style.bg_color = Color(0.08, 0.06, 0.05, 0.72)
		case_style.border_color = Color("2b1e17")
		case_style.set_border_width_all(4)
		case_style.set_corner_radius_all(18)
		$Case.add_theme_stylebox_override("panel", case_style)
	$AlcoholBanner.hide()
	if _alc_header_chip == null:
		_alc_header_chip = Panel.new()
		_alc_header_chip.name = "AlcoholHeaderChip"
		_alc_header_chip.mouse_filter = MOUSE_FILTER_IGNORE
		var cstyle := StyleBoxFlat.new()
		cstyle.bg_color = Color("fdeae6")
		cstyle.border_color = Color("c92f25")
		cstyle.set_border_width_all(3)
		cstyle.set_corner_radius_all(20)
		_alc_header_chip.add_theme_stylebox_override("panel", cstyle)
		_alc_header_chip.visible = false
		add_child(_alc_header_chip)
		var ic := TextureRect.new()
		ic.name = "Icon19"
		ic.texture = catalog.texture("pantry.alcohol_19") if catalog else null
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = MOUSE_FILTER_IGNORE
		_alc_header_chip.add_child(ic)
		var tx := caption(_alc_header_chip, "Text", Rect2(44, 0, 110, 44), "음주 적용", 19, Color("b62719"))
		tx.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not catalog:
		paint($Sign, INK)
		paint($Hud, PAPER)
		paint($Outlet, INK, 18)
		Style.button($Rest, TEAL, true)
		return
	$Sign.hide()
	if Style.image_button($Back, catalog, "pantry.back"):
		$Back.text = ""
	$Hud.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var won_tex: Texture2D = catalog.texture("pantry.won")
	if won_tex:
		$WonIcon.texture = won_tex
	if Style.image_button($Rest, catalog, "pantry.rest_bar", true, Vector2.ZERO, Color.WHITE):
		var rdis: Texture2D = catalog.texture("pantry.rest_bar_disabled")
		if rdis:
			$Rest.add_theme_stylebox_override("disabled", Style.surface(rdis))
		for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var rsb: StyleBox = $Rest.get_theme_stylebox(st)
			if rsb:
				rsb.content_margin_left = 8.0
				rsb.content_margin_right = 8.0
				rsb.content_margin_bottom = 4.0
	if has_bg:
		$Outlet.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		var chute_tex: Texture2D = catalog.texture("pantry.chute")
		if chute_tex:
			$Outlet.add_theme_stylebox_override("panel", Style.surface(chute_tex))


func _style_snack_card(card: Button, is_alcohol: bool, is_disabled: bool) -> void:
	if catalog:
		var normal_id := "pantry.card_disabled" if is_disabled else (
				"pantry.card_alcohol" if is_alcohol else "pantry.card_default")
		var pressed_id := "pantry.card_alcohol_pressed" if is_alcohol else "pantry.card_pressed"
		var ntex: Texture2D = catalog.texture(normal_id)
		var ptex: Texture2D = catalog.texture(pressed_id)
		if ntex:
			card.set_meta("card_tex_normal", ntex)
			card.set_meta("card_tex_pressed", ptex if ptex else ntex)
			var empty := StyleBoxEmpty.new()
			for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
				card.add_theme_stylebox_override(st, empty)
			card.queue_redraw()
			return
	card.remove_meta("card_tex_normal")
	Style.button(card, PAPER)


func _draw_snack_card(card: Button) -> void:
	if not card.has_meta("card_tex_normal"):
		return
	var tex: Texture2D = card.get_meta("card_tex_pressed") if card.button_pressed else card.get_meta("card_tex_normal")
	if not tex:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var w := float(card.size.x)
	var h := float(card.size.y)
	if tw <= 0.0 or th <= 0.0 or w <= 0.0 or h <= 0.0:
		return
	# 15-slice (3x5) keeping uniform 1:1 corner radius & border thickness for both outer card & inner art well
	var s := w / tw
	var sx: Array[float] = [0.0, 76.0, tw - 76.0, tw]
	var cap_x := minf(76.0 * s, w * 0.4)
	var dx: Array[float] = [0.0, cap_x, w - cap_x, w]
	var sy: Array[float] = [0.0, 72.0, 200.0, 248.0, th - 54.0, th]
	var top_h := 72.0 * s
	var well_bot_cap_h := 48.0 * s
	var bot_h := 54.0 * s
	var well_bot_y := h * 0.495
	var dy3 := clampf(well_bot_y + 13.0 * s, top_h + well_bot_cap_h + 2.0, h - bot_h - 2.0)
	var dy2 := dy3 - well_bot_cap_h
	var dy: Array[float] = [0.0, top_h, dy2, dy3, h - bot_h, h]
	for ry in range(5):
		var sh := sy[ry + 1] - sy[ry]
		var dh := dy[ry + 1] - dy[ry]
		if sh <= 0.0 or dh <= 0.0:
			continue
		for rx in range(3):
			var sw := sx[rx + 1] - sx[rx]
			var dw := dx[rx + 1] - dx[rx]
			if sw <= 0.0 or dw <= 0.0:
				continue
			card.draw_texture_rect_region(tex, Rect2(dx[rx], dy[ry], dw, dh), Rect2(sx[rx], sy[ry], sw, sh))


func _draw_price_box(price_box: Panel) -> void:
	if not price_box.has_meta("price_tex"):
		return
	var tex: Texture2D = price_box.get_meta("price_tex")
	if not tex:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var w := float(price_box.size.x)
	var h := float(price_box.size.y)
	if tw <= 0.0 or th <= 0.0 or w <= 0.0 or h <= 0.0:
		return
	if bool(price_box.get_meta("price_3slice", false)):
		var cap_src := minf(32.0, tw * 0.25)
		var cap_dst := minf(cap_src * (h / th), w * 0.4)
		var mid_src_w := maxf(4.0, tw - cap_src * 2.0)
		price_box.draw_texture_rect_region(tex, Rect2(0.0, 0.0, cap_dst, h), Rect2(0.0, 0.0, cap_src, th))
		price_box.draw_texture_rect_region(tex, Rect2(cap_dst, 0.0, maxf(0.0, w - cap_dst * 2.0), h), Rect2(cap_src, 0.0, mid_src_w, th))
		price_box.draw_texture_rect_region(tex, Rect2(w - cap_dst, 0.0, cap_dst, h), Rect2(tw - cap_src, 0.0, cap_src, th))
	else:
		price_box.draw_texture_rect(tex, Rect2(0.0, 0.0, w, h), false)


func refresh() -> void:
	var player := AppState.player
	var hp: int = int(player.health_pct)
	var hp_u: int = int(player.get("health_u", hp * 10000))
	var under_water_cap := hp_u < Rules.MIN_WORK_HP_U
	var balance: int = int(player.balance_krw)
	var rests: int = int(player.rests)
	var alcohol_active: bool = bool(player.get("alcohol_risk", false))
	$Health.text = "%d%%" % hp
	$Battery.value = hp
	if catalog:
		Style.gauge($Battery, catalog, "pantry", hp)
	else:
		Style.meter($Battery, Rules.battery_color(hp))
	$Balance.text = Rules.won(balance)
	var ad_rest_on := Dto.ad_rest_enabled(AppState.features)
	var r_info: Dictionary = _remote_pantry.get("rest", {}) if _remote_pantry.get("rest") is Dictionary else {}
	var rest_rem := int(r_info.get("remaining", maxi(0, 5 - rests)))
	var rest_avail := bool(r_info.get("available", hp_u < Rules.MAX_HP_U and rest_rem > 0)) if not r_info.is_empty() else (hp_u < Rules.MAX_HP_U and rest_rem > 0)
	$Rest.disabled = (not ad_rest_on) or (not rest_avail) or hp_u >= Rules.MAX_HP_U or rest_rem <= 0
	if not ad_rest_on:
		$Rest.text = "휴식 (AD) · 준비 중"
	elif hp_u >= Rules.MAX_HP_U:
		$Rest.text = "휴식 (AD) · 체력 가득"
	elif rest_rem <= 0:
		$Rest.text = "오늘 휴식 완료 (5/5)"
	else:
		$Rest.text = "휴식 (AD) · 체력 회복 (남은 %d/5)" % rest_rem
	_fit_rest_font()
	$AlcoholBanner.hide()
	if _alc_header_chip:
		_alc_header_chip.visible = alcohol_active
	$Stock.position.y = _glass_y
	$Stock.size.y = _glass_h
	var products_dict := _product_catalog()
	for id: String in product_cards:
		var card: Button = product_cards[id]
		var product: Dictionary = products_dict.get(id, Data.PRODUCTS.get(id, {}))
		var is_water: bool = bool(product.get("water", false))
		var is_alcohol: bool = product.group == "술"
		var rec_lbl: Label = card.get_node("Recovery")
		var price_box: Panel = card.get_node("PriceBox")
		var price_lbl: Label = price_box.get_node("Price")
		var art_node: Control = card.get_node_or_null("Art")
		var disabled := true
		var price_tex_id := "pantry.buy_price_disabled"
		var price_text := ""
		var price_color := Color("6e6257")
		if is_water:
			var wstate: Dictionary = _remote_pantry.get("water", api.water_state() if api and api.has_method("water_state") else {"remaining": 3, "max_count": 3, "next_gain_pct": 10.0, "emergency_available": false})
			var rem: int = int(wstate.get("remaining", 3))
			var em_ok: bool = bool(wstate.get("emergency_available", false))
			var step_pct: float = float(wstate.get("next_gain_pct", 10.0))
			var wbadge: Control = card.get_node_or_null("WaterBadge")
			var wlbl: Label = wbadge.get_node_or_null("BadgeText") if wbadge else null
			if under_water_cap and rem > 0:
				disabled = false
				var step_str := ("%d" % int(round(step_pct))) if is_equal_approx(step_pct, round(step_pct)) else ("%.1f" % step_pct)
				rec_lbl.text = "체력 +%s%% (30%%까지)" % step_str
				price_tex_id = "pantry.buy_price_default"
				price_text = "무료 (%d/3)" % rem
				price_color = Color("2b1e17")
				if wbadge:
					wbadge.modulate = Color.WHITE
				if wlbl:
					wlbl.text = "남은 %d/3" % rem
			elif under_water_cap and em_ok:
				disabled = false
				rec_lbl.text = "비상 급수 · 30%까지"
				price_tex_id = "pantry.buy_price_default"
				price_text = "비상 급수 (1일 1회)"
				price_color = Color("2b1e17")
				if wbadge:
					wbadge.modulate = Color.WHITE
				if wlbl:
					wlbl.text = "비상 급수"
			elif under_water_cap:
				rec_lbl.text = "오늘 무료 물 소진 (0/3)"
				price_text = "오늘 소진"
				if wbadge:
					wbadge.modulate = Color(1, 1, 1, 0.72)
				if wlbl:
					wlbl.text = "소진 (0/3)"
			else:
				rec_lbl.text = "체력 30% 미만 전용"
				price_text = "무료 (%d/3)" % rem if rem > 0 else "오늘 소진"
				if wbadge:
					wbadge.modulate = Color(1, 1, 1, 0.72)
				if wlbl:
					wlbl.text = ("남은 %d/3" % rem) if rem > 0 else "소진 (0/3)"
		elif hp_u >= Rules.MAX_HP_U:
			rec_lbl.text = "체력 가득"
			price_text = "체력 100%"
		elif product.price == null:
			rec_lbl.text = "회복량 미정"
			price_text = "준비 중"
		else:
			var cost := int(product.price)
			var gain := mini(int(product.recovery), 100 - hp)
			rec_lbl.text = "체력 +%d%%" % gain
			if is_alcohol:
				disabled = false
				price_tex_id = "pantry.buy_alcohol_default"
				price_text = "" if catalog and catalog.texture("pantry.buy_alcohol_default") else "위험 안내 보기"
				price_color = Color.WHITE
			elif balance < cost:
				price_text = "%s · 부족" % Rules.won(cost)
				price_color = Color("a32b1c")
			else:
				disabled = false
				price_tex_id = "pantry.buy_price_default"
				price_text = Rules.won(cost)
				price_color = Color("2b1e17")
		card.disabled = disabled
		_style_snack_card(card, is_alcohol and not disabled, disabled)
		if art_node:
			art_node.modulate = Color(1, 1, 1, 0.55 if disabled else 1.0)
		var ptex: Texture2D = catalog.texture(price_tex_id) if catalog else null
		if ptex:
			price_box.set_meta("price_tex", ptex)
			price_box.set_meta("price_3slice", not is_alcohol)
			price_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			price_box.queue_redraw()
		else:
			price_box.remove_meta("price_tex")
			price_box.add_theme_stylebox_override("panel", Style.panel(Color("d6c9b0") if disabled else GOLD, 12, 2))
		price_lbl.text = price_text
		price_lbl.add_theme_color_override("font_color", price_color)
		var canvas := stage_canvas()
		var tall_phone := (canvas.size.x / maxf(1.0, canvas.size.y)) < 0.52
		_fit_single_line(rec_lbl, float(rec_lbl.size.x) - 4.0, 24 if tall_phone else 18, 18)
		_fit_single_line(price_lbl, float(price_lbl.size.x) - 4.0, 28 if tall_phone else 21, 18)


func _show_recovery_toast(msg: String, is_alcohol := false, product_id := "") -> void:
	toast_token += 1
	var token := toast_token
	last_toast = msg
	$Status.hide()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("3b1815") if is_alcohol else Color("1d2b2a")
	box.border_color = Color("ef5b4c") if is_alcohol else Color("ffd233")
	box.set_border_width_all(3)
	box.set_corner_radius_all(16)
	$Toast.add_theme_stylebox_override("panel", box)
	var two_line := msg.contains("\n")
	var th := 100.0 if two_line else 76.0
	$Toast.position = Vector2(_inner_x, _toast_gap_mid - th * 0.5)
	$Toast.size = Vector2(_inner_w, th)
	$Toast.pivot_offset_ratio = Vector2(0.5, 0.5)
	var icon_node: TextureRect = $Toast.get_node_or_null("ToastIcon")
	var prod_tex: Texture2D = null
	var products_dict := _product_catalog()
	if not product_id.is_empty() and products_dict.has(product_id):
		prod_tex = _product_icon(product_id, products_dict[product_id])
	var txt_left := 16.0
	if prod_tex:
		if icon_node == null:
			icon_node = TextureRect.new()
			icon_node.name = "ToastIcon"
			icon_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_node.mouse_filter = MOUSE_FILTER_IGNORE
			$Toast.add_child(icon_node)
		var isz := th - 16.0
		icon_node.texture = prod_tex
		icon_node.position = Vector2(14.0, 8.0)
		icon_node.size = Vector2(isz, isz)
		icon_node.show()
		txt_left = 14.0 + isz + 10.0
	elif icon_node:
		icon_node.hide()
	$Toast/ToastText.position = Vector2(txt_left, 10.0)
	$Toast/ToastText.size = Vector2(_inner_w - txt_left - 16.0, th - 20.0)
	$Toast/ToastText.add_theme_font_size_override("font_size", 22 if two_line else 25)
	$Toast/ToastText.text = msg
	$Toast.modulate.a = 0.0
	$Toast.scale = Vector2(0.92, 0.92)
	$Toast.show()
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = $Toast.create_tween().set_parallel(true)
	_toast_tween.tween_property($Toast, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property($Toast, "modulate:a", 1.0, 0.14)
	var duration := 3.0 if is_alcohol else 2.0
	get_tree().create_timer(duration).timeout.connect(func():
		if is_inside_tree() and toast_token == token:
			if _toast_tween and _toast_tween.is_valid():
				_toast_tween.kill()
			_toast_tween = $Toast.create_tween()
			_toast_tween.tween_property($Toast, "modulate:a", 0.0, 0.20)
			_toast_tween.tween_callback(func():
				if is_inside_tree() and toast_token == token:
					$Toast.hide()))


func _show_status(msg: String) -> void:
	$Toast.hide()
	$Status.text = msg
	$Status.visible = not msg.is_empty()


func _on_product_pressed(id: String) -> void:
	if busy or popup or product_cards[id].disabled:
		return
	var prod: Dictionary = _product_catalog().get(id, Data.PRODUCTS.get(id, {}))
	if str(prod.get("group", "")) == "술":
		AppState.play_sfx("S03")
		_open_alcohol_warning(id)
		return
	_execute_purchase(id)


func _open_popup_shell(card_size: Vector2, panel_tex_id := "") -> Panel:
	dismiss()
	freeze_input(true)
	popup = ColorRect.new()
	popup.color = catalog.dim("pantry.dim") if catalog else Color(0, 0, 0, 0.65)
	popup.mouse_behavior_recursive = MOUSE_BEHAVIOR_ENABLED
	popup.focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	popup.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			popup.accept_event()
			dismiss())
	put(self, popup, "Options", Rect2(-1200, -1400, 3120, 4080))
	var card := Panel.new()
	card.mouse_filter = MOUSE_FILTER_STOP
	var tex: Texture2D = catalog.texture(panel_tex_id) if catalog and not panel_tex_id.is_empty() else null
	if tex:
		card.add_theme_stylebox_override("panel", Style.surface(tex))
	else:
		paint(card, PAPER)
	put(popup, card, "Card", Rect2(1560.0 - card_size.x * 0.5, 2040.0 - card_size.y * 0.5, card_size.x, card_size.y))
	return card


func _open_alcohol_warning(id: String) -> void:
	var product: Dictionary = _product_catalog().get(id, Data.PRODUCTS.get(id, {}))
	var cost: int = int(product.price)
	var hp: int = int(AppState.player.health_pct)
	var balance: int = int(AppState.player.balance_krw)
	var gain: int = mini(int(product.recovery), 100 - hp)
	var can_buy: bool = hp < 100 and balance >= cost
	var big := _tall_phone or _wide_tablet
	var cw := 672.0 if big else 560.0
	var ch := 572.0 if big else 480.0
	var card := _open_popup_shell(Vector2(cw, ch), "pantry.alcohol_panel")
	var icon_tex: Texture2D = _product_icon(id, product)
	if icon_tex:
		var icon := TextureRect.new()
		icon.texture = icon_tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		var icon_sz := 164.0 if big else 108.0
		var icon_y := 58.0 if big else 72.0
		put(card, icon, "Icon", Rect2((cw - icon_sz) * 0.5, icon_y, icon_sz, icon_sz))
	var title_lbl := caption(card, "Title",
			Rect2(24.0 if big else 28.0, 216.0 if big else 182.0, cw - (48.0 if big else 56.0), 42.0 if big else 36.0),
			"%s  ·  %s  ·  체력 +%d%%" % [product.name, Rules.won(cost), gain], 31 if big else 23, Color("2b1e17"))
	_fit_single_line(title_lbl, float(title_lbl.size.x) - 8.0, 31 if big else 23, 24 if big else 18)
	var warn_box := Panel.new()
	var wstyle := StyleBoxFlat.new()
	wstyle.bg_color = Color("fdeae6")
	wstyle.border_color = Color("d84937")
	wstyle.set_border_width_all(2)
	wstyle.set_corner_radius_all(14)
	warn_box.add_theme_stylebox_override("panel", wstyle)
	var wx := 34.0 if big else 40.0
	var ww := cw - wx * 2.0
	var wh := 172.0 if big else 140.0
	put(card, warn_box, "WarnBox", Rect2(wx, 266.0 if big else 228.0, ww, wh))
	var a19_tex: Texture2D = catalog.texture("pantry.alcohol_19") if catalog else null
	var text_x := 16.0
	if a19_tex:
		var a19_sz := 76.0 if big else 64.0
		var a19 := TextureRect.new()
		a19.texture = a19_tex
		a19.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		a19.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		a19.mouse_filter = MOUSE_FILTER_IGNORE
		put(warn_box, a19, "Icon19", Rect2(16.0, (wh - a19_sz) * 0.5, a19_sz, a19_sz))
		text_x = 16.0 + a19_sz + 14.0
	var text_w := ww - text_x - 14.0
	var w1 := caption(warn_box, "W1",
			Rect2(text_x, 14.0 if big else 12.0, text_w, 44.0 if big else 38.0),
			"다음 근무 시 첫 오분류 즉시 게임오버!" if a19_tex else "19  다음 근무 시 첫 오분류 즉시 게임오버!", 25 if big else 20, Color("b62719"))
	w1.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if a19_tex else HORIZONTAL_ALIGNMENT_CENTER
	_fit_single_line(w1, text_w - 4.0, 25 if big else 20, 20 if big else 18)
	var w2_text := "다음 실제 근무 1회에 적용하며\n브리핑 취소로 소모하지 않습니다."
	if not can_buy:
		w2_text = "잔고가 %s 부족해요. (보유 %s)" % [Rules.won(cost - balance), Rules.won(balance)]
	var w2 := caption(warn_box, "W2",
			Rect2(text_x, 66.0 if big else 56.0, text_w, 94.0 if big else 74.0),
			w2_text, 23 if big else 18, Color("5a382e"))
	w2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if a19_tex else HORIZONTAL_ALIGNMENT_CENTER
	w2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var btn_w := 284.0 if big else 224.0
	var btn_h := 88.0 if big else 68.0
	var btn_gap := 28.0 if big else 24.0
	var btn_x0 := (cw - (btn_w * 2.0 + btn_gap)) * 0.5
	var btn_y := 452.0 if big else 384.0
	var cancel_btn := Button.new()
	cancel_btn.name = "Option0"
	cancel_btn.text = "취소"
	if catalog and Style.image_button(cancel_btn, catalog, "pantry.alcohol_cancel"):
		cancel_btn.text = ""
	else:
		Style.button(cancel_btn, PAPER)
	cancel_btn.pressed.connect(func():
		AppState.play_sfx("S05")
		dismiss())
	put(card, cancel_btn, "Option0", Rect2(btn_x0, btn_y, btn_w, btn_h))
	var buy_btn := Button.new()
	buy_btn.name = "Option1"
	buy_btn.text = "그래도 구매"
	if catalog and Style.image_button(buy_btn, catalog, "pantry.alcohol_buy"):
		buy_btn.text = ""
	else:
		Style.button(buy_btn, Color("d84937"), true)
	buy_btn.disabled = not can_buy
	buy_btn.pressed.connect(func():
		dismiss()
		_execute_purchase(id))
	put(card, buy_btn, "Option1", Rect2(btn_x0 + btn_w + btn_gap, btn_y, btn_w, btn_h))


func _execute_purchase(id: String) -> void:
	if busy or popup:
		return
	busy = true
	freeze_input(true)
	_show_status("구매 확인 중…")
	var key := _key()
	var response: Dictionary = await api.purchase_snack_async(id, key)
	if not is_inside_tree():
		return
	if not api.is_remote():
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			return
	if response.has("pending"):
		_show_status("같은 거래의 결과를 확인하고 있어요.")
		await get_tree().create_timer(0.65).timeout
		if not is_inside_tree():
			return
		var op_key := str(response.get("key", key))
		response = await api.query_operation_async(op_key)
		if not is_inside_tree():
			return
	if response.has("error") or response.has("pending"):
		busy = false
		freeze_input(false)
		AppState.play_sfx("S18")
		var err_code := str(response.get("error", "TIMEOUT"))
		if err_code in ["water_limit", "WATER_LIMIT"]:
			_show_status("오늘 무료 물 횟수를 모두 사용했어요.")
			refresh()
			return
		var err_msg := str(response.get("message", Dto.error_message(err_code))) if api.is_remote() else "간식을 구매하지 못했어요."
		_show_status("구매 실패 · 잔고와 체력이 유지됩니다.")
		offer("구매 실패", err_msg, {"다시 시도": _execute_purchase.bind(id), "취소": Callable()})
		if api.is_remote() and err_code == "REVISION_CONFLICT":
			_load_remote_pantry()
		return
	var before: int = int(response.get("before", AppState.player.health_pct))
	var after: int = int(response.player.health_pct)
	var gain: int = after - before
	var is_alcohol: bool = bool(response.get("alcohol", false))
	AppState.apply_player(response.player)
	refresh()
	_show_status("")
	_play_drop(id)
	var prod: Dictionary = _product_catalog().get(id, Data.PRODUCTS.get(id, {}))
	var pname: String = str(prod.get("name", "간식"))
	var spent: int = int(response.get("spent", prod.get("price", 0)))
	var after_bal: int = int(response.player.get("balance_krw", 0))
	var toast_msg := ""
	if is_alcohol:
		toast_msg = "⚡ %s · 체력 %d%% → %d%% (+%d%%)\n19 · 다음 근무 시 첫 오분류 즉시 게임오버!" % [pname, before, after, gain]
	elif spent > 0:
		toast_msg = "⚡ %s · 체력 %d%% → %d%% (+%d%%)\n사용 %s · 남은 잔고 %s" % [pname, before, after, gain, Rules.won(spent), Rules.won(after_bal)]
	else:
		toast_msg = "⚡ %s 보충 · 체력 %d%% → %d%% (+%d%%)" % [pname, before, after, gain]
	_show_recovery_toast(toast_msg, is_alcohol, id)
	AppState.play_sfx("S28")
	AppState.play_sfx("S29")
	busy = false
	freeze_input(false)
	if api.is_remote():
		_load_remote_pantry()


func _play_drop(id: String) -> void:
	drop_token += 1
	var token := drop_token
	var product: Dictionary = _product_catalog().get(id, Data.PRODUCTS.get(id, {}))
	var tex: Texture2D = _product_icon(id, product)
	if not tex:
		return
	$Drop.texture = tex
	$Drop.pivot_offset_ratio = Vector2(0.5, 0.85)
	var rest_y: float = _chute_y + (_chute_h - float($Drop.size.y)) * 0.5 + 10.0
	$Drop.position.y = rest_y - 36.0
	$Drop.scale = Vector2(0.92, 1.08)
	$Drop.modulate.a = 0.0
	$Drop.show()
	if _drop_tween and _drop_tween.is_valid():
		_drop_tween.kill()
	_drop_tween = $Drop.create_tween()
	_drop_tween.set_parallel(true)
	_drop_tween.tween_property($Drop, "position:y", rest_y, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_drop_tween.tween_property($Drop, "modulate:a", 1.0, 0.14)
	_drop_tween.set_parallel(false)
	_drop_tween.tween_property($Drop, "scale", Vector2(1.12, 0.88), 0.07)
	_drop_tween.tween_property($Drop, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().create_timer(1.8).timeout.connect(func():
		if is_inside_tree() and drop_token == token:
			if _drop_tween and _drop_tween.is_valid():
				_drop_tween.kill()
			_drop_tween = $Drop.create_tween()
			_drop_tween.tween_property($Drop, "modulate:a", 0.0, 0.18)
			_drop_tween.tween_callback(func():
				if is_inside_tree() and drop_token == token:
					$Drop.hide()))


func _rest_options() -> void:
	if busy or popup:
		return
	var rests: int = int(AppState.player.rests)
	var big := _tall_phone or _wide_tablet
	var cw := 672.0 if big else 560.0
	var ch := 532.0 if big else 444.0
	var card := _open_popup_shell(Vector2(cw, ch), "pantry.rest_panel")
	caption(card, "Sub",
			Rect2(24.0 if big else 36.0, 78.0 if big else 74.0, cw - (48.0 if big else 72.0), 78.0 if big else 56.0),
			"최대 100%%까지 회복 · 오늘 남은 휴식 %d회 / 5회\n광고 시청 완료 시 체력이 즉시 충전됩니다." % (5 - rests),
			25 if big else 19, TEAL)
	var opt_w := 588.0 if big else 450.0
	var opt_h := 94.0 if big else 74.0
	var opt_x := (cw - opt_w) * 0.5
	var short_btn := Button.new()
	short_btn.name = "Option0"
	short_btn.text = "짧은 휴식 (AD) · 체력 +10%"
	if catalog and Style.image_button(short_btn, catalog, "pantry.rest_short"):
		short_btn.text = ""
	else:
		Style.button(short_btn, GOLD)
	short_btn.pressed.connect(func():
		AppState.play_sfx("S03")
		dismiss()
		_simulate(10))
	put(card, short_btn, "Option0", Rect2(opt_x, 172.0 if big else 148.0, opt_w, opt_h))
	var long_btn := Button.new()
	long_btn.name = "Option1"
	long_btn.text = "든든한 휴식 (AD) · 체력 +30%"
	if catalog and Style.image_button(long_btn, catalog, "pantry.rest_long"):
		long_btn.text = ""
	else:
		Style.button(long_btn, TEAL, true)
	long_btn.pressed.connect(func():
		AppState.play_sfx("S03")
		dismiss()
		_simulate(30))
	put(card, long_btn, "Option1", Rect2(opt_x, 282.0 if big else 240.0, opt_w, opt_h))
	var close_w := 300.0 if big else 230.0
	var close_h := 82.0 if big else 64.0
	var close_btn := Button.new()
	close_btn.name = "Option2"
	close_btn.text = "닫기"
	if catalog and Style.image_button(close_btn, catalog, "pantry.modal_close"):
		close_btn.text = ""
	else:
		Style.button(close_btn, PAPER)
	close_btn.pressed.connect(func():
		AppState.play_sfx("S05")
		dismiss())
	put(card, close_btn, "Option2", Rect2((cw - close_w) * 0.5, 406.0 if big else 342.0, close_w, close_h))


func _simulate(amount: int) -> void:
	if api and api.is_remote():
		_finish_rest(amount, "success")
		return
	offer("모의 광고", "테스트할 결과를 선택해 주세요.",
			{"시청 완료": _finish_rest.bind(amount, "success"), "광고 실패": _finish_rest.bind(amount, "failure"),
			"중단": _finish_rest.bind(amount, "cancel")})


func _finish_rest(amount: int, outcome: String) -> void:
	busy = true
	freeze_input(true)
	_show_status("휴식 결과 확인 중…")
	if not api.is_remote():
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			return
	var response: Dictionary = await api.rest_async(amount, outcome, _key())
	if not is_inside_tree():
		return
	busy = false
	freeze_input(false)
	if response.has("error"):
		AppState.play_sfx("S18")
		if api.is_remote():
			_show_status(str(response.get("message", Dto.error_message(str(response.error)))))
		else:
			_show_status("광고 중단 · 회복 없음" if outcome == "cancel" else "휴식 실패 · 회복 없음")
		return
	var before: int = int(response.get("before", AppState.player.health_pct))
	var after: int = int(response.player.health_pct)
	AppState.apply_player(response.player)
	AppState.play_sfx("S29")
	refresh()
	_show_recovery_toast("⚡ 휴식 완료 · 체력 %d%% → %d%% (+%d%%)" % [before, after, after - before], false)
	if api.is_remote():
		_load_remote_pantry()


func _key() -> String:
	serial += 1
	return Dto.uuid_v4()
