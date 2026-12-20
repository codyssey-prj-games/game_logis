extends "res://ui/page.gd"

var stock: Control
var product_cards := {}
var serial := 0
var toast_token := 0
var drop_token := 0
var last_toast := ""
var _inner_x := 20.0
var _inner_w := 680.0
var _glass_y := 366.0
var _glass_h := 626.0
var _chute_y := 1082.0
var _chute_h := 122.0
var _card_h := 300.0
var _row_stride := 312.0


func build() -> void:
	$BgArt.draw.connect(_draw_bg)
	$Hud.draw.connect(_draw_hud_3slice)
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
	api.refresh_rest_day()
	AppState.apply_player(api.profile)
	_apply_responsive_layout()
	_rebuild_cards()
	refresh()


func _on_viewport_resized() -> void:
	if not is_inside_tree():
		return
	_apply_responsive_layout()
	_rebuild_cards()
	$BgArt.queue_redraw()
	$Hud.queue_redraw()
	refresh()


func _pantry_bg_rect() -> Rect2:
	var canvas := stage_canvas()
	var aspect := canvas.size.x / maxf(1.0, canvas.size.y)
	var bg_h := canvas.size.y
	var bg_w: float
	if aspect < 0.70:
		# 630x1400 & 720x1280: relax aspect horizontally just enough so entire inner bezel (8.5%..91.5%) stays unclipped
		bg_w = minf(bg_h * (1920.0 / 2560.0), (canvas.size.x - 32.0) / 0.83)
	else:
		# 960x1280 (3:4 tablet) & wider: keep exact 1:1 original aspect ratio
		bg_w = bg_h * (1920.0 / 2560.0)
	var bg_size := Vector2(bg_w, bg_h)
	return Rect2(canvas.get_center() - bg_size * 0.5, bg_size)


func _apply_responsive_layout() -> void:
	var bg_rect := _pantry_bg_rect()
	var bg_pos := bg_rect.position
	var bg_size := bg_rect.size
	# Strictly inside dark metal bezels (11.4%..88.6% of BG width)
	_inner_x = bg_pos.x + bg_size.x * 0.114
	_inner_w = bg_size.x * 0.772
	# Vertical zones strictly inside each bezel
	var marquee_top := bg_pos.y + bg_size.y * 0.064
	var sign_h := floorf(bg_size.y * 0.050)
	var hud_y := bg_pos.y + bg_size.y * 0.117
	var hud_h := floorf(bg_size.y * 0.045)
	var slot_top := bg_pos.y + bg_size.y * 0.209
	var slot_h := floorf(bg_size.y * 0.036)
	var glass_top := bg_pos.y + bg_size.y * 0.285
	var glass_bot := bg_pos.y + bg_size.y * 0.778
	var chute_top := bg_pos.y + bg_size.y * 0.844
	var chute_bot := bg_pos.y + bg_size.y * 0.941
	_glass_y = glass_top + 4.0
	_glass_h = (glass_bot - glass_top) - 8.0
	_chute_y = chute_top
	_chute_h = chute_bot - chute_top
	# Top marquee: Sign + Back (strictly inside Sign red inner border!) + Title
	$Sign.position = Vector2(_inner_x, marquee_top)
	$Sign.size = Vector2(_inner_w, sign_h)
	var back_sz := floorf(sign_h * 0.62)
	$Back.position = Vector2(_inner_x + 20.0, marquee_top + floorf((sign_h - back_sz) * 0.46))
	$Back.size = Vector2(back_sz, back_sz)
	$Title.position = Vector2(_inner_x + back_sz + 24.0, marquee_top + 1.0)
	$Title.size = Vector2(_inner_w - (back_sz + 24.0) * 2.0, sign_h - 4.0)
	$Title.add_theme_font_size_override("font_size", 36 if sign_h >= 72.0 else 32)
	# HUD strip strictly inside marquee lower half (3-slice frame + engine labels >= 18px)
	$Hud.position = Vector2(_inner_x, hud_y)
	$Hud.size = Vector2(_inner_w, hud_h)
	$Hud.queue_redraw()
	var compact := _inner_w < 590.0
	var pad_x := 16.0 if compact else 20.0
	var div_rel_x := floorf(_inner_w * 0.535)
	var hud_mid_y := hud_h * 0.47
	var hp_lbl: Label = $Hud.get_node_or_null("HpLabel")
	var div_line: ColorRect = $Hud.get_node_or_null("Divider")
	var bal_lbl: Label = $Hud.get_node_or_null("BalLabel")
	var hp_lbl_w := 44.0 if compact else 48.0
	if hp_lbl:
		hp_lbl.position = Vector2(pad_x, 0.0)
		hp_lbl.size = Vector2(hp_lbl_w, hud_h * 0.94)
		hp_lbl.add_theme_font_size_override("font_size", 18 if compact else 20)
	var health_w := 64.0 if compact else 70.0
	var health_x := _inner_x + div_rel_x - health_w - 6.0
	var batt_x := _inner_x + pad_x + hp_lbl_w + 6.0
	var batt_h := 20.0 if hud_h < 64.0 else 22.0
	$Battery.position = Vector2(batt_x, hud_y + hud_mid_y - batt_h * 0.5)
	$Battery.size = Vector2(maxf(80.0, health_x - batt_x - 6.0), batt_h)
	$Health.position = Vector2(health_x, hud_y)
	$Health.size = Vector2(health_w, hud_h * 0.94)
	$Health.add_theme_font_size_override("font_size", 20 if compact else 21)
	if div_line:
		var div_h := floorf(hud_h * 0.54)
		div_line.position = Vector2(div_rel_x, hud_mid_y - div_h * 0.5)
		div_line.size = Vector2(2.0, div_h)
	var bal_lbl_x := div_rel_x + (12.0 if compact else 16.0)
	var bal_lbl_w := 76.0 if compact else 86.0
	if bal_lbl:
		bal_lbl.position = Vector2(bal_lbl_x, 0.0)
		bal_lbl.size = Vector2(bal_lbl_w, hud_h * 0.94)
		bal_lbl.add_theme_font_size_override("font_size", 18 if compact else 19)
	var won_sz := 24.0 if compact else 28.0
	var won_x := _inner_x + bal_lbl_x + bal_lbl_w + (4.0 if compact else 8.0)
	$WonIcon.position = Vector2(won_x, hud_y + hud_mid_y - won_sz * 0.5)
	$WonIcon.size = Vector2(won_sz, won_sz)
	var bal_val_x := won_x + won_sz + 4.0
	$Balance.position = Vector2(bal_val_x, hud_y)
	$Balance.size = Vector2(maxf(80.0, _inner_x + _inner_w - pad_x - bal_val_x), hud_h * 0.94)
	$Balance.add_theme_font_size_override("font_size", 20 if compact else 21)
	# Rest (AD) bar strictly inside dark middle slot bezel
	$Rest.position = Vector2(_inner_x, slot_top)
	$Rest.size = Vector2(_inner_w, slot_h)
	$Rest.add_theme_font_size_override("font_size", 21 if slot_h >= 52.0 else 19)
	# Alcohol banner + Showcase glass
	$AlcoholBanner.position = Vector2(_inner_x + 4.0, _glass_y)
	$AlcoholBanner.size = Vector2(_inner_w - 8.0, 34.0)
	$AlcoholBanner/Text.size = Vector2(_inner_w - 28.0, 34.0)
	$Case.position = Vector2(_inner_x, glass_top)
	$Case.size = Vector2(_inner_w, glass_bot - glass_top)
	$Stock.position = Vector2(_inner_x, _glass_y)
	$Stock.size = Vector2(_inner_w, _glass_h)
	# Status / Toast right between glass showcase & dispenser chute
	var gap_mid := (glass_bot + chute_top) * 0.5
	$Status.position = Vector2(_inner_x, gap_mid - 32.0)
	$Status.size = Vector2(_inner_w, 64.0)
	$Toast.position = Vector2(_inner_x, gap_mid - 38.0)
	$Toast.size = Vector2(_inner_w, 76.0)
	$Toast/ToastText.position = Vector2(16.0, 4.0)
	$Toast/ToastText.size = Vector2(_inner_w - 32.0, 68.0)
	# Dispenser chute & enlarged dropped snack icon
	var chute_w := minf(bg_size.x * 0.625, _inner_w)
	$Outlet.position = Vector2(360.0 - chute_w * 0.5, _chute_y)
	$Outlet.size = Vector2(chute_w, _chute_h)
	var drop_sz := clampf(_chute_h * 1.32, 148.0, 184.0)
	$Drop.position = Vector2(360.0 - drop_sz * 0.5, _chute_y + (_chute_h - drop_sz) * 0.5)
	$Drop.size = Vector2(drop_sz, drop_sz)


func _rebuild_cards() -> void:
	clear_list(stock)
	product_cards.clear()
	# Choose exact integer visible rows: 3 full rows on tall 630x1400 (~786px glass), 2 full rows on 720/960 (~626px glass)
	var visible_rows := 3 if _glass_h >= 740.0 else 2
	var row_gap := 12.0
	_card_h = floorf((_glass_h - 12.0 - row_gap * (visible_rows - 1)) / float(visible_rows))
	_row_stride = _card_h + row_gap
	var scroll_inner_w := _inner_w - 24.0
	var col_gap := 12.0
	var card_w := floorf((scroll_inner_w - col_gap) * 0.5)
	var rows := ceili(Data.PRODUCTS.size() / 2.0)
	stock.custom_minimum_size = Vector2(scroll_inner_w, rows * _row_stride + 10.0)
	# Card internal vertical zones scaled cleanly from card_h (inner cream art well = 7.2%..49.6%)
	var well_top := _card_h * 0.0723
	var well_bot := _card_h * 0.4957
	var well_h := well_bot - well_top
	# Snack PNGs have >=10.5% transparent pad top & bottom -> size = well_h * 1.12 keeps visible art strictly inside well
	var icon_sz := floorf(minf(well_h * 1.12, card_w * 0.56))
	var icon_y := floorf(well_top + (well_h - icon_sz) * 0.5)
	var name_y := floorf(well_bot + 4.0)
	var name_h := floorf(_card_h * 0.13)
	var rec_y := name_y + name_h
	var rec_h := floorf(_card_h * 0.10)
	var price_h := clampf(floorf(_card_h * 0.18), 44.0, 56.0)
	var price_y := floorf(_card_h - price_h - 14.0)
	var price_w := card_w - 32.0
	var i := 0
	for id: String in Data.PRODUCTS:
		var product: Dictionary = Data.PRODUCTS[id]
		var col := i % 2
		var row := i / 2
		var card := Button.new()
		card.name = id
		card.text = ""
		card.pressed.connect(_on_product_pressed.bind(id))
		put(stock, card, id, Rect2(4.0 + col * (card_w + col_gap), 4.0 + row * _row_stride, card_w, _card_h))
		product_cards[id] = card
		var icon_id: String = product.get("icon", "")
		var icon_tex: Texture2D = catalog.texture(icon_id) if catalog and not icon_id.is_empty() else null
		if icon_tex:
			var icon := TextureRect.new()
			icon.texture = icon_tex
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = MOUSE_FILTER_IGNORE
			put(card, icon, "Art", Rect2((card_w - icon_sz) * 0.5, icon_y, icon_sz, icon_sz))
		else:
			illustration(card, Rect2((card_w - 110.0) * 0.5, well_top + 6.0, 110.0, 110.0), id)
		var name_lbl := caption(card, "Product", Rect2(10.0, name_y, card_w - 20.0, name_h), product.name,
				24, Color("2b1e17"))
		_fit_single_line(name_lbl, card_w - 24.0, 24, 18)
		var rec_lbl := caption(card, "Recovery", Rect2(10.0, rec_y, card_w - 20.0, rec_h), "",
				18, Color("b63222") if product.group == "술" else TEAL)
		rec_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var price_box := Panel.new()
		price_box.mouse_filter = MOUSE_FILTER_IGNORE
		put(card, price_box, "PriceBox", Rect2(16.0, price_y, price_w, price_h))
		caption(price_box, "Price", Rect2(6.0, 0.0, price_w - 12.0, price_h), "",
				20 if visible_rows == 3 else 21, Color("2b1e17"))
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


func _draw_bg() -> void:
	var tex: Texture2D = catalog.texture("pantry.bg") if catalog else null
	if not tex:
		return
	var rect := _pantry_bg_rect()
	rect.position -= $BgArt.position
	$BgArt.draw_texture_rect(tex, rect, false)


func _build_hud_overlay() -> void:
	var hp_lbl := caption($Hud, "HpLabel", Rect2(18, 0, 48, 54), "체력", 20, Color("2b1e17"))
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hp_lbl.mouse_filter = MOUSE_FILTER_IGNORE
	var div := ColorRect.new()
	div.name = "Divider"
	div.color = Color(0.55, 0.48, 0.39, 0.55)
	div.mouse_filter = MOUSE_FILTER_IGNORE
	$Hud.add_child(div)
	var bal_lbl := caption($Hud, "BalLabel", Rect2(356, 0, 86, 54), "보유 잔고", 19, Color("4a3a2e"))
	bal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bal_lbl.mouse_filter = MOUSE_FILTER_IGNORE


func _draw_hud_3slice() -> void:
	var tex: Texture2D = catalog.texture("pantry.hud") if catalog else null
	if not tex:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var w := float($Hud.size.x)
	var h := float($Hud.size.y)
	if tw <= 0.0 or th <= 0.0 or w <= 0.0 or h <= 0.0:
		return
	var cap_src := minf(38.0, tw * 0.25)
	var cap_dst := minf(cap_src * (h / th), w * 0.4)
	var mid_src_w := maxf(4.0, minf(120.0, tw - cap_src * 2.0))
	var mid_src_x := tw - cap_src - mid_src_w
	$Hud.draw_texture_rect_region(tex, Rect2(0.0, 0.0, cap_dst, h), Rect2(0.0, 0.0, cap_src, th))
	$Hud.draw_texture_rect_region(tex, Rect2(cap_dst, 0.0, maxf(0.0, w - cap_dst * 2.0), h), Rect2(mid_src_x, 0.0, mid_src_w, th))
	$Hud.draw_texture_rect_region(tex, Rect2(w - cap_dst, 0.0, cap_dst, h), Rect2(tw - cap_src, 0.0, cap_src, th))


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
	var alc_style := StyleBoxFlat.new()
	alc_style.bg_color = Color("c43829")
	alc_style.border_color = Color("2b1e17")
	alc_style.set_border_width_all(2)
	alc_style.set_corner_radius_all(10)
	$AlcoholBanner.add_theme_stylebox_override("panel", alc_style)
	if not catalog:
		paint($Sign, INK)
		paint($Hud, PAPER)
		paint($Outlet, INK, 18)
		Style.button($Rest, TEAL, true)
		return
	var sign_tex: Texture2D = catalog.texture("pantry.sign")
	if sign_tex:
		$Sign.add_theme_stylebox_override("panel", Style.surface(sign_tex))
	if Style.image_button($Back, catalog, "pantry.back"):
		$Back.text = ""
	var hud_tex: Texture2D = catalog.texture("pantry.hud")
	if hud_tex:
		$Hud.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		$Hud.queue_redraw()
	var won_tex: Texture2D = catalog.texture("pantry.won")
	if won_tex:
		$WonIcon.texture = won_tex
	if Style.image_button($Rest, catalog, "pantry.rest_bar", true, Vector2.ZERO, Color.WHITE):
		var rdis: Texture2D = catalog.texture("pantry.rest_bar_disabled")
		if rdis:
			$Rest.add_theme_stylebox_override("disabled", Style.surface(rdis))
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
			var base := Style.surface(ntex)
			var down := Style.surface(ptex if ptex else ntex)
			for st: String in ["normal", "hover"]:
				card.add_theme_stylebox_override(st, base)
			for st: String in ["pressed", "hover_pressed"]:
				card.add_theme_stylebox_override(st, down)
			card.add_theme_stylebox_override("disabled", Style.surface(ntex))
			card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			return
	Style.button(card, PAPER)


func refresh() -> void:
	var player := AppState.player
	var hp: int = int(player.health_pct)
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
	$Rest.disabled = hp >= 100 or rests >= 5
	if hp >= 100:
		$Rest.text = "휴식 (AD)  ·  체력 가득"
	elif rests >= 5:
		$Rest.text = "오늘 휴식 완료 (5/5)"
	else:
		$Rest.text = "휴식 (AD)  ·  체력 회복  (남은 %d/5)" % (5 - rests)
	$AlcoholBanner.visible = alcohol_active
	$Case.position.y = (_glass_y + 38.0) if alcohol_active else (_glass_y - 6.0)
	$Case.size.y = (_glass_h - 38.0) if alcohol_active else (_glass_h + 12.0)
	$Stock.position.y = (_glass_y + 40.0) if alcohol_active else _glass_y
	$Stock.size.y = (_glass_h - 40.0) if alcohol_active else _glass_h
	for id: String in product_cards:
		var card: Button = product_cards[id]
		var product: Dictionary = Data.PRODUCTS[id]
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
			if hp < 30:
				disabled = false
				var gain := 30 - hp
				rec_lbl.text = "30%%까지 회복 (+%d%%)" % gain
				price_tex_id = "pantry.buy_price_default"
				price_text = "무료 보충"
				price_color = Color("2b1e17")
			else:
				rec_lbl.text = "체력 30% 미만 전용"
				price_text = "무료 · 30% 미만"
		elif hp >= 100:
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
			price_box.add_theme_stylebox_override("panel", Style.surface(ptex))
		else:
			price_box.add_theme_stylebox_override("panel", Style.panel(Color("d6c9b0") if disabled else GOLD, 12, 2))
		price_lbl.text = price_text
		price_lbl.add_theme_color_override("font_color", price_color)


func _show_recovery_toast(msg: String, is_alcohol := false) -> void:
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
	$Toast/ToastText.add_theme_font_size_override("font_size", 23 if is_alcohol else 28)
	$Toast/ToastText.text = msg
	$Toast.show()
	var duration := 3.0 if is_alcohol else 2.0
	get_tree().create_timer(duration).timeout.connect(func():
		if is_inside_tree() and toast_token == token:
			$Toast.hide())


func _show_status(msg: String) -> void:
	$Toast.hide()
	$Status.text = msg
	$Status.visible = not msg.is_empty()


func _on_product_pressed(id: String) -> void:
	if busy or popup or product_cards[id].disabled:
		return
	if Data.PRODUCTS[id].group == "술":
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
	var product: Dictionary = Data.PRODUCTS[id]
	var cost: int = int(product.price)
	var hp: int = int(AppState.player.health_pct)
	var balance: int = int(AppState.player.balance_krw)
	var gain: int = mini(int(product.recovery), 100 - hp)
	var can_buy: bool = hp < 100 and balance >= cost
	var card := _open_popup_shell(Vector2(560, 480), "pantry.alcohol_panel")
	var icon_tex: Texture2D = catalog.texture(product.get("icon", "")) if catalog else null
	if icon_tex:
		var icon := TextureRect.new()
		icon.texture = icon_tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		put(card, icon, "Icon", Rect2(226, 72, 108, 108))
	caption(card, "Title", Rect2(28, 182, 504, 36), "%s  ·  %s  ·  체력 +%d%%" % [product.name, Rules.won(cost), gain], 23, Color("2b1e17"))
	var warn_box := Panel.new()
	var wstyle := StyleBoxFlat.new()
	wstyle.bg_color = Color("fdeae6")
	wstyle.border_color = Color("d84937")
	wstyle.set_border_width_all(2)
	wstyle.set_corner_radius_all(14)
	warn_box.add_theme_stylebox_override("panel", wstyle)
	put(card, warn_box, "WarnBox", Rect2(40, 228, 480, 140))
	var w1 := caption(warn_box, "W1", Rect2(16, 14, 448, 38), "19  다음 근무 시 첫 오분류 즉시 게임오버!", 20, Color("b62719"))
	w1.autowrap_mode = TextServer.AUTOWRAP_WORD
	var w2_text := "다음 실제 근무 1회에 적용하며 브리핑 취소로 소모하지 않습니다."
	if not can_buy:
		w2_text = "잔고가 %s 부족해요. (보유 %s)" % [Rules.won(cost - balance), Rules.won(balance)]
	var w2 := caption(warn_box, "W2", Rect2(16, 58, 448, 68), w2_text, 18, Color("5a382e"))
	w2.autowrap_mode = TextServer.AUTOWRAP_WORD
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
	put(card, cancel_btn, "Option0", Rect2(44, 384, 224, 68))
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
	put(card, buy_btn, "Option1", Rect2(292, 384, 224, 68))


func _execute_purchase(id: String) -> void:
	if busy or popup:
		return
	busy = true
	freeze_input(true)
	_show_status("구매 확인 중…")
	var key := _key()
	var response: Dictionary = api.purchase(id, key)
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree():
		return
	if response.has("pending"):
		_show_status("같은 거래의 결과를 확인하고 있어요.")
		await get_tree().create_timer(0.65).timeout
		if not is_inside_tree():
			return
		response = api.transaction(key)
	if response.has("error"):
		busy = false
		freeze_input(false)
		AppState.play_sfx("S18")
		_show_status("구매 실패 · 잔고와 체력이 유지됩니다.")
		offer("구매 실패", "간식을 구매하지 못했어요.", {"다시 시도": _execute_purchase.bind(id), "취소": Callable()})
		return
	var before: int = int(response.before)
	var after: int = int(response.player.health_pct)
	var gain: int = after - before
	var is_alcohol: bool = bool(response.get("alcohol", false))
	AppState.apply_player(response.player)
	refresh()
	_show_status("")
	_play_drop(id)
	var toast_msg := "⚡ 체력 %d%% → %d%% (+%d%%)" % [before, after, gain]
	if is_alcohol:
		toast_msg += "\n19 · 다음 근무 첫 오분류 즉시 게임오버!"
	_show_recovery_toast(toast_msg, is_alcohol)
	AppState.play_sfx("S28")
	AppState.play_sfx("S29")
	busy = false
	freeze_input(false)


func _play_drop(id: String) -> void:
	drop_token += 1
	var token := drop_token
	var product: Dictionary = Data.PRODUCTS.get(id, {})
	var tex: Texture2D = catalog.texture(product.get("icon", "")) if catalog else null
	if not tex:
		return
	$Drop.texture = tex
	var rest_y: float = _chute_y + (_chute_h - float($Drop.size.y)) * 0.5 + 10.0
	$Drop.position.y = rest_y - 36.0
	$Drop.modulate.a = 0.0
	$Drop.show()
	var tw := create_tween().set_parallel()
	tw.tween_property($Drop, "position:y", rest_y, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property($Drop, "modulate:a", 1.0, 0.16)
	get_tree().create_timer(1.8).timeout.connect(func():
		if is_inside_tree() and drop_token == token:
			$Drop.hide())


func _rest_options() -> void:
	if busy or popup:
		return
	var rests: int = int(AppState.player.rests)
	var card := _open_popup_shell(Vector2(560, 444), "pantry.rest_panel")
	caption(card, "Sub", Rect2(36, 74, 488, 56),
			"최대 100%%까지 회복 · 오늘 남은 휴식 %d회 / 5회\n광고 시청 완료 시 체력이 즉시 충전됩니다." % (5 - rests), 19, TEAL)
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
	put(card, short_btn, "Option0", Rect2(55, 148, 450, 74))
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
	put(card, long_btn, "Option1", Rect2(55, 240, 450, 74))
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
	put(card, close_btn, "Option2", Rect2(165, 342, 230, 64))


func _simulate(amount: int) -> void:
	offer("모의 광고", "테스트할 결과를 선택해 주세요.",
			{"시청 완료": _finish_rest.bind(amount, "success"), "광고 실패": _finish_rest.bind(amount, "failure"),
			"중단": _finish_rest.bind(amount, "cancel")})


func _finish_rest(amount: int, outcome: String) -> void:
	busy = true
	freeze_input(true)
	_show_status("휴식 결과 확인 중…")
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree():
		return
	var response: Dictionary = api.rest(amount, outcome, _key())
	busy = false
	freeze_input(false)
	if response.has("error"):
		AppState.play_sfx("S18")
		_show_status("광고 중단 · 회복 없음" if outcome == "cancel" else "휴식 실패 · 회복 없음")
		return
	var before: int = int(response.before)
	var after: int = int(response.player.health_pct)
	AppState.apply_player(response.player)
	AppState.play_sfx("S29")
	refresh()
	_show_recovery_toast("⚡ 휴식 완료 · 체력 %d%% → %d%% (+%d%%)" % [before, after, after - before], false)


func _key() -> String:
	serial += 1
	return "%d-%d" % [get_instance_id(), serial]
