extends SceneTree

const Rules := preload("res://scripts/rules.gd")
const Gate := preload("res://scripts/loading_gate.gd")
const Catalog := preload("res://scripts/asset_catalog.gd")
const Store := preload("res://scripts/local_store.gd")
const Mock := preload("res://scripts/mock_api.gd")
const Data := preload("res://data/mock_catalog.gd")
const Gear := preload("res://scripts/equipment.gd")
const Ranking := preload("res://scripts/rankings.gd")
var total := 0
var errors := 0


func check(condition: bool, label: String) -> void:
	total += 1
	if not condition:
		push_error(label)
		errors += 1


func _initialize() -> void:
	var gate := Gate.new(0)
	gate.report(0,1,0,0)
	check(gate.percent == 20, "settings")
	gate.report(100,1,0.34,0)
	check(gate.percent == 37, "37")
	gate.report(200,1,0.88,0)
	check(gate.percent == 64, "64")
	gate.report(300,1,0,0)
	check(gate.percent == 64 and not gate.stalled(5199), "monotonic")
	check(gate.stalled(5200), "stall 5s")
	check(not gate.advance(6000, true) and not gate.advance(6000), "unready")
	gate.report(6100,1,1,0)
	check(gate.percent == 70 and not gate.stalled(6100), "asset progress")
	gate.report(6200,1,1,1)
	check(gate.percent == 100 and gate.advance(6200), "slow immediate")
	check(not gate.advance(6300, true), "one transition")
	for tap in [true,false]:
		gate = Gate.new(0)
		gate.report(1200,1,1,1)
		var limit := 1500 if tap else 2000
		check(not gate.advance(limit-1,tap), "before gate")
		check(gate.advance(limit,tap), "at gate")
	gate = Gate.new(0)
	gate.advance(14999)
	check(gate.state == Gate.State.LOADING, "before timeout")
	gate.advance(15000)
	gate.report(15001,1,1,1)
	check(gate.state == Gate.State.FAILED and not gate.advance(16000), "late response")
	for value in ["가나", "Ab", "힣Z01", "01234567", "물류왕물류왕가나"]:
		check(Rules.valid_name(value), "allowed")
	for value in ["", "a", "012345678", "한 글", "ㄱㄴ", "a_", "hi\n", "a🍍", "한!"]:
		check(not Rules.valid_name(value), "rejected")
	for health in [0,10,11,29,30,75,100]:
		check(Rules.can_work(health) == (health >= 30), "health")
		var expected := "ed4839" if health <= 10 else ("ff8822" if health < 30 else "24b99b")
		check(Rules.battery_color(health) == Color(expected), "health palette")
	check(Rules.won(0) == "₩0" and Rules.won(1234567) == "₩1,234,567", "balance")
	var assets := Catalog.new()
	assets.prepare()
	check(assets.missing.has("lobby.hero") and assets.texture("lobby.hero") == null, "missing")
	for path in ["user://test.png", "res://assets/../ui/theme.tres", "res://ui/theme.tres", null]:
		assets.add_texture("invalid",path)
		check(assets.texture("invalid") == null, "path restriction")
	var path := "user://rules_%d.json" % Time.get_ticks_usec()
	var store := Store.new(path)
	check(store.read_data().is_empty(), "missing data")
	check(store.write_data({"muted":true}) and store.read_data().muted, "persist")
	check(store.write_data({"muted":false}) and not store.read_data().muted, "replace")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version":0,"mute":true}')
	file.close()
	check(store.read_data().muted, "migration")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version":1,')
	file.close()
	check(store.read_data().is_empty(), "corruption")
	DirAccess.remove_absolute(path)
	_gear()
	_transactions(store)
	_ranking()
	print("RULES: %d/%d passed" % [total-errors,total])
	quit(1 if errors else 0)


func _gear() -> void:
	check(Data.GEAR.size() == 26 and Data.TYPES.size() == 5,"catalog")
	for level in range(1,7):
		check(Gear.limit(level) == [2,2,3,3,4,4][level-1],"level limit")
	check(not Gear.valid(["F01"],2),"mandatory gloves")
	check(not Gear.valid(["G00","G01"],4),"one glove")
	check(Gear.change(["G00","F01"],1,"F02").ids == ["G00","F02"],"same slot swap")
	check(Gear.change(["G00","F01"],1,"T01","G00").error == "limit","protected glove")
	check(Gear.change(["G00","T01"],3,"T02").ids.size() == 3,"two tools")
	check(Gear.totals(["T01","T02"],{"T01":2,"T02":1})["적재량 증가"] == 3,"aggregate")
	check(Gear.totals(["T01","T02"],{"T01":2})["적재량 증가"] == null,"unknown amount")
	check(Data.LINES.size() == 18,"brief lines")


func _transactions(store: RefCounted) -> void:
	var api := Mock.new()
	api.store = store
	api.bootstrap()
	api.register("검사계정")
	check(Data.PRODUCTS.size() == 20,"product count")
	var count := 0
	for id in Data.PRODUCTS:
		if Data.PRODUCTS[id].price == null:
			count += 1
			check(api.purchase(id,id).has("error"),"unknown price")
	check(count == 16,"unknown count")
	api.profile.health_pct = 95
	api.profile.balance_krw = 30
	api.scenario = "purchase_failure"
	check(api.purchase("snack-4","a").has("error") and api.profile.balance_krw == 30,"atomic failure")
	var receipt := api.purchase("snack-4","b")
	check(receipt.player.health_pct == 100 and receipt.player.balance_krw == 0,"cap and exact price")
	check(api.purchase("snack-4","b") == receipt,"idempotent")
	check(api.purchase("snack-1","c").has("error"),"full free blocked")
	api.profile.health_pct = 0
	api.profile.balance_krw = 19
	check(api.purchase("snack-2","d").has("error"),"insufficient")
	check(api.purchase("snack-1","e").player.health_pct == 5,"free at zero")
	check(api.rest(10,"cancel","f").has("error") and api.profile.rests == 0,"cancel ad")
	for i in 5:
		check(api.rest(10,"success",str(i)).player.rests == i+1,"reward")
	check(api.rest(10,"success","4").player.rests == 5,"duplicate reward")
	check(api.rest(10,"success","5").has("error"),"sixth blocked")
	var saved: Dictionary = api.bootstrap().player
	check(saved.rests == 5 and saved.health_pct == 55 and saved.balance_krw == 19,"persist state")
	DirAccess.remove_absolute(store.path)


func _ranking() -> void:
	var monday := int(Time.get_unix_time_from_datetime_string("2026-12-13T15:00:00"))
	check(Ranking.week_start(monday) == monday,"KST Monday")
	check(Ranking.week_start(monday-1) == monday-Ranking.WEEK,"KST Sunday")
	var runs := []
	for row in [[1,50,2,-1,true,"normal"],[1,15,1,1,true,"normal"],[1,13,0,2,true,"normal"],
			[2,15,0,2,true,"alcohol"],[3,15,0,1,true,"missed_target"],
			[4,99,0,1,false,"normal"],[5,88,0,1,true,"quit"]]:
		runs.append({"id":row[0],"delivered":row[1],"misses":row[2],"ended":monday+row[3],"settled":row[4],"reason":row[5]})
	var weekly := Ranking.snapshot(runs,true,monday+100)
	check(weekly.size() == 3 and weekly[0].id == 3 and weekly[1].id == 2,"eligible tie break")
	check(weekly[2].delivered == 15 and Ranking.snapshot(runs,false,monday+100)[0].delivered == 50,"best by period")
