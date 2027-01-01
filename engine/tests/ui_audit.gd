extends "res://tests/flow.gd"
## UI 품질 자동 검증 테스트 (/game-ui-ux & /godot-ui-control 기준)
## - 같은 팝업 내 버튼 패밀리 통일(동일 ui_btn_family, 동일 9-slice 여백, 동일 높이)
## - 카드 내부 안전 여백(상단 >= 34px, 하단 >= 42px, 좌우 >= 32px)
## - 제목-본문-버튼 간격 리듬(과다 여백 및 밀착 차단)
## - 금지된 붉은 테두리 에러 모달 패널(Briefing/Ranking) 미사용 검증
## - 화면 영역 내 포함 및 형제 컨트롤 겹침 0건 검증

const Style := preload("res://ui/skin.gd")
const BANNED_PANELS := [
	"res://assets/Briefing/ui/ui_error_modal_panel.webp",
	"res://assets/Ranking/ui/ui_low_hp_modal_panel.webp",
]
var capture_dir := ""


func _snap(filename: String) -> void:
	if capture_dir.is_empty():
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.save_png(capture_dir.path_join(filename)) == OK, "capture:" + filename)


func _card_local(card: Control, node: Control) -> Rect2:
	var c_rect := card.get_global_rect()
	var n_rect := node.get_global_rect()
	var sc := maxf(0.001, card.get_global_transform().get_scale().x)
	return Rect2((n_rect.position - c_rect.position) / sc, n_rect.size / sc)


func _card_size_logical(card: Control) -> Vector2:
	var c_rect := card.get_global_rect()
	var sc := maxf(0.001, card.get_global_transform().get_scale().x)
	return c_rect.size / sc


func _check_panel_not_banned(card: Panel, tag: String) -> void:
	var sb: StyleBox = card.get_theme_stylebox("panel")
	check(sb is StyleBoxTexture and sb.texture != null, tag + ":panel_uses_asset")
	if sb is StyleBoxTexture and sb.texture:
		var tex: Texture2D = sb.texture
		var path: String = tex.resource_path
		for banned: String in BANNED_PANELS:
			check(path != banned, tag + ":no_banned_red_panel(" + path + ")")
		check(sb.texture_margin_left <= 48.0 and sb.texture_margin_top <= 48.0 and sb.texture_margin_bottom <= 48.0,
				tag + ":panel_9slice_margin_scaled")
		check(tex.get_width() <= 700,
				"%s:panel_tex_downscaled(%d<=700)" % [tag, tex.get_width()])


func _check_button_family(buttons: Array[Button], tag: String) -> void:
	check(buttons.size() >= 1, tag + ":has_buttons")
	if buttons.is_empty():
		return
	var first_fam := ""
	var first_margins := Vector4(-1, -1, -1, -1)
	var first_h := -1.0
	for btn: Button in buttons:
		var fam := str(btn.get_meta("ui_btn_family", ""))
		check(not fam.is_empty(), tag + ":" + btn.name + ":has_family_meta")
		var sb := btn.get_theme_stylebox("normal")
		check(sb is StyleBoxTexture and sb.texture != null, tag + ":" + btn.name + ":asset_stylebox")
		var psb := btn.get_theme_stylebox("pressed")
		check(psb is StyleBoxTexture and psb.texture != null, tag + ":" + btn.name + ":pressed_asset_stylebox")
		if sb is StyleBoxTexture and psb is StyleBoxTexture:
			check(psb.texture != sb.texture, tag + ":" + btn.name + ":has_distinct_pressed_texture")
			var btex: Texture2D = sb.texture
			check(sb.texture_margin_left <= 24.0 and sb.texture_margin_top <= 24.0 and sb.texture_margin_bottom <= 20.0,
					tag + ":" + btn.name + ":btn_9slice_margin_scaled")
			check(btex.get_height() <= 84,
					"%s:%s:btn_tex_downscaled(%d<=84)" % [tag, btn.name, btex.get_height()])
		var fnt: Font = btn.get_theme_font("font")
		check(fnt != Style.DISPLAY and (fnt == null or not fnt.resource_path.contains("Jua")),
				tag + ":" + btn.name + ":gothic_font_not_jua")
		var margins := Vector4.ZERO
		if sb is StyleBoxTexture:
			margins = Vector4(sb.texture_margin_left, sb.texture_margin_top, sb.texture_margin_right, sb.texture_margin_bottom)
		var bh := btn.size.y
		if first_fam.is_empty():
			first_fam = fam
			first_margins = margins
			first_h = bh
		else:
			check(fam == first_fam, tag + ":" + btn.name + ":same_family(" + fam + "==" + first_fam + ")")
			check(margins.is_equal_approx(first_margins), tag + ":" + btn.name + ":same_9slice_margins")
			check(absf(bh - first_h) <= 1.5, tag + ":" + btn.name + ":same_height(%.1f==%.1f)" % [bh, first_h])


func _audit_modal_card(tag: String, card: Panel, top_node: Control, body_node: Control, buttons: Array[Button],
		title_node: Control = null) -> void:
	await get_tree().process_frame
	_check_panel_not_banned(card, tag)
	_check_button_family(buttons, tag)

	var vp_rect := Rect2(Vector2.ZERO, app.size)
	check(vp_rect.encloses(card.get_global_rect()), tag + ":card_in_viewport")

	var c_sz := _card_size_logical(card)
	var top_r := _card_local(card, top_node)
	var body_r := _card_local(card, body_node)
	check(top_r.position.y >= 34.0 and top_r.position.y <= 56.0,
			"%s:top_pad=%.1f" % [tag, top_r.position.y])
	check(body_r.position.x >= 32.0 and (c_sz.x - body_r.end.x) >= 32.0,
			"%s:body_x_pad=%.1f/%.1f" % [tag, body_r.position.x, c_sz.x - body_r.end.x])
	if body_node is Label:
		var lbl := body_node as Label
		check(not lbl.clip_text, tag + ":body_no_clip_text")
		check(lbl.get_visible_line_count() == lbl.get_line_count(),
				"%s:body_no_clipped_lines(%d/%d)" % [tag, lbl.get_visible_line_count(), lbl.get_line_count()])
		check(lbl.get_minimum_size().y <= lbl.size.y + 1.5,
				"%s:body_fits_min_height(%.1f<=%.1f)" % [tag, lbl.get_minimum_size().y, lbl.size.y])

	if title_node != null:
		var title_r := _card_local(card, title_node)
		var gap_tb := body_r.position.y - title_r.end.y
		check(gap_tb >= 8.0 and gap_tb <= 36.0, "%s:title_to_body_gap=%.1f" % [tag, gap_tb])

	var min_btn_top := 1e9
	var max_btn_bot := -1e9
	var btn_rects: Array[Rect2] = []
	for btn: Button in buttons:
		var br := _card_local(card, btn)
		btn_rects.append(br)
		check(vp_rect.encloses(btn.get_global_rect()), tag + ":" + btn.name + ":in_viewport")
		check(br.position.x >= 32.0 and (c_sz.x - br.end.x) >= 32.0,
				"%s:%s:x_pad=%.1f/%.1f" % [tag, btn.name, br.position.x, c_sz.x - br.end.x])
		min_btn_top = minf(min_btn_top, br.position.y)
		max_btn_bot = maxf(max_btn_bot, br.end.y)

	var gap_bb := min_btn_top - body_r.end.y
	check(gap_bb >= 18.0 and gap_bb <= 44.0, "%s:body_to_btn_gap=%.1f" % [tag, gap_bb])

	var bot_pad := c_sz.y - max_btn_bot
	check(bot_pad >= 42.0 and bot_pad <= 68.0, "%s:bottom_pad=%.1f" % [tag, bot_pad])

	# 버튼 간 겹침 0건 검사
	for i in btn_rects.size():
		for j in range(i + 1, btn_rects.size()):
			check(not btn_rects[i].intersects(btn_rects[j]),
					"%s:no_btn_overlap(%d,%d)" % [tag, i, j])


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture_dir = arg.substr("--capture=".length())
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)

	AppState.settings = Store.new(test_path + "_settings.json")
	await launch()
	await get_tree().create_timer(0.42).timeout
	app.gate.started -= 4650
	await get_tree().create_timer(0.45).timeout
	var modal: Control = app.modal
	if modal.visible and modal.kind == "name":
		modal.get_node("Input").text = "유잭맨"
		await click(modal.get_node("Confirm"))
		await get_tree().process_frame
	if app.lobby.has_node("Bubble"):
		app.lobby.get_node("Bubble").hide()

	# 1. Settings modal Google twin buttons
	await click(app.lobby.get_node("Settings"))
	await get_tree().process_frame
	var g_btns: Array[Button] = [modal.google_link_btn, modal.google_restore_btn]
	_check_button_family(g_btns, "settings_google")
	var sc_rect: Rect2 = (modal.get_node("Card") as Control).get_global_rect()
	for gb: Button in g_btns:
		check(sc_rect.encloses(gb.get_global_rect()), "settings_google:" + gb.name + ":inside_card")
	await _snap("01_settings_google.png")

	# 2. Credits modal (modal.gd single button)
	await click(modal.credits_btn)
	await _audit_modal_card("modal_credits", modal.get_node("Card"),
			modal.get_node("Kicker"), modal.get_node("Message"),
			[modal.get_node("Confirm")], modal.get_node("Heading"))
	await _snap("02_modal_credits.png")
	await click(modal.get_node("Confirm"))
	await get_tree().process_frame

	# 3. Delete confirm modal (modal.gd twin buttons, no red panel)
	await click(modal.delete_account_btn)
	await _audit_modal_card("modal_delete_confirm", modal.get_node("Card"),
			modal.get_node("Kicker"), modal.get_node("Message"),
			[modal.get_node("Cancel"), modal.get_node("Confirm")], modal.get_node("Heading"))
	await _snap("03_modal_delete_confirm.png")
	await click(modal.get_node("Cancel"))
	await get_tree().process_frame
	if modal.visible:
		await click(modal.get_node("Close"))
		await get_tree().process_frame

	# 4. Recover modal (modal.gd twin buttons, no red panel)
	modal.open("recover", "체력 충전 필요!", "체력이 30% 이상이어야 출격할 수 있어요.\n탕비실에서 체력을 회복해 주세요.",
			"탕비실로 가기", "물류왕   /   체력 부족")
	await _audit_modal_card("modal_recover", modal.get_node("Card"),
			modal.get_node("Kicker"), modal.get_node("Message"),
			[modal.get_node("Cancel"), modal.get_node("Confirm")], modal.get_node("Heading"))
	await _snap("04_modal_recover.png")
	if not capture_dir.is_empty():
		var press_btn: Button = modal.get_node("Confirm")
		var ev_down := InputEventMouseButton.new()
		ev_down.position = press_btn.get_global_transform() * (press_btn.size * 0.5)
		ev_down.button_index = MOUSE_BUTTON_LEFT
		ev_down.pressed = true
		get_viewport().push_input(ev_down, true)
		await _snap("11_modal_pressed_state.png")
		var cancel_btn: Button = modal.get_node("Cancel")
		var ev_up := InputEventMouseButton.new()
		ev_up.position = cancel_btn.get_global_transform() * (cancel_btn.size * 0.5)
		ev_up.button_index = MOUSE_BUTTON_LEFT
		ev_up.pressed = false
		get_viewport().push_input(ev_up, true)
		await get_tree().process_frame
	await click(modal.get_node("Cancel"))
	await get_tree().process_frame

	# 5. Pantry header ("탕비실" centered) + taller Rest (AD) bar + Mock AD offer() modal
	var rich := AppState.player.duplicate(true)
	rich.health_pct = 25
	rich.balance_krw = 25000
	AppState.apply_player(rich)
	await click(app.lobby.get_node("Pantry"))
	await get_tree().process_frame
	var pantry: Control = app.page
	check(pantry.get_node("Title").text == "탕비실", "pantry:title_text")
	check(pantry.get_node("Title").horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER, "pantry:title_centered")
	check(pantry.get_node("Rest").size.y >= 48.0, "pantry:rest_bar_taller(%.1f)" % pantry.get_node("Rest").size.y)
	await _snap("05_pantry_main.png")

	await click(pantry.get_node("Rest"))
	await get_tree().process_frame
	await click(pantry.get_node("Options/Card/Option0"))
	await get_tree().process_frame
	var ad_card: Panel = pantry.get_node("Options/Card")
	var ad_btns: Array[Button] = [
		ad_card.get_node("Option0"),
		ad_card.get_node("Option1"),
		ad_card.get_node("Option2"),
	]
	await _audit_modal_card("offer_mock_ad", ad_card,
			ad_card.get_node("Title"), ad_card.get_node("Body"), ad_btns, ad_card.get_node("Title"))
	await _snap("06_offer_mock_ad.png")
	pantry.dismiss()
	pantry.back()
	await get_tree().process_frame

	# 6. Locker level guide & effect guide info modals (bottom margin check!)
	await click(app.lobby.get_node("Locker"))
	await get_tree().process_frame
	var locker: Control = app.page
	locker._open_level_guide()
	var lg_card: Panel = locker.popup.get_node("Card")
	await _audit_modal_card("locker_level_guide", lg_card,
			lg_card.get_node("Title"), lg_card.get_node("Body"),
			[lg_card.get_node("Option0")], lg_card.get_node("Title"))
	await _snap("07_locker_level_guide.png")
	await click(lg_card.get_node("Option0"))
	await get_tree().process_frame

	locker._open_effect_guide(0)
	var eg_card: Panel = locker.popup.get_node("Card")
	await _audit_modal_card("locker_effect_guide", eg_card,
			eg_card.get_node("Title"), eg_card.get_node("Body"),
			[eg_card.get_node("Option0")], eg_card.get_node("Title"))
	await click(eg_card.get_node("Option0"))
	await click(locker.get_node("Back"))
	await get_tree().process_frame

	# 7. Result Bonus AD offer() modal
	app._on_shift_finished({
		"shift_id": "qa_ui_audit_1", "mode": "integrated", "delivered": 60, "target": 60,
		"bundle4_count": 3, "gold_count": 1, "wrong_count": 0, "max_bundle": 4,
		"end_health_pct": 70.0, "used_health": 10.0, "reason": "time_up",
		"gave_up": false, "alcohol_consumed": false, "elapsed_sec": 60.0,
	})
	await get_tree().create_timer(0.35).timeout
	var res: Control = app.page
	res._on_ad_bonus_pressed()
	await get_tree().process_frame
	var ba_card: Panel = res.get_node("Options/Card")
	await _audit_modal_card("offer_bonus_ad", ba_card,
			ba_card.get_node("Title"), ba_card.get_node("Body"),
			[ba_card.get_node("Option0"), ba_card.get_node("Option1")], ba_card.get_node("Title"))
	await _snap("08_offer_bonus_ad.png")
	await click(ba_card.get_node("Option1"))
	await click(res.get_node("LobbyBtn"))
	await get_tree().process_frame

	# 8. Sorting full-truck badge centered on truck rect
	if not capture_dir.is_empty():
		var hp_ok := AppState.player.duplicate(true)
		hp_ok.health_pct = 85
		AppState.apply_player(hp_ok)
		await click(app.lobby.get_node("Depart"))
		await get_tree().process_frame
		await click(app.page.get_node("Start"))
		await get_tree().create_timer(3.4).timeout
		var srt: Control = app.page
		srt._truck_counts[1] = 10
		srt._depart_truck(1)
		await get_tree().create_timer(0.18).timeout
		await _snap("09_sorting_truck_full.png")
		srt._pause_overlay.visible = false
		srt._paused = false
		srt.closed.emit()
		await get_tree().process_frame

	# 9. Ranking low-HP modal (neutral panel + twin buttons)
	await click(app.lobby.get_node("Ranking"))
	await get_tree().create_timer(0.25).timeout
	var rank: Control = app.page
	var low := AppState.player.duplicate(true)
	low.health_pct = 20
	AppState.apply_player(low)
	await click(rank.get_node("Challenge"))
	await get_tree().process_frame
	var r_card: Panel = rank.get_node("LowHpModal/Card")
	await _audit_modal_card("ranking_low_hp", r_card,
			r_card.get_node("Title"), r_card.get_node("Body"),
			[r_card.get_node("Close"), r_card.get_node("GoPantry")], r_card.get_node("Title"))
	await _snap("10_ranking_low_hp.png")
	await click(r_card.get_node("Close"))
	await click(rank.get_node("Back"))

	print("UI_AUDIT (%s): %d/%d passed" % [str(DisplayServer.window_get_size()), checks - failed, checks])
	get_tree().quit(1 if failed else 0)
