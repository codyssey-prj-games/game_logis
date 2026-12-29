extends Node

const Main := preload("res://scenes/main.tscn")
const Store := preload("res://scripts/local_store.gd")
const Gate := preload("res://scripts/loading_gate.gd")
var checks := 0
var failed := 0
var capture := false
var app
var test_path := "user://qa_%d" % Time.get_ticks_usec()


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failed += 1
		push_error("FAIL " + label)


func shot(id: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/qa/"))
		var image := get_viewport().get_texture().get_image()
		check(image.save_png("res://.godot/qa/" + id + ".png") == OK, id)


func click(node: Control) -> void:
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = node.get_global_transform() * (node.size / 2)
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		get_viewport().push_input(mouse, true)
		await get_tree().process_frame


func launch(mode := "") -> void:
	if app:
		app.queue_free()
		await get_tree().process_frame
	app = Main.instantiate()
	app.api.store = Store.new(test_path + "_player.json")
	app.api.scenario = mode
	add_child(app)
	for i in 5:
		await get_tree().process_frame


func _ready() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	AppState.settings = Store.new(test_path + "_settings.json")
	await launch()
	await get_tree().create_timer(0.42).timeout
	await shot("title")
	check(app.title.visible and app.gate.percent == 100 and app.gate.shown_percent(Time.get_ticks_msec()) < 100, "ready title")
	await click(app.title)
	check(app.title.visible, "early click")
	await click(app.title.get_node("Sound"))
	check(AppState.muted and AudioServer.is_bus_mute(0), "title sound")
	app.gate.started -= 4650
	await get_tree().create_timer(0.45).timeout
	var modal = app.modal
	var lobby = app.lobby
	var field: LineEdit = modal.get_node("Input")
	var submit: Button = modal.get_node("Confirm")
	await shot("registration")
	check(modal.kind == "name" and lobby.visible, "registration")
	await click(lobby.get_node("Badge"))
	app._back()
	check(modal.kind == "name" and not AppState.player.registered, "name gate")
	for invalid in ["박", "김반장", "금칙어", "abc12 34"]:
		field.text = invalid
		await click(submit)
		check(modal.visible and field.text == invalid and not AppState.player.registered, "invalid input")
	app.api.scenario = "save_failure"
	field.text = "유잭맨"
	await click(submit)
	check(modal.visible and field.text == "유잭맨" and not AppState.player.registered, "save failure")
	app.api.scenario = ""
	await click(submit)
	check(not modal.visible and AppState.player.registered, "save retry")
	check(lobby.get_node("Bubble").visible, "entry dialogue")
	await shot("lobby")
	var destinations := {"Badge":"badge", "Locker":"locker", "Pantry":"pantry", "Settings":"settings", "Ranking":"ranking"}
	for id in destinations:
		await click(lobby.get_node(id))
		var destination: String = destinations[id]
		var reached: bool = modal.kind == destination if id == "Settings" else app.page != null and app.page.name == id
		check(reached,destination)
		check(AppState.muted and not lobby.can_process(), "input blocked")
		app._back()
		await get_tree().process_frame
		check(not modal.visible and app.page == null, "back")
	for hp in [0,10,29,30,75,100]:
		var snapshot := AppState.player.duplicate()
		snapshot.health_pct = hp
		app.api.profile = snapshot
		AppState.apply_player(snapshot)
		if hp == 10:
			await get_tree().create_timer(0.28).timeout
			check(lobby.get_node("Battery").modulate.a < 1,"low blink")
		if hp > 10:
			check(lobby.get_node("Battery").modulate.a == 1,"blink cleared")
		check(lobby.get_node("Battery").value == hp and lobby.get_node("Health").text == "%d%%" % hp, "battery")
		check(lobby.active_pose == ("lobby.p01" if hp < 30 else "lobby.room"), "pose %d" % hp)
		await click(lobby.get_node("Depart"))
		check((app.page != null and app.page.name == "Brief") if hp >= 30 else modal.kind == "recover", "route %d" % hp)
		if hp < 30:
			await click(submit)
			check(app.page != null and app.page.name == "Pantry", "recover route")
		app._back()
	await get_tree().create_timer(2.05).timeout
	check(not lobby.get_node("Bubble").visible, "dialogue hidden")
	await launch("offline")
	check(app.modal.kind == "retry", "offline")
	await click(app.modal.get_node("Confirm"))
	await get_tree().process_frame
	check(app.gate.state == Gate.State.READY, "retry")
	app.gate.started -= 4050
	await click(app.title)
	check(app.lobby.visible and not app.modal.visible and AppState.player.name == "유잭맨", "restore")
	check(AppState.muted and AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "restore mute")
	await click(app.lobby.get_node("Sound"))
	check(not AppState.muted and not AudioServer.is_bus_mute(AudioServer.get_bus_index("BGM")), "unmute")
	check(app.lobby.trigger_celebration("run-1", 100000) and app.lobby.active_pose == "lobby.p02", "celebration pose")
	check(not app.lobby.trigger_celebration("run-1", 100500), "celebration once per id")
	check(app.lobby.evaluate_pose(103000) == "lobby.room", "celebration ends")
	app.lobby.last_input_at = 100000
	app.lobby.next_idle_at = 0
	check(app.lobby.evaluate_pose(110000) == "lobby.p03", "idle pose triggers")
	check(app.lobby.evaluate_pose(114000) == "lobby.room", "idle pose ends")
	app.lobby.last_input_at = 114000
	check(app.lobby.evaluate_pose(124000) == "lobby.room", "idle cooldown respected")
	await launch("update")
	check(app.modal.kind == "update" and not app.lobby.visible, "update priority")
	await launch("timeout")
	app.gate.last_progress -= 5100
	app._tick()
	check(app.title.get_node("Delay").visible, "delay")
	app.gate.started -= 15100
	app._tick()
	check(app.modal.kind == "retry", "timeout")
	await click(app.modal.get_node("Confirm"))
	await get_tree().process_frame
	app._notification(NOTIFICATION_APPLICATION_PAUSED)
	app._notification(NOTIFICATION_APPLICATION_RESUMED)
	for i in 4:
		await get_tree().process_frame
	check(app.gate.state == Gate.State.READY, "resume")
	# Outbound 50s 60fps belt continuity + misroute boost-release + pause-resume top-entry verification
	var ob: Control = load("res://scenes/outbound.tscn").instantiate()
	ob.configure({
		"shift_id": "flow_ob_sim", "mode": "outbound_only", "target": 40,
		"duration": 50.0, "total_time_ms": 50000, "health_pct": 100.0, "health_u": 1000000,
		"from_brief": true, "seed": 12345,
	})
	add_child(ob)
	var prev_y := {}
	var max_stall := 0
	var max_backjump := 0.0
	var stall_frames := {}
	var boost_released_on_miss := false
	var resume_normal_speed := true
	var resume_check_frame := -1
	var dt := 1.0 / 60.0
	for f in range(3100):
		if ob._finished:
			break
		if f == 180:
			ob._set_boost(true)
		if f == 360:
			ob._set_boost(false)
		if f == 450:
			var next_p: Dictionary = ob._get_plan_box(ob._plan_judge_idx)
			ob._switch_left = (str(next_p.get("route", "dock_01")) != "dock_01")
			ob._set_boost(true)
		if f > 450 and f < 600 and ob._wrong_count > 0 and not ob._boost_active:
			boost_released_on_miss = true
		if f == 900:
			ob._open_pause()
			ob._on_pause_resumed()
			resume_check_frame = f + 2
		if f == 1200:
			ob._set_boost(true)
		if f == 2400:
			ob._set_boost(false)
		ob._process(dt)
		if ob._finished:
			break
		var normal_dy: float = ((float(ob._fork_y) - 2.0) - (float(ob._belt_top_y) - 42.0)) / (float(ob.BELT_TRAVEL_MS) / 1000.0) * dt
		for b: Dictionary in ob._boxes:
			if b.state != "belt":
				continue
			var bid := str(b.id)
			var cur_y := float(b.y)
			if prev_y.has(bid):
				var dy := cur_y - float(prev_y[bid])
				if f == resume_check_frame and dy > normal_dy * 1.15:
					resume_normal_speed = false
				if dy < -0.5:
					max_backjump = maxf(max_backjump, -dy)
				if dy <= 0.01:
					stall_frames[bid] = int(stall_frames.get(bid, 0)) + 1
					max_stall = maxi(max_stall, int(stall_frames[bid]))
				else:
					stall_frames[bid] = 0
			prev_y[bid] = cur_y
	check(ob._plan_judge_idx >= 35, "outbound 50s judged boxes (%d)" % ob._plan_judge_idx)
	check(max_stall == 0, "outbound zero belt stall frames (got %d)" % max_stall)
	check(max_backjump < 1.0, "outbound zero belt backjump (got %.2f)" % max_backjump)
	check(boost_released_on_miss, "outbound misroute releases boost")
	check(resume_normal_speed, "outbound resume keeps normal belt speed")
	ob.queue_free()
	for suffix in ["_player.json", "_settings.json"]:
		var file: String = test_path + suffix
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	print("FLOW: %d/%d passed" % [checks-failed,checks])
	get_tree().quit(1 if failed else 0)
