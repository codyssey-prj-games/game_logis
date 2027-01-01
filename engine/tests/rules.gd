extends SceneTree

const Rules := preload("res://scripts/rules.gd")
const Gate := preload("res://scripts/loading_gate.gd")
const Catalog := preload("res://scripts/asset_catalog.gd")
const Store := preload("res://scripts/local_store.gd")
const Mock := preload("res://scripts/mock_api.gd")
const Data := preload("res://data/mock_catalog.gd")
const Gear := preload("res://scripts/equipment.gd")
const Ranking := preload("res://scripts/rankings.gd")
const HangulIme := preload("res://ui/hangul_ime.gd")
const ShiftRules := preload("res://scripts/shift_rules.gd")
const ApiDto := preload("res://scripts/api_dto.gd")
const ShiftJournal := preload("res://scripts/shift_journal.gd")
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
		gate.report(3000,1,1,1)
		var limit := 4000 if tap else 5000
		check(gate.shown_percent(2000) == 50, "paced fill 50")
		check(gate.shown_percent(4000) == 100, "paced fill 100 at 4s")
		check(not gate.advance(limit-1,tap), "before gate")
		check(gate.advance(limit,tap) and gate.shown_percent(limit) == 100, "at gate 100")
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
	check(Rules.valid_photo("1A", 1) and Rules.valid_photo("1C", 1) and not Rules.valid_photo("2A", 1), "photo level gate")
	check(Rules.valid_photo("2C", 2) and Rules.valid_photo("6C", 6) and not Rules.valid_photo("1D", 6) and not Rules.valid_photo("0A", 6), "photo format")
	check(Rules.lobby_pose(29, 5000, 5000, 1000) == "lobby.p01", "pose p01 priority")
	check(Rules.lobby_pose(30, 5000, 5000, 1000) == "lobby.p02", "pose p02 priority")
	check(Rules.lobby_pose(30, 0, 5000, 1000) == "lobby.p03", "pose p03 idle")
	check(Rules.lobby_pose(30, 0, 1000, 1000) == "lobby.room", "pose default")
	var assets := Catalog.new()
	assets.prepare()
	check(assets.missing.has("lobby.hero") and assets.texture("lobby.hero") == null, "missing")
	for new_id: String in [
		"outbound.ui_boost_indicator_x2",
		"outbound.icon_dock_shape_01", "outbound.icon_dock_shape_04",
		"outbound.icon_box_shape_01", "outbound.icon_box_shape_04",
	]:
		check(assets.paths.has(new_id), "v2.10 asset registered: " + new_id)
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
	_hangul_ime()
	_shift_rules()
	_api_and_precision()
	_audio_assets()
	print("RULES: %d/%d passed" % [total-errors,total])
	quit(1 if errors else 0)


func _gear() -> void:
	check(Data.GEAR.size() == 54 and Data.TYPES.size() == 5 and Data.GEAR_TRIAL.size() == 54,"catalog 54 items all priced")
	var ordered_count := 0
	for t: String in Data.GEAR_ORDER:
		ordered_count += Data.GEAR_ORDER[t].size()
	check(ordered_count == 54 and Data.GEAR_ORDER["T"].size() == 18,"gear order 54 items / 18 tools")
	for tid: String in ["T12", "T14", "T15", "T16", "T18"]:
		check(Data.GEAR.has(tid) and Data.gear_price(tid) != null and Data.gear_amount(tid) != null,"decided tool " + tid)
	check(Data.gear_unlock_level("H00") == 2 and Data.gear_unlock_level("H08") == 6 and Data.gear_unlock_level("T18") == 1, "gear unlock levels")
	for level in range(1,7):
		check(Gear.limit(level) == [2,2,3,3,4,4][level-1],"level limit")
	check(not Gear.valid(["F01"],2),"mandatory gloves")
	check(not Gear.valid(["G00","G01"],4),"one glove")
	check(Gear.change(["G00","F01"],1,"F02").ids == ["G00","F02"],"same slot swap")
	check(Gear.change(["G00","F01"],1,"T01","G00").error == "limit","protected glove")
	check(Gear.change(["G00","T01"],3,"T02").ids.size() == 3,"two tools")
	check(Gear.totals(["T01","T02"],{"T01":2,"T02":1})["적재량 증가"] == 3,"aggregate")
	check(Gear.totals(["T01","T02"],{"T01":2})["적재량 증가"] == null,"unknown amount")
	check(Gear.time_bonus(["G00", "H01", "F02"]) == 4,"time bonus sum")
	check(Gear.stamina_bonus(["G05", "S05"]) == 24,"stamina bonus cap 24")
	check(Gear.capacity_bonus(["G00", "T04", "T05"]) == 6,"capacity bonus cap 6")
	check(Data.SHIFT.target == 80 and Data.SHIFT.duration == 120,"shift default 80/120")
	check(Data.SHIFT.first_target == 20 and Data.SHIFT.first_duration == 30,"shift first 20/30")
	check(Data.SHIFT.second_target == 15 and Data.SHIFT.second_duration == 30,"shift second 15/30")
	var s1 := Data.shift_plan({"first_shift": true})
	var s2 := Data.shift_plan({"first_shift": false, "completed_shifts": 1})
	var s3 := Data.shift_plan({"first_shift": false, "completed_shifts": 2})
	check(s1.stage == 1 and s1.mode == "분류왕" and s1.target == 20 and s1.duration == 30,"shift stage 1")
	check(s2.stage == 2 and s2.mode == "물류왕" and s2.target == 15 and s2.duration == 30,"shift stage 2")
	check(s3.stage == 3 and s3.mode == "통합 근무" and s3.target == 80 and s3.duration == 120,"shift stage 3")
	check(Data.BOSSES.size() == 6 and Data.boss_for_level(1).name == "김반장" and Data.boss_for_level(4).name == "정과장" and Data.boss_for_level(6).name == "황회장","6 bosses")
	check(Data.LINES.size() == 18,"brief lines")


func _transactions(store: RefCounted) -> void:
	_employee_no()
	var api := Mock.new()
	api.store = store
	api.bootstrap()
	api.register("검사계정")
	check(Data.PRODUCTS.size() == 20,"product count")
	var priced := 0
	for id: String in Data.PRODUCTS:
		if Data.PRODUCTS[id].price != null:
			priced += 1
	check(priced == 20,"all 20 trial snacks priced")
	api.profile.health_pct = 95
	api.profile.balance_krw = 6000
	api.scenario = "purchase_failure"
	check(api.purchase("snack-4","a").has("error") and api.profile.balance_krw == 6000,"atomic failure")
	var receipt := api.purchase("snack-4","b")
	check(receipt.player.health_pct == 100 and receipt.player.balance_krw == 0,"cap and exact price")
	check(api.purchase("snack-4","b") == receipt,"idempotent")
	check(api.purchase("snack-1","c").has("error"),"full free water blocked")
	api.profile.health_pct = 30
	check(api.purchase("snack-1","c2").has("error"),"water blocked at 30%")
	api.profile.health_pct = 12
	api.profile.balance_krw = 2499
	check(api.purchase("snack-2","d").has("error"),"insufficient")
	# Free water 3 steps (10 -> 4 -> 1.6) then water_limit, then emergency water when rests=5 & balance<2500
	check(api.purchase("snack-1","w1").player.health_pct == 22,"free water step 1: 12->22")
	check(api.purchase("snack-1","w2").player.health_pct == 26,"free water step 2: 22->26")
	check(api.purchase("snack-1","w3").player.health_pct == 27,"free water step 3: 26->27.6 (floor 27)")
	check(api.purchase("snack-1","w4").error == "water_limit","fourth water blocked while rest ads left")
	api.profile.rests = 5
	check(api.water_state().emergency_available,"emergency water available when hp<30, water=0, rests=5, low balance")
	var em := api.purchase("snack-1","w_em")
	check(em.has("player") and em.player.health_pct == 30 and bool(em.emergency),"emergency water restores to 30%")
	api.profile.health_pct = 10
	check(not api.water_state().emergency_available and api.purchase("snack-1","w_em2").error == "water_limit","emergency water once per day")
	api.profile.balance_krw = 12500
	var alc := api.purchase("snack-11","alc1")
	check(alc.has("player") and alc.player.health_pct == 55 and alc.player.alcohol_risk,"alcohol purchase +45% & risk")
	api.profile.health_pct = 5
	api.profile.rests = 0
	api.profile.balance_krw = 19
	check(api.rest(10,"cancel","f").has("error") and api.profile.rests == 0,"cancel ad")
	for i in 5:
		check(api.rest(10,"success",str(i)).player.rests == i+1,"reward")
	check(api.rest(10,"success","4").player.rests == 5,"duplicate reward")
	check(api.rest(10,"success","5").has("error"),"sixth blocked")
	var saved: Dictionary = api.bootstrap().player
	check(saved.rests == 5 and saved.health_pct == 55 and saved.balance_krw == 19 and saved.alcohol_risk,"persist state")
	check(api.select_photo("2A").has("error"), "photo locked")
	api.scenario = "photo_failure"
	check(api.select_photo("1B").has("error") and api.profile.photo_id == "1A", "photo save failure")
	var picked := api.select_photo("1C")
	check(picked.player.photo_id == "1C" and api.bootstrap().player.photo_id == "1C", "photo persist")
	# Gear purchase & unlock_level rules (DECISIONS.md #6)
	check(api.buy_gear("H00").error == "locked", "level-gated gear H00 blocked at Lv.1")
	check(api.buy_gear("G02").error == "insufficient", "gear insufficient balance")
	check(api.buy_gear("G00").error == "owned", "gear already owned")
	api.profile.balance_krw = 25000
	api.scenario = "gear_buy_failure"
	check(api.buy_gear("G02").error == "save" and api.profile.balance_krw == 25000 and not api.profile.owned_ids.has("G02"), "gear buy rollback")
	var bought := api.buy_gear("G02")
	check(bought.has("player") and bought.player.balance_krw == 2000 and bought.player.owned_ids.has("G02"), "gear buy success")
	check(api.bootstrap().player.owned_ids.has("G02"), "gear buy persist")
	# Google account link / restore / delete (DECISIONS.md #8)
	var linked := api.link_google("test@gmail.com")
	check(linked.has("player") and bool(linked.player.google_linked), "google link")
	check(api.delete_account("WRONG").has("error"), "delete requires DELETE confirm")
	var deleted := api.delete_account("DELETE")
	check(bool(deleted.get("deleted", false)) and not bool(api.profile.registered), "account delete clears profile")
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


func _hangul_ime() -> void:
	# Replays '안녕하새야' composition sequence when OS drops committed syllables.
	var seq := ["ㅇ", "아", "안", "ㄴ", "녀", "녕", "ㅎ", "하", "ㅅ", "새", "생", "야", ""]
	var out := ""
	var prev := ""
	for curr: String in seq:
		out += HangulIme.infer_commit(prev, curr, false)
		prev = curr
	check(out == "안녕하새야", "hangul replay 안녕하새야")
	# Compound jongseong split: '닭' + 'ㅣ' -> '달' + '기'
	check(HangulIme.infer_commit("닭", "기", false) == "달", "compound jong split 달기")
	check(HangulIme.infer_commit("않", "하", false) == "안", "compound jong split 안하")
	# Compound vowel stays in same syllable
	check(HangulIme.infer_commit("오", "와", false) == "", "compound vowel forward")
	check(HangulIme.infer_commit("와", "오", true) == "", "compound vowel backspace")
	# Same-syllable backspace vs double-consonant start ('따따')
	check(HangulIme.infer_commit("따", "ㄸ", true) == "", "backspace to cho")
	check(HangulIme.infer_commit("따", "ㄸ", false) == "따", "double consonant commit 따따")
	check(HangulIme.infer_commit("ㅇ", "", true) == "", "backspace clears jamo")
	check(HangulIme.infer_commit("안", "", false) == "안", "finalize syllable")
	# Replays '뭐야이제잘' with Windows 11 empty-update between jongseong split pairs.
	var seq2 := ["ㅁ", "무", "뭐", "뭥", "", "야", "양", "", "이", "잊", "", "제", "젲", "", "자", "잘", ""]
	var out2 := ""
	var prev2 := ""
	var ended2 := ""
	for curr: String in seq2:
		if not ended2.is_empty():
			if curr.is_empty():
				continue
			out2 += HangulIme.infer_commit(ended2, curr, false)
			ended2 = ""
			prev2 = curr
			continue
		if curr.is_empty():
			ended2 = prev2
			prev2 = ""
			continue
		out2 += HangulIme.infer_commit(prev2, curr, false)
		prev2 = curr
	if not ended2.is_empty():
		out2 += HangulIme.infer_commit(ended2, "", false)
	check(out2 == "뭐야이제잘", "hangul replay 뭐야이제잘 with empty separator")
	# Repeated identical syllable: '나나나나나' ('난' + 'ㅏ' -> '나' + '나') vs Backspace ('난' + BS -> '나')
	var seq3 := ["ㄴ", "나", "난", "", "나", "난", "", "나", "난", "", "나", "난", "", "나", ""]
	var out3 := ""
	var prev3 := ""
	var ended3 := ""
	for curr: String in seq3:
		if not ended3.is_empty():
			if curr.is_empty():
				continue
			out3 += HangulIme.infer_commit(ended3, curr, false)
			ended3 = ""
			prev3 = curr
			continue
		if curr.is_empty():
			ended3 = prev3
			prev3 = ""
			continue
		out3 += HangulIme.infer_commit(prev3, curr, false)
		prev3 = curr
	if not ended3.is_empty():
		out3 += HangulIme.infer_commit(ended3, "", false)
	check(out3 == "나나나나나", "hangul replay 나나나나나")


func _shift_rules() -> void:
	# Stamina formula (SHIFT-05)
	check(is_equal_approx(ShiftRules.carry_stamina_cost(4, 0), 0.40), "4-item carry costs 0.40")
	check(is_equal_approx(ShiftRules.carry_stamina_cost(1, 0) * 4.0, 1.00), "4x 1-item carries cost 1.00")
	check(is_equal_approx(ShiftRules.mistake_stamina_cost(0), 0.50), "mistake costs 0.50")
	check(is_equal_approx(ShiftRules.carry_stamina_cost(4, 10), 0.36), "10% stamina reduction")
	# Wage formula (SHIFT-06: 100 delivered, target 80, 10x bundle4, 1 wrong -> 138,000)
	var w := ShiftRules.calculate_wage({
		"delivered": 100, "target": 80, "first_shift": false,
		"bundle4_count": 10, "gold_count": 0, "wrong_count": 1, "gave_up": false,
	})
	check(int(w.total) == 138000 and bool(w.goal_reached), "wage 138,000 example")
	var w_first := ShiftRules.calculate_wage({
		"delivered": 20, "target": 20, "first_shift": true,
		"bundle4_count": 0, "gold_count": 1, "wrong_count": 0, "gave_up": false,
	})
	check(int(w_first.goal_bonus) == 5000 and int(w_first.total) == 28000, "first shift goal bonus 5000 + gold 3000")
	var w_giveup := ShiftRules.calculate_wage({"delivered": 100, "target": 80, "gave_up": true})
	check(int(w_giveup.total) == 0, "give up yields 0")
	check(ShiftRules.resolve_end_reason(false, true, true, true) == "alcohol_gameover", "alcohol overrides hp zero")
	check(ShiftRules.is_metro_address("경기 수원시") and not ShiftRules.is_metro_address("부산 남구"), "metro address check")
	# v2.11 Outbound spawn interval minimum floor (rush 0.72s x boost 2x -> clamped at 0.50s)
	check(is_equal_approx(ShiftRules.outbound_spawn_interval(1.35, false), 1.35), "outbound normal interval 1.35s")
	check(is_equal_approx(ShiftRules.outbound_spawn_interval(1.35, true), 0.675), "outbound boost interval 0.675s")
	check(is_equal_approx(ShiftRules.outbound_spawn_interval(0.72, false), 0.72), "outbound rush interval 0.72s")
	check(is_equal_approx(ShiftRules.outbound_spawn_interval(0.72, true), 0.50), "outbound rush+boost clamped to 0.50s")
	# 8-direction adjacency & branching drag rules (PDF p.42)
	check(ShiftRules.is_adjacent_8(0, 1, 5) and ShiftRules.is_adjacent_8(0, 6, 5), "orthogonal & diagonal adjacent")
	check(not ShiftRules.is_adjacent_8(0, 2, 5) and not ShiftRules.is_adjacent_8(4, 5, 5), "gap and row-wrap rejected")
	check(ShiftRules.can_collect_cell([0, 1], 5, 5), "diagonal from last selected cell allowed")
	check(not ShiftRules.can_collect_cell([0, 1, 2], 5, 5), "branch jump from earlier cell rejected")
	check(not ShiftRules.can_collect_cell([15, 10, 5, 0], 16, 5), "jump back to start neighbor rejected")
	check(not ShiftRules.can_collect_cell([0, 1], 10, 5), "distant cell rejected")
	# Column gravity (PDF p.42)
	var g := ["A", "B", null, "C", "D", null]
	ShiftRules.apply_column_gravity(g, 2, 3)
	check(g[0] == null and g[2] == "A" and g[4] == "D", "col 0 drops A above D")
	check(g[1] == null and g[3] == "B" and g[5] == "C", "col 1 drops B above C")
	# Growth promotion target alignment (DECISIONS.md: 25, 100, 300, 900, 2500)
	check(int(Data.PROMOTIONS[1].target) == 25 and int(Data.PROMOTIONS[2].target) == 100 and int(Data.PROMOTIONS[3].target) == 300 and int(Data.PROMOTIONS[4].target) == 900 and int(Data.PROMOTIONS[5].target) == 2500, "PROMOTIONS 25/100/300/900/2500")
	# DECISIONS.md #1 & #2: Server-identical belt math, sorting_boards (1 golden/batch), outbound_plan (rush@10, 1 golden)
	check(ShiftRules.boosted_gap_ms(1350) == 675 and ShiftRules.boosted_gap_ms(720) == 500, "boosted gap floor 500ms")
	var b0 := {"clock_ms": 0, "remaining_ms": 1350, "boost": false}
	check(ShiftRules.belt_due_ms(b0, 1350) == 1350, "belt_due normal")
	var b1 := ShiftRules.belt_apply_boost(b0, 1350, 350, true)
	check(int(b1.remaining_ms) == 1000 and ShiftRules.belt_due_ms(b1, 1350) == 850, "belt_apply_boost mid-gap")
	var sb0 := ShiftRules.sorting_board_for(12345, 2, "integrated", 0)
	var gold_s := 0
	var fruit_s := 0
	for it: Dictionary in sb0:
		if bool(it.golden):
			gold_s += 1
		if str(it.category) == "fruit":
			fruit_s += 1
	check(sb0.size() == 20 and gold_s == 1 and fruit_s == 8, "integrated Lv.2 board: 20 items, 1 golden, 8 fruit")
	var op := ShiftRules.outbound_plan_for(12345, 120000, "integrated")
	var gold_o := 0
	for bx: Dictionary in op:
		if bool(bx.golden):
			gold_o += 1
	check(op.size() > 20 and gold_o == 1 and bool(op[10].rush) and bool(op[11].rush) and bool(op[12].rush) and not bool(op[13].rush) and int(op[13].gap_ms) == 1850, "outbound_plan rush@10 (3x720 + 1850) & 1 golden")
	# Deferred settlement / recovery flow (SHIFT-13, PDF p.53)
	var mock_path := "user://rules_mock_%d.json" % Time.get_ticks_usec()
	var m := Mock.new()
	m.store = Store.new(mock_path)
	m.bootstrap()
	m.profile.balance_krw = 5000
	m.profile.completed_shifts = 1
	m.scenario = "settle_pending"
	var p_res: Dictionary = m.settle_shift({"shift_id": "s_pend_1", "delivered": 20, "target": 20, "bundle4_count": 0, "gold_count": 0, "wrong_count": 0, "gave_up": false, "end_health_pct": 70})
	check(bool(p_res.pending) and not bool(p_res.settled) and m.has_pending_settlement(), "pending settlement defers payout")
	check(int(m.profile.balance_krw) == 5000 and int(m.profile.completed_shifts) == 1, "pending settlement does not mutate balance or shifts")
	var r_res: Dictionary = m.resolve_pending_settlement()
	check(bool(r_res.settled) and not m.has_pending_settlement() and int(m.profile.balance_krw) == 45000, "resolve pending pays 40000 once")
	var r_dup: Dictionary = m.settle_shift({"shift_id": "s_pend_1", "delivered": 20, "target": 20, "gave_up": false})
	check(int(r_dup.after_balance) == 45000 and int(m.profile.balance_krw) == 45000, "idempotent settlement by shift_id")
	# DECISIONS.md #9: ranking_status == held for <10s first 40 + result ad bonus +10,000 (3/day)
	var held_res: Dictionary = m.settle_shift({"shift_id": "s_held_1", "mode": "integrated", "delivered": 80, "target": 80, "first40_ms": 8000, "gave_up": false, "end_health_pct": 60})
	check(str(held_res.ranking_status) == "held" and not bool(held_res.new_record), "suspect <10s first40 sets ranking_status held")
	var b_claim: Dictionary = m.claim_result_bonus("s_held_1", "b_key_1")
	check(int(b_claim.reward_krw) == 10000 and int(b_claim.remaining) == 2, "result bonus pays 10000 and decrements remaining")
	var gd: Dictionary = m.growth_data()
	check(gd.branches.size() == 4 and int(gd.promotion.target) > 0, "growth_data returns 4 branches and server promotion")
	# v2.11 Ranking-only delay keeps settled payout & suppresses new_record badge; combo5_count pays +1000
	m.scenario = "ranking_pending"
	var rk_res: Dictionary = m.settle_shift({"shift_id": "s_rank_delay", "mode": "outbound_only", "delivered": 25, "target": 20, "combo5_count": 2, "max_combo": 11, "gave_up": false, "end_health_pct": 60})
	check(bool(rk_res.settled) and bool(rk_res.ranking_pending) and not bool(rk_res.new_record), "ranking delay settles payout without new_record")
	check(int(rk_res.wage.combo_bonus) == 2000 and str(rk_res.mode) == "outbound_only" and int(rk_res.max_combo) == 11, "combo5 bonus and outbound mode forwarded")
	check(is_equal_approx(ShiftRules.outbound_stamina_cost(0), 0.35), "outbound stamina cost 0.35%p per box")
	DirAccess.remove_absolute(mock_path)
	check(HangulIme.infer_commit("난", "나", true) == "", "backspace 난->나 does not commit")
	check(HangulIme.infer_commit("하", "핳", false) == "" and HangulIme.infer_commit("핳", "하", false) == "하", "repeated 하하")


func _api_and_precision() -> void:
	# Exact health_u floor display & workability threshold (300000 = 30.0000%)
	check(Rules.hp_display_pct(299999) == 29 and Rules.hp_display_pct(300000) == 30, "hp_u floor display 299999->29, 300000->30")
	check(Rules.hp_display_pct(746500) == 74 and Rules.hp_display_pct(1000000) == 100, "hp_u floor display 746500->74")
	check(not Rules.can_work_u(299999) and Rules.can_work_u(300000), "can_work_u threshold 300000")
	check(not Rules.can_work_player({"health_u": 299999, "health_pct": 29}) and Rules.can_work_player({"health_u": 300000, "health_pct": 30}), "can_work_player uses health_u")
	# Server exact integer stamina_u math
	check(ShiftRules.carry_stamina_cost_u(4, 10) == 3600, "carry_stamina_cost_u 4 items 10% disc == 3600")
	check(ShiftRules.outbound_stamina_cost_u(24) == 2660, "outbound_stamina_cost_u 24% disc == 2660")
	check(ShiftRules.mistake_stamina_cost_u(0) == 5000, "mistake_stamina_cost_u 0% disc == 5000")
	check(ShiftRules.apply_stamina_delta_u(750000, 3500) == 746500, "apply_stamina_delta_u exact")
	# UUID v4 & 43-char base64url guest credential (CSPRNG)
	var u1 := ApiDto.uuid_v4()
	var u2 := ApiDto.uuid_v4()
	var uuid_re := RegEx.new()
	uuid_re.compile("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")
	check(uuid_re.search(u1) != null and u1 != u2, "uuid_v4 format & uniqueness")
	var cred := ApiDto.guest_credential()
	var cred_re := RegEx.new()
	cred_re.compile("^[A-Za-z0-9_-]{43}$")
	check(cred.length() == 43 and cred_re.search(cred) != null, "guest_credential 43-char base64url")
	# Features ads dictionary vs flat bool
	check(not ApiDto.ad_rest_enabled({"ads": {"rest": false, "shift_bonus": true}}), "ad_rest_enabled false from dict")
	check(ApiDto.ad_bonus_enabled({"ads": {"rest": false, "shift_bonus": true}}), "ad_bonus_enabled true from dict")
	check(ApiDto.ad_rest_enabled({"ads": true}) and not ApiDto.ad_bonus_enabled({"ads": false}), "ad flags flat bool compat")
	# Player DTO normalization & MockApi health_u preservation
	var norm_p := ApiDto.normalize_player({"id": "p_1", "revision": 5, "name": "테스터", "level": 2, "health_u": 746500, "balance_krw": 5000, "alcohol_pending": true, "cumulative_delivered": 42})
	check(int(norm_p.health_u) == 746500 and int(norm_p.health_pct) == 74 and bool(norm_p.alcohol_risk) and int(norm_p.total_delivered) == 42, "normalize_player exact health_u & aliases")
	var rk_norm := ApiDto.normalize_rankings({
		"top3": [{"player_id": "p_a", "name": "에이스", "level": 3, "rank": 1, "metric_value": 12300, "unit": "ms", "is_me": true}],
		"rows": [{"player_id": "p_a", "name": "에이스", "level": 3, "rank": 1, "metric_value": 12300, "unit": "ms", "is_me": true}, {"player_id": "p_b", "name": "비", "level": 2, "rank": 4, "metric_value": 18500, "unit": "ms", "is_me": false}],
		"my_rank": {"player_id": "p_a", "name": "에이스", "level": 3, "rank": 1, "metric_value": 12300, "unit": "ms", "is_me": true},
		"next_cursor": "20",
	}, "speed")
	check(rk_norm.rows.size() == 2 and bool(rk_norm.rows[0].is_me) and str(rk_norm.rows[0].record) == "12.3초" and str(rk_norm.next_cursor) == "20", "normalize_rankings dedup & unit format")
	var res_norm := ApiDto.normalize_result({
		"status": "settled", "ranking_status": "ready",
		"player": {"id": "p_1", "revision": 6, "health_u": 712500, "balance_krw": 32000},
		"result": {
			"shift_id": "sid_1", "end_reason": "time_limit", "delivered": 20, "base_count": 20, "overtime_count": 0,
			"goal_reached": true, "misses": 0, "max_bundle": 5, "max_combo": 8, "hp_used_u": 37500, "hp_after_u": 712500,
			"new_best_categories": ["delivery"],
			"wages": {"base_krw": 20000, "goal_krw": 5000, "overtime_krw": 0, "bundle_krw": 1000, "streak_krw": 1000, "golden_krw": 3000, "penalty_krw": 0, "total_krw": 30000, "balance_before_krw": 2000, "balance_after_krw": 32000},
		},
	}, "integrated")
	check(bool(res_norm.settled) and str(res_norm.reason) == "time_up" and int(res_norm.end_health_u) == 712500 and int(res_norm.end_health_pct) == 71 and int(res_norm.wage.total) == 30000 and bool(res_norm.new_record), "normalize_result maps all fields")
	# MockApi preserves exact health_u across settle_shift (no integer rounding drift)
	var m_path := "user://rules_hpu_%d.json" % Time.get_ticks_usec()
	var m := Mock.new()
	m.store = Store.new(m_path)
	m.bootstrap()
	var sr := m.settle_shift({"shift_id": "s_hpu_1", "delivered": 10, "target": 20, "end_health_u": 746500, "gave_up": false})
	check(int(sr.player.health_u) == 746500 and int(sr.player.health_pct) == 74, "MockApi preserves exact end_health_u")
	DirAccess.remove_absolute(m_path)
	# ShiftJournal isolation, outbox, shift event ack, terminal request, delete cleanup
	var env_tag := "test_%d" % Time.get_ticks_usec()
	var j := ShiftJournal.new(env_tag)
	var auth1 := j.get_or_create_credential()
	var auth2 := j.get_or_create_credential()
	check(str(auth1.credential) == str(auth2.credential) and str(auth1.credential).length() == 43, "ShiftJournal persists credential")
	j.save_session("tok_abc", "2099-01-01T00:00:00Z", "p_test_1")
	check(str(j.read_auth().access_token) == "tok_abc" and j._account_id == "p_test_1", "ShiftJournal saves session & account")
	check(j.save_pending_op("buy_G01", u1, "/v1/gear/purchases", {"item_id": "G01"}), "ShiftJournal saves pending op")
	check(str(j.read_pending_op("buy_G01").key) == u1, "ShiftJournal reads pending op")
	j.clear_pending_op("buy_G01")
	check(j.read_pending_op("buy_G01").is_empty(), "ShiftJournal clears pending op")
	j.begin_shift("sh_1", "sh_1", "integrated", {}, {})
	j.append_shift_event("sh_1", {"seq": 1, "type": "sorting_drop", "elapsed_ms": 500})
	j.append_shift_event("sh_1", {"seq": 2, "type": "sorting_drop", "elapsed_ms": 1100})
	j.mark_events_acked("sh_1", 1)
	var sj := j.read_shift()
	check(int(sj.accepted_seq) == 1 and sj.events.size() == 1 and int(sj.events[0].seq) == 2, "ShiftJournal prunes acked events")
	j.save_terminal_request("sh_1", "finish", u2, {"end_reason": "time_limit"})
	check(str(j.read_shift().terminal_request.key) == u2, "ShiftJournal persists terminal request")
	j.clear_all_for_delete()
	check(j.read_auth().is_empty() and j.read_shift().is_empty(), "ShiftJournal clear_all_for_delete wipes all files")


func _audio_assets() -> void:
	for bid: String in ["B01", "B02", "B03"]:
		var bgm_res: Resource = ResourceLoader.load("res://assets/audio/bgm/%s.ogg" % bid)
		check(bgm_res is AudioStreamOggVorbis and (bgm_res as AudioStreamOggVorbis).loop, "%s ogg loop" % bid)
	for sid: String in ["S03", "S04", "S05", "S06", "S07", "S13", "S14", "S15", "S16", "S17", "S18", "S20", "S21", "S22", "S23", "S24", "S26", "S28", "S29", "S32"]:
		var sfx_res: Resource = ResourceLoader.load("res://assets/audio/sfx/%s.wav" % sid)
		check(sfx_res is AudioStreamWAV, "%s wav loaded" % sid)


func _employee_no() -> void:
	var path := "user://qa_employee_no.json"
	var fresh := func() -> RefCounted:
		var m := Mock.new()
		m.store = Mock.Store.new(path)
		m.bootstrap()
		return m
	DirAccess.remove_absolute(path)
	var a: RefCounted = fresh.call()
	check(a.profile.employee_no == "", "employee no empty before register")
	var no: String = a.register("검사사번").player.employee_no
	check(RegEx.create_from_string("^C-[0-9]{6}$").search(no) != null, "employee no server format")
	check(a.register("이름변경").player.employee_no == no, "employee no kept on rename")
	check(fresh.call().profile.employee_no == no, "employee no kept on restart")
	a.store.write_data({"name": "기존유저", "balance_krw": 777})
	var old: RefCounted = fresh.call()
	check(a._valid_employee_no(old.profile.employee_no) and int(old.profile.balance_krw) == 777, "existing player gets employee no")
	check(fresh.call().profile.employee_no == old.profile.employee_no, "issued employee no persists")
	old.delete_account("DELETE")
	check(old.profile.employee_no == "", "employee no cleared on delete")
	DirAccess.remove_absolute(path)
