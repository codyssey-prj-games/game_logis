extends "res://ui/page.gd"

const Result := preload("res://scenes/result.tscn")
var result_view: Control
var stock: Control
var product_cards := {}
var drop_id := ""
var serial := 0


func build() -> void:
	paint($Sign,INK)
	paint($Case,Color("234753"))
	paint($Outlet,INK,18)
	Style.button($Rest,TEAL,true)
	$Rest.pressed.connect(func():
		AppState.play_sfx("S03")
		_rest_options())
	$Mark.draw.connect(Art.render.bind($Mark,"snack-2"))
	$Drop.draw.connect(func():
		if drop_id:
			Art.render($Drop,drop_id))
	stock = Control.new()
	stock.name = "Products"
	stock.custom_minimum_size = Vector2(620,2420)
	stock.size_flags_horizontal = SIZE_EXPAND_FILL
	$Stock.add_child(stock)
	api.refresh_rest_day()
	AppState.apply_player(api.profile)
	var i := 0
	for id in Data.PRODUCTS:
		var product: Dictionary = Data.PRODUCTS[id]
		var card := action(stock,id,Rect2(5 + (i%2)*316,6 + floori(i/2.0)*241,306,220),"",_purchase.bind(id),PAPER,26,"")
		product_cards[id] = card
		illustration(card,Rect2(103,9,100,100),id)
		caption(card,"Product",Rect2(6,108,294,48),product.name,25)
		caption(card,"Price",Rect2(7,154,292,52),"",22,TEAL)
		i += 1
	refresh()


func refresh() -> void:
	var player := AppState.player
	var hp: int = player.health_pct
	$Health.text = "%d%%" % hp
	$Battery.value = hp
	Style.meter($Battery,Rules.battery_color(hp))
	$Balance.text = Rules.won(player.balance_krw)
	$Rest.disabled = hp >= 100 or player.rests >= 5
	$Rest.text = "휴식 AD  %d/5" % player.rests
	$Rest.add_theme_font_size_override("font_size",22)
	for id in product_cards:
		var card: Button = product_cards[id]
		var product: Dictionary = Data.PRODUCTS[id]
		var label := card.get_node("Price") as Label
		card.disabled = true
		if hp >= 100:
			label.text = "체력 가득"
		elif product.group == "술":
			card.disabled = false
			label.text = "위험 안내  ·  미정"
			label.add_theme_color_override("font_color",Color("b73827"))
		elif product.price == null:
			label.text = "가격 · 회복량 미정"
		elif product.price > player.balance_krw:
			label.text = Rules.won(product.price) + "   잔고 부족"
		else:
			card.disabled = false
			label.text = "%s     +%d%%" % [Rules.won(product.price),mini(product.recovery,100 - hp)]


func _purchase(id: String) -> void:
	if busy or popup or result_view or product_cards[id].disabled:
		return
	if Data.PRODUCTS[id].group == "술":
		AppState.play_sfx("S03")
		offer("주류 구매 주의","다음 근무에서 첫 오분류 시 즉시 게임오버\n가격과 회복량은 미정입니다.",
				{"구매 결과 미리보기":_preview.bind(id),"취소":Callable()},id)
		return
	AppState.play_sfx("S04")
	busy = true
	freeze_input(true)
	$Status.text = "구매 확인 중…"
	var key := _key()
	var response: Dictionary = api.purchase(id,key)
	await get_tree().create_timer(0.5).timeout
	if response.has("pending"):
		$Status.text = "같은 거래의 결과를 확인하고 있어요."
		await get_tree().create_timer(0.65).timeout
		response = api.transaction(key)
	if response.has("error"):
		busy = false
		freeze_input(false)
		AppState.play_sfx("S18")
		$Status.text = "구매 실패  ·  잔고와 체력이 유지됩니다."
		offer("구매 실패","간식을 구매하지 못했어요.",{"다시 시도":_purchase.bind(id),"취소":Callable()})
		return
	AppState.apply_player(response.player)
	refresh()
	$Status.text = ""
	drop_id = id
	$Drop.queue_redraw()
	$Drop.position.y = 1090
	$Drop.modulate.a = 0
	AppState.play_sfx("S28")
	var drop := create_tween().set_parallel()
	drop.tween_property($Drop,"position:y",1155.0,0.36).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	drop.tween_property($Drop,"modulate:a",1.0,0.17)
	await drop.finished
	busy = false
	AppState.play_sfx("S29")
	_show_result(response)


func _preview(id: String) -> void:
	_show_result({"product":id,"preview":true})


func _show_result(receipt: Dictionary) -> void:
	freeze_input(true)
	result_view = Result.instantiate()
	result_view.receipt = receipt
	result_view.mouse_behavior_recursive = MOUSE_BEHAVIOR_ENABLED
	result_view.focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	result_view.closed.connect(_close_result)
	add_child(result_view)


func _close_result() -> void:
	result_view.hide()
	result_view.queue_free()
	result_view = null
	freeze_input(false)
	drop_id = ""
	$Drop.queue_redraw()


func _rest_options() -> void:
	if busy or result_view or popup:
		return
	var remaining: int = 100 - AppState.player.health_pct
	offer("휴식 AD  ·  MOCK","모의 광고입니다.\n오늘 남은 휴식  %d회" % (5 - AppState.player.rests),
			{"짧은 휴식  +%d%%" % mini(remaining,10):_simulate.bind(10),
			"긴 휴식  +%d%%" % mini(remaining,30):_simulate.bind(30),"취소":Callable()})


func _simulate(amount: int) -> void:
	offer("모의 광고","테스트할 결과를 선택해 주세요.",
			{"시청 완료":_finish_rest.bind(amount,"success"),"광고 실패":_finish_rest.bind(amount,"failure"),
			"중단":_finish_rest.bind(amount,"cancel")})


func _finish_rest(amount: int, outcome: String) -> void:
	busy = true
	freeze_input(true)
	$Status.text = "휴식 결과 확인 중…"
	await get_tree().create_timer(0.5).timeout
	var response: Dictionary = api.rest(amount,outcome,_key())
	busy = false
	freeze_input(false)
	if response.has("error"):
		AppState.play_sfx("S18")
		$Status.text = "광고 중단 · 회복 없음" if outcome == "cancel" else "휴식 실패 · 회복 없음"
		return
	AppState.apply_player(response.player)
	AppState.play_sfx("S29")
	refresh()
	$Status.text = "휴식 완료  ·  체력 +%d%%" % (response.player.health_pct - response.before)


func _key() -> String:
	serial += 1
	return "%d-%d" % [get_instance_id(),serial]


func back() -> void:
	if result_view:
		result_view.back()
	else:
		super.back()
