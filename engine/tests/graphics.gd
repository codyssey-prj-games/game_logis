extends "res://tests/flow.gd"

const Catalog := preload("res://scripts/asset_catalog.gd")
const Copy := preload("res://data/copy.gd")
var folder := "res://.godot/qa/phase4g/"
var detailed := false


func snap(id: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	check(image.save_png(folder + id + ".png") == OK, id)
	print(id, " texture_bytes=", Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))


func pair(node: Button, id: String) -> void:
	for state in ["normal", "pressed", "disabled"]:
		var slot := id + ("_pressed" if state == "pressed" else "_default")
		var style := node.get_theme_stylebox(state)
		check(style is StyleBoxTexture and style.texture == app.catalog.texture(slot), slot + "/" + state)


func validate_files() -> void:
	var catalog := Catalog.new()
	catalog.prepare()
	check(catalog.paths.size() == 460 and catalog.textures.is_empty(), "lazy registration")
	check(catalog.missing == ["lobby.hero"], "only legacy standalone character omitted")
	for entry in JSON.parse_string(FileAccess.get_file_as_string(Catalog.MANIFEST)).assets:
		if not entry.local_path:
			continue
		var start := Time.get_ticks_usec()
		var tex := catalog.texture(entry.asset_id)
		var elapsed := Time.get_ticks_usec() - start
		check(tex != null and tex.get_size() == Vector2(entry.pixel_size[0], entry.pixel_size[1]), entry.asset_id)
		if tex and "/bg/" in entry.local_path:
			# Editor QA only. Compare the pre-import WebP with the GPU texture.
			var file := Image.new()
			var decoded_ok := file.load_webp_from_buffer(FileAccess.get_file_as_bytes(entry.local_path)) == OK
			var decoded := tex.get_image()
			decoded.convert(file.get_format())
			var metrics := file.compute_image_metrics(decoded, false)
			print(entry.asset_id, " load_us=", elapsed, " metrics=", metrics)
			check(decoded_ok and metrics.peak_snr > entry.q82_psnr, entry.asset_id + " decoded import comparison")
		catalog.release(entry.asset_id)
	check(catalog.textures.is_empty(), "release")
	check(catalog.dim("badge.dim") == Color.html("160f0ba6"), "badge dim")
	var missing := Button.new()
	check(not preload("res://ui/skin.gd").image_button(missing, catalog, "absent"), "fallback")
	missing.free()


func _ready() -> void:
	var px := DisplayServer.window_get_size()
	folder += "%dx%d/" % [px.x, px.y]
	detailed = "--all" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	AppState.settings = Store.new(test_path + "_settings.json")
	var start := Time.get_ticks_msec()
	await launch("timeout")
	print("startup_ms=", Time.get_ticks_msec() - start, " pixels=", px)
	await get_tree().create_timer(0.3).timeout
	var title: Control = app.title
	var lobby: Control = app.lobby
	var modal: Control = app.modal
	check(app.art.canvas.size.is_equal_approx(app.size / app.get_node("Stage").scale), "viewport fill")
	check(title.logo_texture == app.catalog.texture("title.logo"), "logo")
	check(title.get_node("Logo").scale == Vector2.ONE, "stamp")
	check(title.get_node("Sound").get_theme_stylebox("normal").texture == app.catalog.texture("title.sound_on"), "speaker")
	await click(title.get_node("Sound"))
	check(title.get_node("Sound").get_theme_stylebox("normal").texture == app.catalog.texture("title.sound_off"), "muted")
	await click(title.get_node("Sound"))
	app.catalog.release("title.cut")
	for cut in range(1, 7 if detailed else 2):
		app.art.prepare(app.catalog, cut)
		await snap("intro%d" % cut)
		check(app.catalog.textures.has("title.cut%02d" % cut), "selected cut")
		app.catalog.release("title.cut")
	app.art.prepare(app.catalog, app.cut)
	title.get_node("Delay").text = Copy.STALL.back()
	app.gate.last_progress -= 5100
	await snap("delay")
	check(title.get_node("Delay").visible and app.catalog.textures.has("title.cut%02d" % app.cut), "delay pill with background")
	app.gate.started -= 15100
	await snap("retry")
	pair(modal.get_node("Confirm"), "title.retry")
	await click(modal.get_node("Confirm"))
	for i in 3:
		await get_tree().process_frame
	app.gate.started -= 5100
	await snap("name")
	pair(modal.get_node("Confirm"), "title.confirm")
	check(modal.get_node("Confirm").text.is_empty(), "labeled confirm no duplicate text")
	check(lobby.modulate.a == 0 and modal.kind == "name", "registration backdrop")
	modal.get_node("Input").text = "유잭맨"
	await click(modal.get_node("Confirm"))
	lobby.get_node("Bubble").text = Copy.ENTRY[1]
	await snap("lobby")
	for id in ["Locker", "Pantry", "Badge", "Settings"]:
		check(not lobby.get_node("Bubble").get_global_rect().intersects(lobby.get_node(id).get_global_rect()), "speech clear " + id)
	var depart: Button = lobby.get_node("Depart")
	depart.disabled = true
	await click(depart)
	check(app.page == null and depart.get_draw_mode() == BaseButton.DRAW_DISABLED, "disabled ignores tap")
	depart.disabled = false
	var touch := InputEventMouseButton.new()
	touch.position = depart.get_global_rect().get_center()
	touch.button_index = MOUSE_BUTTON_LEFT
	touch.pressed = true
	get_viewport().push_input(touch, true)
	await snap("pressed")
	check(depart.get_draw_mode() == BaseButton.DRAW_PRESSED, "pressed")
	touch.pressed = false
	get_viewport().push_input(touch, true)
	await get_tree().process_frame
	check(app.page != null and app.page.name == "Brief", "release opens brief")
	app._back()
	await get_tree().process_frame
	check(app.catalog.textures.has("lobby.room") and app.catalog.textures.keys().filter(
			func(id): return id.begins_with("title.cut")).is_empty(), "one background")
	for id in ["Locker", "Pantry"]:
		pair(lobby.get_node(id), "lobby." + id.to_lower())
		check(lobby.get_node(id).text.is_empty(), "labeled tag " + id)
	check(not lobby.get_node("Help").visible, "lobby help removed v1.9")
	check(lobby.get_node("Depart").text.is_empty(), "labeled depart")
	for id in ["Badge", "Sound", "Ranking", "Settings", "Locker", "Pantry", "Depart", "Bubble"]:
		var rect: Rect2 = lobby.get_node(id).get_global_rect()
		check(Rect2(Vector2.ZERO, app.size).encloses(rect), "safe " + id)
	check(lobby.get_node("Bubble").mouse_filter == Control.MOUSE_FILTER_IGNORE, "nonblocking")
	lobby.get_node("Bubble").hide()
	await snap("ready")
	await click(lobby.get_node("Settings"))
	await snap("settings")
	await click(modal.credits_btn)
	await snap("credits")
	check(modal.kind == "credits" and "ACE Music (https://acemusic.ai)" in modal.get_node("Message").text, "credits shows music license")
	await click(modal.get_node("Confirm"))
	check(modal.visible and modal.kind == "settings", "credits returns to settings")
	await click(modal.get_node("Close"))
	await click(lobby.get_node("Badge"))
	var badge: Control = app.page
	check(badge.name == "Badge" and badge.get_node("Card").get_theme_stylebox("panel").texture == app.catalog.texture("badge.panel"), "badge")
	pair(badge.get_node("Close"), "badge.close")
	pair(badge.get_node("Help"), "badge.help")
	await snap("badge")
	await click(badge.get_node("Help"))
	await snap("guide")
	await click(badge.get_node("Options/Card/Option0"))
	await click(badge.get_node("Enlarge"))
	await snap("qr")
	check(not badge.get_node("Close").visible and badge.get_node("Options/Card/Icon").texture == app.catalog.texture("badge.qr"), "sample and single close")
	await click(badge.get_node("Options/Card/Option0"))
	await click(badge.get_node("PickPhoto"))
	await snap("photo_picker")
	await click(badge.get_node("Options/Card/Option0"))
	await click(badge.get_node("Edit"))
	pair(modal.get_node("Cancel"), "badge.cancel")
	pair(modal.get_node("Confirm"), "badge.save")
	pair(modal.get_node("Close"), "badge.close")
	await snap("rename")
	await click(modal.get_node("Close"))
	check(not modal.visible and badge.get_node("Close").visible, "close rename")
	await click(badge.get_node("Edit"))
	modal.get_node("Input").text = "김반장"
	await click(modal.get_node("Confirm"))
	await snap("duplicate")
	await click(modal.get_node("Cancel"))
	for hp in [100, 30, 29, 10, 0]:
		var snapshot := AppState.player.duplicate()
		snapshot.health_pct = hp
		AppState.apply_player(snapshot)
		var state := "normal" if hp >= 30 else "warning" if hp > 10 else "critical"
		for screen in [lobby, badge]:
			var bar: ProgressBar = screen.get_node("Battery")
			var fill := bar.get_theme_stylebox("fill")
			var id: String = screen.name.to_lower() + "." + state
			check(fill is StyleBoxTexture and fill.texture == app.catalog.texture(id), id)
			check(is_equal_approx(fill.region_rect.size.x, fill.texture.get_width() * hp / 100.0), "mask")
		pair(lobby.get_node("Depart"), "lobby.start" if hp >= 30 else "lobby.charge")
		if detailed:
			await snap("hp%d" % hp)
	await click(badge.get_node("Close"))
	check(app.page == null, "close detail")
	await snap("charge")
	var long_name := AppState.player.duplicate()
	long_name.name = "가나다라마바사아"
	long_name.rank = preload("res://data/mock_catalog.gd").RANKS[3]
	long_name.level = 4
	long_name.photo_id = "4A"
	long_name.avatar_asset_id = "profile.4A"
	long_name.health_pct = 29
	AppState.apply_player(long_name)
	await snap("long")
	await click(lobby.get_node("Badge"))
	await snap("long_badge")
	await click(app.page.get_node("Close"))
	# Locker & Briefing captures (v1.5 / v1.4)
	var rich := AppState.player.duplicate(true)
	rich.health_pct = 80
	rich.balance_krw = 25000
	rich.equipped_ids = ["G00", "H01"]
	AppState.apply_player(rich)
	await click(lobby.get_node("Locker"))
	check(app.page != null and app.page.name == "Locker", "open locker")
	await snap("locker")
	await click(app.page.get_node("Scroll/Grid/G00/Info"))
	check(app.page.popup.get_node("Card/Option1").disabled, "locker G00 basic equipped disabled")
	await snap("locker_detail_basic")
	await click(app.page.get_node("Options/Card/Option0"))
	await click(app.page.get_node("Scroll/Grid/G01/Info"))
	await snap("locker_detail")
	await click(app.page.get_node("Options/Card/Option0"))
	await click(app.page.get_node("Scroll/Grid/G02/Info"))
	await snap("locker_detail_buy")
	await click(app.page.get_node("Options/Card/Option0"))
	await click(app.page.get_node("Scroll/Grid/G02"))
	await snap("locker_buy")
	await click(app.page.get_node("Options/Card/Option0"))
	await click(app.page.get_node("Back"))
	check(app.page == null, "close locker")
	await click(lobby.get_node("Depart"))
	check(app.page != null and app.page.name == "Brief", "open brief")
	check(app.page.get_node("Name").text == "정과장" and app.page.get_node("ShiftMode").text == "통합 · 분류→출고", "brief lv4 boss and shift mode")
	check(app.page.get_node("Duration").text == "122초" and app.page.get_node("TimeBonus").visible, "brief equipment bonus")
	await snap("brief")
	app.api.scenario = "prepare_failure"
	await click(app.page.get_node("Start"))
	await get_tree().create_timer(0.55).timeout
	await snap("brief_fail")
	await click(app.page.get_node("FailBox/Retry"))
	await get_tree().create_timer(0.6).timeout
	await snap("brief_cd")
	await get_tree().create_timer(3.4).timeout
	check(app.page != null and app.page.name == "Sorting", "brief launches sorting gameplay")
	# Preview piled cargo in sorting trucks
	for t_i: int in 4:
		var ck: String = app.page.CAT_KEYS[t_i]
		var items_arr: Array = app.page.CAT_ITEMS[ck]
		var sample_cnt: int = [5, 7, 4, 3][t_i]
		for k: int in sample_cnt:
			app.page._truck_counts[t_i] += 1
			app.page._add_item_to_truck_bed(t_i, items_arr[k % items_arr.size()], k)
	app.page._refresh_hud()
	await get_tree().create_timer(0.22).timeout
	await snap("sorting")
	# 드래그 뭉침·트럭 강조가 보이고, 드래그 도중 일시정지하면 남지 않는지 확인
	var srt: Control = app.page
	for g_i: int in srt._grid.size():
		if srt._grid[g_i] != null:
			srt._begin_drag(srt._cell_rects[g_i].get_center())
			break
	for t_i: int in 4:
		var t_pos: Vector2 = srt._truck_rects[t_i].get_center()
		srt._update_drag(t_pos)
		var c_mid: Vector2 = srt._drag_cluster.position + srt._drag_cluster.size * 0.5
		check(absf(c_mid.x - t_pos.x) < 1.0 and absf(c_mid.y - t_pos.y) < 40.0, "sorting bundle follows to truck %d" % t_i)
	check(srt._trail_line.get_point_count() == srt._drag_indices.size(), "sorting trail stays on picked cells")
	srt._update_drag(srt._truck_rects[1].get_center())
	check(srt._drag_cluster.visible and srt._hovered_truck == 1, "sorting drag shows bundle and highlights truck")
	await snap("sorting_drag")
	await click(app.page.get_node("Hud/Pause"))
	check(app.page._pause_overlay.visible, "sorting pause shutter opens")
	check(not srt._drag_cluster.visible and srt._hovered_truck == -1 and srt._truck_nodes[1].scale == Vector2.ONE, "sorting pause clears drag bundle and truck highlight")
	await snap("pause_shutter")
	await click(app.page._pause_overlay.get_node("PauseCard/GiveUp"))
	await snap("pause_confirm")
	app.page._pause_overlay.visible = false
	app.page._paused = false
	# Test real integrated Sorting -> truck-wipe handoff -> Outbound layout (capture mid-transition beat too!)
	app._handoff_to_outbound({
		"shift_id": "qa_out_1", "mode": "integrated", "from_handoff": true, "target": 80,
		"duration": 90.0, "health_pct": 82.0, "delivered": 40,
		"bundle4_count": 6, "gold_count": 2, "wrong_count": 1, "max_bundle": 5, "used_health": 8.4,
	})
	await get_tree().create_timer(0.62).timeout
	await snap("handoff_wipe")
	await get_tree().create_timer(0.95).timeout
	check(app.page != null and app.page.name == "Outbound", "open outbound gameplay via handoff")
	check(app.page._hud.position.y <= 30.0 and is_equal_approx(float(app.page._bay_xs[0]) + float(app.page._bay_xs[1]), 720.0), "outbound handoff preserves exact HUD & symmetric truck layout")
	check(app.page.get_node_or_null("BoostIndicator") != null, "outbound has boost indicator")
	check(app.page.get_node_or_null("Truck_metro/DockShape0") != null and app.page.get_node_or_null("Truck_other/DockShape1") != null, "outbound trucks have cab dock shapes")
	app.page._starting_cd = false
	app.page._cd_wrap.hide()
	# Verify v2.11 separated x2 boost + multi-touch immediate direction switch + dock exclusion
	var ob: Control = app.page
	var sw0: bool = ob._switch_left
	ob._handle_pointer(0, true, ob._boost_badge.position + ob._boost_badge.size * 0.5)
	check(ob._boost_active and ob._switch_left == sw0, "outbound boost press activates without switching")
	ob._handle_pointer(1, true, Vector2(360.0, ob._fork_y - 120.0))
	check(ob._switch_left != sw0 and ob._boost_active, "outbound multitouch belt tap switches immediately while boosting")
	var sw1: bool = ob._switch_left
	ob._handle_pointer(2, true, Vector2(360.0, ob._truck_base_y + 40.0))
	check(ob._switch_left == sw1, "outbound truck area tap ignored for switching")
	ob._handle_pointer(0, false, ob._boost_badge.position + ob._boost_badge.size * 0.5)
	check(not ob._boost_active, "outbound boost release stops acceleration")
	ob._switch_left = true
	ob._sync_switch_visuals(true)
	app.page._set_boost(true)
	app.page._spawn_box("서울 마포구", true, true, app.page._belt_top_y + 280.0)
	var chute_box: Dictionary = app.page._boxes[0]
	app.page._resolve_box_at_fork(chute_box)
	chute_box.t = 0.50
	for k: int in 6:
		app.page._box_arrived_at_truck({"ok": true, "routed_left": true, "gold": k == 4, "shape_id": 1 if k % 2 == 0 else 2})
	for k: int in 4:
		app.page._box_arrived_at_truck({"ok": true, "routed_left": false, "gold": k == 3, "shape_id": 3 if k % 2 == 0 else 4})
	app.page._show_feedback(true, "+1개 · 5연속!\n+₩1,000")
	await get_tree().create_timer(0.10).timeout
	await snap("outbound")
	app.page._delivered = 85
	app.page._finish_shift("time_up", false)
	await get_tree().create_timer(0.55).timeout
	check(app.page != null and app.page.name == "Result", "open result receipt")
	await snap("result")
	app._on_shift_finished({
		"shift_id": "qa_alc_1", "delivered": 12, "target": 80, "bundle4_count": 0, "gold_count": 0,
		"wrong_count": 1, "max_bundle": 2, "end_health_pct": 65.0, "used_health": 6.0,
		"reason": "alcohol_gameover", "gave_up": false, "alcohol_consumed": true, "elapsed_sec": 22.0,
	})
	await get_tree().create_timer(0.55).timeout
	await snap("result_alcohol")
	app.api.scenario = "settle_pending"
	app._on_shift_finished({
		"shift_id": "qa_pend_1", "delivered": 40, "target": 80, "bundle4_count": 2, "gold_count": 1,
		"wrong_count": 0, "max_bundle": 5, "end_health_pct": 72.0, "used_health": 8.0,
		"reason": "time_up", "gave_up": false, "alcohol_consumed": false, "elapsed_sec": 120.0,
	})
	await get_tree().create_timer(0.25).timeout
	check(app.page.get_node_or_null("PendingModal") != null, "result shows pending modal on delay")
	await snap("result_pending")
	await click(app.page.get_node("PendingModal/ReCheckBtn"))
	await get_tree().create_timer(0.6).timeout
	check(app.page.get_node_or_null("PendingModal") == null and app.page.get_node_or_null("Receipt") != null, "recheck resolves into receipt")
	# v2.11 #6: Outbound-only receipt + ranking delay + Pantry recovery returns to same receipt updating only CTA
	var bal_before_low := int(app.api.profile.balance_krw)
	app.api.scenario = "ranking_pending"
	app._on_shift_finished({
		"shift_id": "qa_low_pantry_ret", "mode": "outbound_only", "delivered": 20, "target": 20,
		"bundle4_count": 0, "combo5_count": 1, "gold_count": 0, "wrong_count": 0,
		"max_bundle": 0, "max_combo": 9, "end_health_pct": 20.0, "used_health": 10.0,
		"reason": "time_up", "gave_up": false, "alcohol_consumed": false, "elapsed_sec": 30.0,
	})
	await get_tree().create_timer(0.25).timeout
	var res_page: Control = app.page
	var bal_after_low := int(app.api.profile.balance_krw)
	check(res_page.name == "Result" and res_page.get_node_or_null("Receipt/RankingPending") != null, "result shows ranking pending pill")
	check(res_page.get_node("Receipt/Stat1/K").text == "최대 연속" and not res_page._cta_can_work, "outbound-only omits max_bundle and low hp shows pantry cta")
	await click(res_page.get_node("PrimaryCta"))
	await get_tree().process_frame
	check(app.page != null and app.page.name == "Pantry" and app.suspended == res_page, "result->pantry suspends same receipt")
	await click(app.page.get_node("Stock/Products/snack-1"))
	await get_tree().create_timer(0.85).timeout
	check(int(AppState.player.health_pct) == 30, "pantry water recovers to 30%")
	await click(app.page.get_node("Back"))
	await get_tree().process_frame
	check(app.page == res_page and res_page._cta_can_work and int(app.api.profile.balance_krw) == bal_after_low and bal_after_low > bal_before_low, "pantry return restores same receipt with updated cta and no re-settle")
	await click(app.page.get_node("LobbyBtn"))
	check(app.page == null, "close result to lobby")
	# Pantry v1.5 captures (Design vending UI + chute toast + alcohol & rest modals)
	app.api.profile.health_pct = 25
	app.api.profile.balance_krw = 25000
	AppState.apply_player(app.api.profile)
	await click(lobby.get_node("Pantry"))
	check(app.page != null and app.page.name == "Pantry", "open pantry")
	check(app.page.get_node_or_null("Stock/Products/snack-1/WaterBadge") != null, "pantry water card has WaterBadge")
	await snap("pantry")
	await click(app.page.get_node("Stock/Products/snack-4"))
	await get_tree().create_timer(0.85).timeout
	check(app.page.get_node("Toast").visible and AppState.player.health_pct == 38, "pantry toast recovery")
	await snap("pantry_toast")
	await click(app.page.get_node("Rest"))
	await snap("pantry_rest")
	await click(app.page.get_node("Options/Card/Option2"))
	app.page.get_node("Stock").scroll_vertical = int(app.page.get_node("Stock/Products/snack-11").position.y)
	await get_tree().process_frame
	await click(app.page.get_node("Stock/Products/snack-11"))
	await snap("pantry_alcohol")
	await click(app.page.get_node("Options/Card/Option1"))
	await get_tree().create_timer(0.85).timeout
	check(app.page.get_node("AlcoholHeaderChip").visible, "pantry alcohol header chip visible")
	await snap("pantry_alcohol_banner")
	await click(app.page.get_node("Back"))
	check(app.page == null, "close pantry")
	# Ranking v2.1 & GrowthTree v1.4 captures
	await click(lobby.get_node("Ranking"))
	await get_tree().create_timer(0.25).timeout
	check(app.page != null and app.page.name == "Ranking", "open ranking")
	await snap("ranking")
	await click(app.page.get_node("CatTabs/collection"))
	await get_tree().create_timer(0.2).timeout
	check(app.page.get_node("AllTimeOnly").visible and not app.page.get_node("Week").visible, "ranking collection alltime only")
	await snap("ranking_buyer")
	await click(app.page.get_node("Growth"))
	check(app.page != null and app.page.name == "Growth", "open growth from ranking")
	await snap("growth")
	await click(app.page.get_node("RouteMap/Nodes/stamina_3"))
	check(app.page.get_node("GoalDetail/GoalTitle").text == "근지구력", "growth node select")
	await click(app.page.get_node("Back"))
	check(app.page != null and app.page.name == "Ranking" and app.page.category == "collection", "growth return restores ranking")
	var prev_hp := int(AppState.player.get("health_pct", 100))
	AppState.player.health_pct = 20
	AppState.player_changed.emit()
	await click(app.page.get_node("Challenge"))
	var low_hp: Control = app.page.get_node_or_null("LowHpModal")
	check(low_hp != null and low_hp.visible, "ranking low hp modal")
	await snap("ranking_low_hp")
	await click(low_hp.get_node("Card/Close"))
	AppState.player.health_pct = prev_hp
	AppState.player_changed.emit()
	await click(app.page.get_node("Back"))
	check(app.page == null, "close ranking")
	if detailed:
		validate_files()
	print("GRAPHICS: %d/%d passed" % [checks-failed, checks])
	get_tree().quit(1 if failed else 0)
