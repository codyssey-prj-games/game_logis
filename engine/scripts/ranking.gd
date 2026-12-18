extends "res://ui/page.gd"

var weekly := true
var request_no := 0
var rows := []


func build() -> void:
	paint($Strip,INK)
	$Week.pressed.connect(func():
		if weekly:
			return
		AppState.play_sfx("S03")
		select(true))
	$All.pressed.connect(func():
		if not weekly:
			return
		AppState.play_sfx("S03")
		select(false))
	$Challenge.pressed.connect(func():
		AppState.play_sfx("S04")
		requested.emit("brief"))
	select(true)


func select(period: bool) -> void:
	request_no += 1
	var token := request_no
	$Caption.text = "순위를 확인하고 있어요…"
	await get_tree().create_timer(0.15 if period else 0.08).timeout
	if token != request_no:
		return
	if api.scenario == "rank_failure":
		api.scenario = ""
		AppState.play_sfx("S18")
		$Caption.text = "조회 실패"
		offer("조회 실패","이전 기록을 유지합니다.",{"다시 시도":select.bind(period),"닫기":Callable()})
		return
	weekly = period
	Style.button($Week,GOLD if weekly else PAPER)
	Style.button($All,PAPER if weekly else GOLD)
	rows = api.ranking(weekly)
	$Caption.text = "한 판 최고 기록  ·  단위  개"
	_render()


func _render() -> void:
	clear_list($Podium)
	clear_list($List)
	$Self.text = "내 순위   ·   순위 없음   /   첫 기록 대기"
	var list := Control.new()
	list.name = "Rows"
	list.custom_minimum_size = Vector2(607,maxi(310,(rows.size()-3)*88))
	$List.add_child(list)
	$List.scroll_vertical = 0
	if rows.is_empty():
		caption(list,"Empty",Rect2(0,98,610,85),"아직 등록된 기록이 없습니다.",25)
	for index in rows.size():
		var entry: Dictionary = rows[index]
		var mine: bool = entry.id == 4
		var nickname: String = entry.name + (" (나)" if mine else "")
		if mine:
			$Self.text = "내 순위    %d위      ·      최고 기록    %d개" % [index + 1,entry.delivered]
		if index < 3:
			_podium(index,nickname,entry)
			continue
		var y := (index - 3) * 88
		var stripe := Panel.new()
		stripe.add_theme_stylebox_override("panel",Style.panel(Color("b4ead7") if mine else Color("fffae7"),13,0))
		put(list,stripe,"Rank%d" % (index + 1),Rect2(1,y+3,607,79))
		caption(stripe,"Position",Rect2(4,0,82,79),"%d위" % (index+1),23,TEAL)
		caption(stripe,"Name",Rect2(86,0,286,79),nickname,22)
		caption(stripe,"Level",Rect2(372,0,100,79),"Lv.%d" % entry.level,22,TEAL)
		caption(stripe,"Count",Rect2(472,0,132,79),"%d개" % entry.delivered,27)


func _podium(index: int, nickname: String, entry: Dictionary) -> void:
	var x: int = [222,1,443][index]
	var y: int = [56,98,121][index]
	var stand := Panel.new()
	paint(stand,[GOLD,Color("dee7e7"),Color("ecad77")][index],17)
	put($Podium,stand,"Stand%d" % (index+1),Rect2(x,y,220,298-y))
	if index == 0:
		illustration(stand,Rect2(66,-64,88,82),"crown")
	caption(stand,"Medal",Rect2(0,11,220,50),"%d위" % (index+1),31)
	caption(stand,"Name",Rect2(7,61,206,45),nickname,18 if nickname.length() > 8 else 23)
	caption(stand,"Score",Rect2(1,105,218,62),"Lv.%d  ·  %d개" % [entry.level,entry.delivered],23,TEAL)
