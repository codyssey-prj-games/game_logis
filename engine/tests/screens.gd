extends "res://tests/flow.gd"

var lobby: Control


func take(id: String) -> void:
	if capture:
		await RenderingServer.frame_post_draw
		var filename := "res://.godot/qa/" + id + ".png"
		check(get_viewport().get_texture().get_image().save_png(filename) == OK,id)


func press(path: String) -> void:
	var button: Control = app.page.get_node(path)
	await click(button)


func option(index := 0) -> void:
	await press("Options/Card/Option%d" % index)


func _ready() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	AppState.settings = Store.new(test_path + "_settings.json")
	await launch()
	app.gate.started -= 5150
	await get_tree().process_frame
	app.modal.get_node("Input").text = "유잭맨"
	await click(app.modal.get_node("Confirm"))
	lobby = app.lobby
	await click(lobby.get_node("Badge"))
	await take("badge")
	await press("Help")
	check(app.page.popup != null, "promotion help")
	await click(lobby.get_node("Sound"))
	check(not AppState.muted and app.page.popup != null,"help intercepts input")
	await option()
	await press("Enlarge")
	await take("zoom")
	await option()
	check(app.page.popup == null and app.page.name == "Badge","QR close")
	await press("PickPhoto")
	var grid_content: Control = app.page.popup.get_node("Card/GridScroll/GridContent")
	check(grid_content.has_node("Photo_1A") and not grid_content.get_node("Photo_1A").disabled and grid_content.has_node("Photo_2A") and grid_content.get_node("Photo_2A").disabled, "lv1 unlocked + locked photo slots shown")
	await click(grid_content.get_node("Photo_1B"))
	await click(app.page.popup.get_node("Card/Apply"))
	check(app.page.popup == null and AppState.player.photo_id == "1B", "photo picker apply")
	await press("Edit")
	app.modal.get_node("Input").text = "김반장"
	await click(app.modal.get_node("Confirm"))
	check(app.modal.visible and AppState.player.name == "유잭맨","rename duplicate")
	app.modal.get_node("Input").text = "야간조장"
	await click(app.modal.get_node("Confirm"))
	check(not app.modal.visible and lobby.get_node("Nickname").text == "야간조장","rename")
	check(app.page.get_node("Edit").text.contains("야간조장"),"badge sync")
	await press("Close")
	await click(lobby.get_node("Badge"))
	await click(lobby.get_node("Sound"))
	check(app.page == null and not AppState.muted,"outside tap closes badge only")
	await click(lobby.get_node("Locker"))
	await take("locker")
	await press("Level")
	check(app.page.popup != null, "locker level limit guide")
	await option()
	await press("Scroll/Grid/G02")
	check(app.page.popup != null and app.page.popup.get_node("Card/Option1").disabled, "unowned purchase modal shortage disabled")
	await option()
	await press("Scroll/Grid/G00/Info")
	check(app.page.popup != null and app.page.popup.get_node("Card/Option1").disabled, "basic glove detail disabled button")
	await option()
	await press("Scroll/Grid/G01/Info")
	check(app.page.popup != null and AppState.player.equipped_ids == ["G00"],"details")
	await option()
	await press("Scroll/Grid/G01")
	check(AppState.player.equipped_ids == ["G01"],"glove")
	await press("Scroll/Grid/G01")
	check(AppState.player.equipped_ids == ["G00"],"restore glove")
	await press("Tabs/H")
	await press("Scroll/Grid/H01")
	await press("Tabs/T")
	await press("Scroll/Grid/T01")
	check(app.page.pending == "T01","select replacement")
	app._back()
	check(app.page.pending.is_empty() and AppState.player.equipped_ids.has("H01"),"cancel replacement")
	await press("Scroll/Grid/T01")
	await press("Tabs/H")
	app.api.scenario = "gear_failure"
	await press("Scroll/Grid/H01")
	check(AppState.player.equipped_ids.has("H01") and app.page.popup != null,"gear rollback")
	await option()
	check(AppState.player.equipped_ids == ["G00","T01"],"gear retry")
	check(app.api.store.read_data().equipped_ids == ["G00","T01"],"gear persistence")
	await press("Back")
	check(AppState.player.equipped_ids == ["G00", "T01"] and not lobby.has_node("Mock"), "lobby equipment without mock label")
	await click(lobby.get_node("Settings"))
	check(not app.modal.get_node("Confirm").visible,"settings without dev button")
	await click(app.modal.get_node("Close"))
	AppState.apply_player(app.api.preview_threshold().player)
	check(AppState.player.health_pct == 29,"health preview")
	await click(lobby.get_node("Ranking"))
	await get_tree().create_timer(0.2).timeout
	await take("ranking")
	await press("Week")
	await press("All")
	await get_tree().create_timer(0.2).timeout
	check(not app.page.weekly and app.page.rows.size() == 12,"rank stale response")
	await press("CatTabs/collection")
	await get_tree().create_timer(0.2).timeout
	check(app.page.category == "collection" and app.page.get_node("AllTimeOnly").visible and not app.page.get_node("Week").visible, "ranking buyer alltime only")
	await press("Growth")
	check(app.page.name == "Growth" and app.page.popup == null, "ranking to growth")
	await press("RouteMap/Nodes/stamina_3")
	check(app.page.get_node("GoalDetail/GoalTitle").text == "근지구력" and app.page.popup == null, "growth inline detail")
	await press("Back")
	check(app.page.name == "Ranking" and app.page.category == "collection" and not app.page.weekly, "growth return preserves ranking")
	await press("CatTabs/delivery")
	await get_tree().create_timer(0.25).timeout
	check(app.page.category == "delivery" and not app.page.weekly, "ranking category period memory")
	await press("Challenge")
	check(app.modal.kind == "recover","ranking low health")
	await click(app.modal.get_node("Confirm"))
	check(app.page.name == "Pantry","ranking to pantry")
	await take("pantry")
	await click(lobby.get_node("Sound"))
	check(not AppState.muted,"pantry blocks lobby")
	app.api.scenario = "purchase_delay"
	await press("Stock/Products/snack-4")
	await press("Stock/Products/snack-4")
	app._back()
	check(app.page.busy,"locked during purchase")
	await get_tree().create_timer(1.5).timeout
	check(app.api.query_count == 1 and app.page.get_node("Toast").visible,"query same transaction with inline toast")
	check(AppState.player.health_pct == 54 and AppState.player.balance_krw == 0,"pantry v1.5 chocolate bar receipt")
	await take("pantry_toast")
	await press("Rest")
	await option(1)
	await option(1)
	await get_tree().create_timer(0.6).timeout
	check(AppState.player.health_pct == 54 and AppState.player.rests == 0,"rest failure")
	await press("Rest")
	await option(1)
	await option()
	await get_tree().create_timer(0.6).timeout
	check(AppState.player.health_pct == 84 and AppState.player.rests == 1,"rest mock")
	app.page.get_node("Stock").scroll_vertical = int(app.page.get_node("Stock/Products/snack-11").position.y)
	await get_tree().process_frame
	await press("Stock/Products/snack-11")
	check(app.page.popup != null and app.page.popup.get_node("Card/Option1").disabled,"alcohol warning shortage disabled")
	await option(0)
	check(app.page.popup == null,"alcohol warning closed")
	await press("Back")
	check(app.page.name == "Ranking" and not app.page.weekly,"return to ranking")
	await press("Challenge")
	check(app.page.name == "Brief","rank challenge")
	var fixed_line: String = app.page.get_node("Line").text
	check(app.page.get_node("Target").text == "물건 80개" and app.page.get_node("Duration").text == "120초","brief 80/120 defaults")
	await take("brief")
	app.api.scenario = "prepare_failure"
	await press("Start")
	await get_tree().create_timer(0.55).timeout
	check(app.page.get_node("FailBox").visible and not app.page.get_node("Start").visible and not app.page.started,"prepare failure inline")
	check(app.page.get_node("Line").text == fixed_line,"brief line unchanged on retry")
	await press("FailBox/Retry")
	await get_tree().create_timer(0.6).timeout
	app._back()
	check(app.page.busy and not app.page.started,"countdown lock")
	await get_tree().create_timer(3.4).timeout
	check(app.page.started and AppState.player.health_pct == 84,"preview started")
	await press("Start")
	check(app.page == null and lobby.can_process(),"return lobby")
	await take("lobby_equipped")
	var restored = app.api.bootstrap().player
	check(restored.name == "야간조장" and restored.equipped_ids == ["G00","T01"],"reload")
	check(restored.health_pct == 84 and restored.balance_krw == 0 and restored.rests == 1,"reload pantry")
	await launch("slow")
	await get_tree().create_timer(6.5).timeout
	check(app.lobby.visible and not app.title.visible and not app.title.get_node("Delay").visible,"slow transition")
	check(app.title.get_node("Percent").text == "100%" and app.title.get_node("Progress").value == 100,"slow progress")
	for suffix in ["_player.json","_settings.json"]:
		var path: String = test_path + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("SCREENS: %d/%d passed" % [checks-failed,checks])
	get_tree().quit(1 if failed else 0)
