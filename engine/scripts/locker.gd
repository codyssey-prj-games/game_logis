extends "res://ui/page.gd"

const Gear := preload("res://scripts/equipment.gd")
var category := "G"
var pending := ""
var previous := ""


func build() -> void:
	$Tabs.mouse_filter = MOUSE_FILTER_PASS
	$Grid.mouse_filter = MOUSE_FILTER_PASS
	refresh()


func refresh() -> void:
	var player := AppState.player
	var ids: Array = player.equipped_ids
	var limit := Gear.limit(player.level)
	$Level.text = "Lv.%d   /   MOCK" % player.level
	var next := "최대 한도" if limit == 4 else "다음 확장  Lv.%d" % (limit * 2 - 1)
	$Slots.text = "남은 칸  %d / %d       ·       %s" % [limit - ids.size(),limit,next]
	var amounts := Gear.totals(ids,{})
	var effects := PackedStringArray()
	for key in ["시간 연장","체력 소모 감소","적재량 증가"]:
		var value: Variant = amounts.get(key)
		effects.append(key + "\n" + ("—" if value == null else str(value)))
	for i in effects.size():
		var field := $Summary.get_node_or_null("Effect%d" % i) as Label
		if not field:
			field = caption($Summary,"Effect%d" % i,Rect2(11 + i*216,10,216,125),"",23)
		field.text = effects[i]
	$Hint.text = "장비를 눌러 착용하거나 해제하세요.  ·  효과 수치 미정"
	$Back.text = "←  내 장비"
	if not pending.is_empty():
		$Hint.text = "%s 교체\n탭에서 장갑 외 착용 중인 장비를 고르세요." % Data.GEAR[pending]
		$Back.text = "←  교체 취소"
	clear_list($Tabs)
	clear_list($Grid)
	var i := 0
	for key in Data.TYPES:
		var count := 0
		for item in ids:
			if item[0] == key:
				count += 1
		var x := i * 136
		var badge := caption($Tabs,key+"Count",Rect2(x+37,0,54,42),str(count),23,INK)
		badge.add_theme_stylebox_override("normal",Style.panel(GOLD if count else PAPER,18,2))
		action($Tabs,key,Rect2(x,48,126,86),Data.TYPES[key],_select_tab.bind(key),
				GOLD if category == key else PAPER,26,"")
		i += 1
	i = 0
	for id in player.owned_ids:
		if id[0] != category:
			continue
		var worn := ids.has(id)
		var can_replace := worn and category != "G"
		var card := action($Grid,id,Rect2((i%2)*340,floori(i/2.0)*211,331,191),"",_equip.bind(id),PAPER,26,"")
		if worn:
			for state in ["normal","hover","pressed"]:
				var style := Style.panel(Color("c9f3dd"),20,7,4)
				style.border_color = Color("17bca6")
				card.add_theme_stylebox_override(state,style)
		illustration(card,Rect2(105,12,115,108),id)
		if worn:
			caption(card,"Check",Rect2(10,12,104,48),"✓ 착용",22,TEAL)
		var name_label := caption(card,"Name",Rect2(13,122,305,56),Data.GEAR[id],24)
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		action(card,"Info",Rect2(236,13,82,82),"ⓘ",_info.bind(id),INK,30)
		if not pending.is_empty() and not can_replace:
			card.modulate = Color("899d9e")
			card.disabled = true
		i += 1
	if i == 0:
		caption($Grid,"Empty",Rect2(0,154,672,120),"보유한 장비가 없습니다.",28,PAPER)


func _info(id: String) -> void:
	offer(Data.GEAR[id],"%s   ·   %s\n효과 수치 미정" % [Data.TYPES[id[0]],Data.EFFECTS[id[0]]],{"닫기":Callable()},id)


func _select_tab(key: String) -> void:
	# 무음 규칙: 이미 선택된 탭 재터치는 무음.
	if category == key:
		return
	AppState.play_sfx("S03")
	_select(key)


func _select(key: String) -> void:
	category = key
	refresh()


func _equip(id: String) -> void:
	if busy or popup:
		return
	var replacement := id if pending else ""
	var target := pending if pending else id
	if target == "G00" and AppState.player.equipped_ids.has("G00"):
		AppState.play_sfx("S18")
		notify_user("기본 장갑","항상 장갑 한 켤레를 착용해야 합니다.")
		return
	busy = true
	var response: Dictionary = api.equip(target,replacement)
	busy = false
	match response.get("error",""):
		"limit":
			AppState.play_sfx("S03")
			pending = target
			previous = category
			refresh()
		"save":
			AppState.play_sfx("S18")
			offer("장비 저장 실패","이전 착용 상태를 유지합니다.",{"다시 시도":_equip.bind(id),"취소":_cancel})
		"":
			AppState.play_sfx("S06")
			AppState.apply_player(response.player)
			pending = ""
			_select(target[0])
		_:
			AppState.play_sfx("S18")
			notify_user("교체 불가","다른 장비를 선택해 주세요.")


func _cancel() -> void:
	if pending:
		pending = ""
		_select(previous)


func back() -> void:
	if not popup and pending:
		_cancel()
	else:
		super.back()
