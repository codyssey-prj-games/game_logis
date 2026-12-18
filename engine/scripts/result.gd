extends "res://ui/page.gd"

var receipt: Dictionary


func build() -> void:
	var id: String = receipt.product
	$Product.text = Data.PRODUCTS[id].name
	$Snack.draw.connect(Art.render.bind($Snack,id))
	$Confirm.pressed.connect(func():
		AppState.play_sfx("S05")
		back())
	if receipt.get("preview",false):
		$Title.text = "구매 결과 미리보기"
		$Recovery.text = "회복량 미정"
		$Battery.hide()
		$Health.text = "테스트 거래 없음"
		$Receipt.text = "가격 미정  ·  잔고와 체력 유지"
		$Risk.text = "구매 시 다음 근무에서 첫 오분류 즉시 게임오버\n미리보기에서는 적용되지 않습니다."
	else:
		var after: int = receipt.player.health_pct
		$Battery.value = after
		Style.meter($Battery,Rules.battery_color(after))
		$Recovery.text = "체력 +%d%%" % (after - receipt.before)
		$Health.text = "%d%%   →   %d%%" % [receipt.before,after]
		$Receipt.text = "사용 %s      남은 금액 %s" % [Rules.won(receipt.spent),Rules.won(receipt.player.balance_krw)]
		$Risk.text = "MOCK  ·  모의 구매"
	busy = true
	await get_tree().create_timer(0.5).timeout
	busy = false
