extends "res://ui/page.gd"

var stock: Control
var product_cards := {}
var serial := 0
var toast_token := 0
var drop_token := 0
var last_toast := ""


func build() -> void:
	$BgArt.draw.connect(_draw_bg)
	_apply_chrome()
	$Rest.pressed.connect(func():
		AppState.play_sfx("S03")
		_rest_options())
	stock = Control.new()
	stock.name = "Products"
	var rows := ceili(Data.PRODUCTS.size() / 2.0)
	stock.custom_minimum_size = Vector2(630, rows * 260 + 20)
	stock.size_flags_horizontal = SIZE_EXPAND_FILL
	$Stock.add_child(stock)
	api.refresh_rest_day()
	AppState.apply_player(api.profile)
	var i := 0
	for id: String in Data.PRODUCTS:
		var product: Dictionary = Data.PRODUCTS[id]
		var col := i % 2
		var row := i / 2
		var card := Button.new()
		card.name = id
		card.text = ""
		card.pressed.connect(_on_product_pressed.bind(id))
		put(stock, card, id, Rect2(6 + col * 314, 8 + row * 260, 302, 240))
		product_cards[id] = card
		# Snack artwork
		var icon_id: String = product.get("icon", "")
		var icon_tex: Texture2D = catalog.texture(icon_id) if catalog and not icon_id.is_empty() else null
		if icon_tex:
			var icon := TextureRect.new()
			icon.texture = icon_tex
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = MOUSE_FILTER_IGNORE
			put(card, icon, "Art", Rect2(100, 16, 104, 104))
		else:
			illustration(card, Rect2(102, 16, 100, 100), id)
		# Top-left badge (무료·30%, 주의·술, 병맛)
		var badge_id := "pantry.badge_water" if bool(product.get("water", false)) else (
				"pantry.badge_alcohol" if product.group == "술" else (
				"pantry.badge_comedy" if product.group == "병맛" else ""))
		if not badge_id.is_empty() and catalog:
			var btex: Texture2D = catalog.texture(badge_id)
			if btex:
				var bw := 102.0 if badge_id == "pantry.badge_water" else (96.0 if badge_id == "pantry.badge_alcohol" else 74.0)
				var badge := TextureRect.new()
				badge.texture = btex
				badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				badge.mouse_filter = MOUSE_FILTER_IGNORE
				put(card, badge, "Badge", Rect2(14, 12, bw, 28))
		var name_lbl := caption(card, "Product", Rect2(14, 122, 276, 30), product.name, 20, Color("2b1e17"))
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption(card, "Recovery", Rect2(14, 150, 276, 26), "", 16,
				Color("b63222") if product.group == "술" else TEAL)
		var price_box := Panel.new()
		price_box.mouse_filter = MOUSE_FILTER_IGNORE
		put(card, price_box, "PriceBox", Rect2(24, 180, 256, 48))
		caption(price_box, "Price", Rect2(8, 0, 240, 48), "", 19, Color("2b1e17"))
		# Shelf divider beneath each row pair
		if col == 1 and catalog:
			var shelf_tex: Texture2D = catalog.texture("pantry.shelf")
			if shelf_tex:
				var shelf := TextureRect.new()
				shelf.texture = shelf_tex
				shelf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				shelf.stretch_mode = TextureRect.STRETCH_SCALE
				shelf.mouse_filter = MOUSE_FILTER_IGNORE
				put(stock, shelf, "Shelf_%d" % row, Rect2(6, 8 + row * 260 + 242, 616, 14))
		i += 1
	refresh()


func _draw_bg() -> void:
	var tex: Texture2D = catalog.texture("pantry.bg") if catalog else null
	if not tex:
		return
	var area: Vector2 = $BgArt.size
	var scale_f := maxf(area.x / tex.get_width(), area.y / tex.get_height())
	var drawn := tex.get_size() * scale_f
	$BgArt.draw_texture_rect(tex, Rect2((area - drawn) * 0.5, drawn), false)


func _apply_chrome() -> void:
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
		$Hud.add_theme_stylebox_override("panel", Style.surface(hud_tex))
	var won_tex: Texture2D = catalog.texture("pantry.won")
	if won_tex:
		$WonIcon.texture = won_tex
	if Style.image_button($Rest, catalog, "pantry.rest_bar", true, Vector2.ZERO, Color.WHITE):
		var rdis: Texture2D = catalog.texture("pantry.rest_bar_disabled")
		if rdis:
			$Rest.add_theme_stylebox_override("disabled", Style.surface(rdis))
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
	$Case.position.y = 294.0 if alcohol_active else 260.0
	$Case.size.y = 764.0 if alcohol_active else 798.0
	$Stock.position.y = 302.0 if alcohol_active else 268.0
	$Stock.size.y = 748.0 if alcohol_active else 782.0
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
	var w2 := caption(warn_box, "W2", Rect2(16, 58, 448, 68), w2_text, 17, Color("5a382e"))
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
	$Drop.position.y = 1094.0
	$Drop.modulate.a = 0.0
	$Drop.show()
	var tw := create_tween().set_parallel()
	tw.tween_property($Drop, "position:y", 1154.0, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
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
