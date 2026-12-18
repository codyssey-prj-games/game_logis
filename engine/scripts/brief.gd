extends "res://ui/page.gd"

var started := false


func build() -> void:
	paint($GoalBox,INK)
	paint($TimeBox,INK)
	paint($Speech,Color("fffdf4"))
	$Manager.draw.connect(_manager)
	$Speech.draw.connect(func():
		Icons.shape($Speech,[Vector2(4,88),Vector2(-23,120),Vector2(6,124)],Color("fffdf4")))
	$Line.text = Data.manager_line(AppState.player.level,AppState.player.equipped_ids)
	$Target.text = "%d개" % Data.SHIFT.target
	$Duration.text = "%d초" % Data.SHIFT.duration
	$Start.pressed.connect(_prepare)


func _manager() -> void:
	Icons.profile($Manager)
	$Manager.draw_rect(Rect2(15,13,71,20),GOLD)
	$Manager.draw_rect(Rect2(8,28,85,8),INK)


func _prepare() -> void:
	if busy:
		return
	if started:
		AppState.play_sfx("S05")
		closed.emit()
		return
	if not Rules.can_work(AppState.player.health_pct):
		AppState.play_sfx("S18")
		offer("체력 충전 필요!","탕비실에서 체력을 회복해 주세요.",{"로비로 돌아가기":closed.emit})
		return
	AppState.play_sfx("S04")
	busy = true
	$Close.disabled = true
	$Start.disabled = true
	$Start.text = "작업장 준비 중"
	await get_tree().create_timer(0.4).timeout
	if api.scenario == "prepare_failure":
		api.scenario = ""
		busy = false
		$Close.disabled = false
		$Start.disabled = false
		$Start.text = "작업 시작!"
		AppState.play_sfx("S18")
		offer("준비 실패","작업장을 준비하지 못했어요.",{"다시 시도":_prepare,"로비로 돌아가기":closed.emit})
		return
	$Note.text = "MOCK  ·  작업장 대기"
	for seconds in [3,2,1]:
		$Start.text = str(seconds)
		AppState.play_sfx("S13")
		await get_tree().create_timer(1.0).timeout
	started = true
	AppState.play_sfx("S14")
	$Title.text = "근무 시작!"
	$Note.text = "모의 시작 완료  ·  작업장 연결 대기"
	$Start.text = "로비로 돌아가기"
	$Start.disabled = false
	$Close.disabled = false
	busy = false
