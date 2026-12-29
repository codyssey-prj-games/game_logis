extends "res://ui/page.gd"

const Dto := preload("res://scripts/api_dto.gd")

var receipt := {}
var _tall_phone := false
var _fx_time := 0.0
var _fx_items: Array = []
var _pending_status: Label
var _recheck_btn: Button
var _pending_busy := false
var _bonus_busy := false
var _animate_stamp := true
var _primary_cta: Button
var _ad_bonus_btn: Button
var _balance_lbl: Label
var _cta_can_work := true
var _stamp_tween: Tween


func configure(data: Dictionary) -> void:
	receipt = data.duplicate(true)


func build() -> void:
	var vp := get_viewport_rect().size
	_tall_phone = (vp.x / maxf(1.0, vp.y)) < 0.52
	$BgArt.draw.connect(_draw_bg)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_build_content()


func _on_viewport_resized() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	_tall_phone = (vp.x / maxf(1.0, vp.y)) < 0.52
	_animate_stamp = false
	_build_content()
	$BgArt.queue_redraw()


func _build_content() -> void:
	if _stamp_tween and _stamp_tween.is_valid():
		_stamp_tween.kill()
	_stamp_tween = null
	for c in get_children():
		if c.name not in ["Backdrop", "BgArt"]:
			c.queue_free()
	_fx_items.clear()
	if bool(receipt.get("pending", false)) or not bool(receipt.get("settled", true)):
		_build_pending_ui()
	else:
		_build_ui()


func _draw_bg() -> void:
	draw_bg_cover($BgArt, "result.bg_result_desk_3x4")


func _build_ui() -> void:
	var wage: Dictionary = receipt.get("wage", {})
	var goal_reached := bool(wage.get("goal_reached", false))
	var reason := str(receipt.get("reason", "time_up"))
	var reason_text := str(receipt.get("reason_text", "시간 마감"))
	var delivered := int(receipt.get("delivered", 0))
	var target := int(receipt.get("target", 20))
	var wrong := int(receipt.get("wrong_count", 0))
	var max_b := int(receipt.get("max_bundle", 0))
	var end_hp := int(receipt.get("end_health_pct", 75))
	var used_hp := float(receipt.get("used_health", 0.0))
	var total_pay := int(wage.get("total", 0))
	var before_bal := int(receipt.get("before_balance", 0))
	var after_bal := int(receipt.get("after_balance", before_bal + total_pay))
	var ranking_status := str(receipt.get("ranking_status", ""))
	var ranking_held := (ranking_status == "held")
	var ranking_pending := bool(receipt.get("ranking_pending", false)) or (ranking_status == "pending")
	var new_record := bool(receipt.get("new_record", false)) and not ranking_pending and not ranking_held
	var mode := str(receipt.get("mode", "integrated"))
	var max_combo := int(receipt.get("max_combo", 0))
	var gave_up := bool(receipt.get("gave_up", false))
	var bonus_ad: Dictionary = receipt.get("bonus_ad", {})
	var show_ad_bonus := (not gave_up) and Dto.ad_bonus_enabled(AppState.features) and (bool(bonus_ad.get("available", false)) or bool(bonus_ad.get("claimed", false)))

	var safe := safe_canvas()
	var top_y: float
	if show_ad_bonus:
		top_y = maxf(safe.position.y + 10.0, 40.0 if _tall_phone else 44.0)
	else:
		top_y = maxf(safe.position.y + 20.0, 80.0 if _tall_phone else 90.0)

	# --- Celebration gold FX (behind receipt if goal_reached) ---
	var fx_layer := Control.new()
	fx_layer.mouse_filter = MOUSE_FILTER_IGNORE
	put(self, fx_layer, "Fx", Rect2(0, 0, 720, 1280))
	if goal_reached and catalog:
		_build_gold_fx(fx_layer, top_y)

	# --- Top Ribbon (1240x280 -> 620x140, 1:1) ---
	var ribbon_id := "result.ui_result_ribbon_clear" if goal_reached else (
			"result.ui_result_ribbon_danger" if reason == "alcohol_gameover" else "result.ui_result_ribbon_fail")
	var ribbon := Panel.new()
	ribbon.mouse_filter = MOUSE_FILTER_IGNORE
	var rtex: Texture2D = catalog.texture(ribbon_id) if catalog else null
	if rtex:
		ribbon.add_theme_stylebox_override("panel", Style.surface(rtex))
	else:
		paint(ribbon, GOLD if goal_reached else Color("b83226"), 18)
	put(self, ribbon, "Ribbon", Rect2(50, top_y, 620, 140))
	var shortfall := maxi(0, target - delivered)
	var rtxt := "목표 달성!" if goal_reached else (
			"음주 근무 종료!" if reason == "alcohol_gameover" else ("목표 미달 (-%d개)" % shortfall if shortfall > 0 else "목표 미달"))
	var rlbl := caption(ribbon, "Label", Rect2(50, 4, 520, 102), rtxt, 48 if _tall_phone else 46, Color("fffdf0"))
	rlbl.add_theme_color_override("font_outline_color", Color("2b1e17"))
	rlbl.add_theme_constant_override("outline_size", 8)

	# --- Reason Pill (520x110 -> 280x59, 1:1) ---
	var pill := Panel.new()
	pill.mouse_filter = MOUSE_FILTER_IGNORE
	var ptex: Texture2D = catalog.texture("result.ui_result_reason_pill") if catalog else null
	if ptex:
		pill.add_theme_stylebox_override("panel", Style.surface(ptex))
	else:
		paint(pill, Color("3c2d22"), 16)
	put(self, pill, "ReasonPill", Rect2(220, top_y + 132.0, 280, 59))
	caption(pill, "Text", Rect2(10, 4, 260, 51), reason_text, 24 if _tall_phone else 22, INK)

	# --- Kraft Envelope Receipt (1480x1560 -> 668x704, slightly trimmed height when AdBonusBtn is present) ---
	var rec_y := top_y + ((196.0 if _tall_phone else 186.0) if show_ad_bonus else (220.0 if _tall_phone else 198.0))
	var rec_w := 668.0
	var rec_h := 684.0 if show_ad_bonus else 704.0
	var rec := Panel.new()
	rec.mouse_filter = MOUSE_FILTER_IGNORE
	var etex: Texture2D = catalog.texture("result.ui_result_envelope_receipt") if catalog else null
	if etex:
		rec.add_theme_stylebox_override("panel", Style.surface(etex))
	else:
		paint(rec, PAPER, 20)
	put(self, rec, "Receipt", Rect2(26, rec_y, rec_w, rec_h))

	# Top 3 stat boxes cleanly inside inner white paper (x=70..598, w=528)
	# v2.11 #6: Outbound-only shifts omit '최대 묶음' (show '최대 연속' instead)
	var stat_tex: Texture2D = catalog.texture("result.ui_result_stat_box") if catalog else null
	var mid_stat := ["최대 연속", "%d연속" % max_combo] if mode == "outbound_only" else ["최대 묶음", "%d개" % max_b]
	var stats := [
		["총 운반", "%d개" % delivered],
		mid_stat,
		["남은 체력", "%d%%" % end_hp],
	]
	var sy := 172.0
	for i: int in 3:
		var sbox := Panel.new()
		sbox.mouse_filter = MOUSE_FILTER_IGNORE
		if stat_tex:
			sbox.add_theme_stylebox_override("panel", Style.surface(stat_tex))
		else:
			paint(sbox, Color("f6ebd0"), 12)
		var bx := 70.0 + i * 180.0
		put(rec, sbox, "Stat%d" % i, Rect2(bx, sy, 168, 78))
		caption(sbox, "K", Rect2(4, 6, 160, 26), stats[i][0], 20, Color("6e553e"))
		caption(sbox, "V", Rect2(4, 32, 160, 40), stats[i][1], 26 if not _tall_phone else 28, INK)

	# Wage breakdown rows — all 7 Plan v2.11 lines inside ScrollContainer (including separate 연속 수당 & 황금 물건 수당)
	var bundle_b := int(wage.get("bundle_bonus", 0))
	var combo_b := int(wage.get("combo_bonus", 0))
	var gold_b := int(wage.get("gold_bonus", 0))
	var rows := [
		["기본 작업비 (%d개)" % int(wage.get("base_count", 0)), Rules.won(int(wage.get("base_pay", 0))), INK],
		["목표 달성 수당", ("+" + Rules.won(int(wage.get("goal_bonus", 0)))) if int(wage.get("goal_bonus", 0)) > 0 else "₩0", Color("186e56")],
		["잔업 수당 (%d개)" % int(wage.get("overtime_count", 0)), ("+" + Rules.won(int(wage.get("overtime_pay", 0)))) if int(wage.get("overtime_pay", 0)) > 0 else "₩0", Color("186e56")],
		["묶음 수당", ("+" + Rules.won(bundle_b)) if bundle_b > 0 else "₩0", Color("186e56")],
		["연속 수당", ("+" + Rules.won(combo_b)) if combo_b > 0 else "₩0", Color("186e56")],
		["황금 물건 수당", ("+" + Rules.won(gold_b)) if gold_b > 0 else "₩0", Color("186e56")],
		["오분류 차감 (%d회)" % wrong, ("-" + Rules.won(int(wage.get("wrong_penalty", 0)))) if int(wage.get("wrong_penalty", 0)) > 0 else "₩0", Color("b83226")],
	]
	var row_scroll := ScrollContainer.new()
	row_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row_scroll.mouse_filter = MOUSE_FILTER_PASS
	put(rec, row_scroll, "RowsScroll", Rect2(0, 260, rec_w, 232))
	var row_step := 33.0
	var rows_inner := Control.new()
	rows_inner.name = "RowsInner"
	rows_inner.custom_minimum_size = Vector2(rec_w, maxf(232.0, float(rows.size()) * row_step + 8.0))
	rows_inner.mouse_filter = MOUSE_FILTER_IGNORE
	row_scroll.add_child(rows_inner)
	var row_y := 4.0
	var row_font := 22 if not _tall_phone else 24
	var ref_font: Font = get_theme_default_font()
	var leader_layer := Control.new()
	leader_layer.mouse_filter = MOUSE_FILTER_IGNORE
	put(rows_inner, leader_layer, "Leaders", Rect2(Vector2.ZERO, rows_inner.custom_minimum_size))
	var leader_segs: Array = []
	for idx: int in rows.size():
		var r: Array = rows[idx]
		var ry := row_y + idx * row_step
		var kl := caption(rows_inner, "Key%d" % idx, Rect2(76, ry, 310, 34), r[0], row_font, Color("463427") if idx < rows.size() - 1 else Color("a8251e"))
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var vl := caption(rows_inner, "Val%d" % idx, Rect2(400, ry, 194, 34), r[1], row_font, r[2])
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var kw := ref_font.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, row_font).x
		var vw := ref_font.get_string_size(r[1], HORIZONTAL_ALIGNMENT_RIGHT, -1, row_font).x
		var x0 := 76.0 + kw + 14.0
		var x1 := 594.0 - vw - 14.0
		if x1 > x0 + 12.0:
			leader_segs.append([x0, x1, ry + 22.0])
	leader_layer.draw.connect(func():
		for seg: Array in leader_segs:
			var x: float = seg[0]
			var x_end: float = seg[1]
			var y: float = seg[2]
			while x < x_end:
				leader_layer.draw_circle(Vector2(x, y), 1.8, Color("b9a892"))
				x += 8.0)

	# Total payout box raised to give generous bottom margin below balance line
	var tot_y := 486.0 if show_ad_bonus else 498.0
	var tot := Panel.new()
	tot.mouse_filter = MOUSE_FILTER_IGNORE
	var ttex: Texture2D = catalog.texture("result.ui_result_total_box") if catalog else null
	if ttex:
		tot.add_theme_stylebox_override("panel", Style.surface(ttex))
	else:
		paint(tot, Color("fff1b8"), 14)
	put(rec, tot, "TotalBox", Rect2(70, tot_y, 528, 82))
	var tl := caption(tot, "Label", Rect2(22, 0, 210, 82), "오늘 입금액", 29 if not _tall_phone else 31, INK)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var tv := caption(tot, "Amount", Rect2(236, 0, 270, 82), Rules.won(total_pay), 38 if not _tall_phone else 40, Color("a85b0a"))
	tv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _animate_stamp and total_pay > 0:
		AppState.play_sfx("S32")
		tv.text = Rules.won(0)
		var ctw := tv.create_tween()
		ctw.tween_method(func(v: float): tv.text = Rules.won(int(round(v))), 0.0, float(total_pay), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var promo_d: Dictionary = receipt.get("promotion", {}) if receipt.get("promotion") is Dictionary else {}
	if _animate_stamp and (goal_reached or new_record or bool(promo_d.get("promoted", false))):
		AppState.play_sfx("S29")

	# Balance delta text + inline NEW! or '랭킹 확인 중' (held) / '랭킹 갱신 중' (pending) pill
	var show_right_tag := ranking_held or ranking_pending or (new_record and catalog != null)
	var bal_w := (390.0 if (ranking_held or ranking_pending) else 436.0) if show_right_tag else 528.0
	_balance_lbl = caption(rec, "Balance", Rect2(70, tot_y + (88.0 if show_ad_bonus else 92.0), bal_w, 42),
			"잔고  %s → %s" % [Rules.won(before_bal), Rules.won(after_bal)],
			24 if not _tall_phone else 26, Color("4a3828"))
	if ranking_held:
		var hpill := Panel.new()
		hpill.mouse_filter = MOUSE_FILTER_IGNORE
		var hstyle := Style.panel(Color("fff3dc"), 12, 2)
		hstyle.border_color = Color("b35d00")
		hpill.add_theme_stylebox_override("panel", hstyle)
		put(rec, hpill, "RankingHeld", Rect2(464, tot_y + (91.0 if show_ad_bonus else 95.0), 134, 38))
		caption(hpill, "Text", Rect2(4, 0, 126, 38), "랭킹 확인 중", 18, Color("b35d00"))
	elif ranking_pending:
		var rpill := Panel.new()
		rpill.mouse_filter = MOUSE_FILTER_IGNORE
		var rstyle := Style.panel(Color("e6f4f1"), 12, 2)
		rstyle.border_color = TEAL
		rpill.add_theme_stylebox_override("panel", rstyle)
		put(rec, rpill, "RankingPending", Rect2(464, tot_y + (91.0 if show_ad_bonus else 95.0), 134, 38))
		caption(rpill, "Text", Rect2(4, 0, 126, 38), "랭킹 갱신 중", 18, TEAL)
	elif new_record and catalog:
		var nbdg := TextureRect.new()
		nbdg.texture = catalog.texture("result.ui_badge_new_record")
		nbdg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		nbdg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		nbdg.mouse_filter = MOUSE_FILTER_IGNORE
		put(rec, nbdg, "NewBadge", Rect2(506, tot_y + (91.0 if show_ad_bonus else 95.0), 88, 38))

	# Settled red stamp at top-right corner of receipt paper — bold 252x108 (asset pre-tilted) with punchy slam
	if catalog:
		var stamp := TextureRect.new()
		stamp.texture = catalog.texture("result.ui_stamp_settled")
		stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		stamp.mouse_filter = MOUSE_FILTER_IGNORE
		put(rec, stamp, "Stamp", Rect2(432, 62, 248, 106))
		stamp.pivot_offset_ratio = Vector2(0.5, 0.5)
		stamp.rotation_degrees = 0.0
		if _animate_stamp:
			stamp.scale = Vector2(2.6, 2.6)
			stamp.modulate.a = 0.0
			var base_rec_y := rec.position.y
			_stamp_tween = stamp.create_tween()
			_stamp_tween.tween_interval(0.20)
			_stamp_tween.tween_property(stamp, "scale", Vector2(0.90, 0.90), 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			_stamp_tween.parallel().tween_property(stamp, "modulate:a", 1.0, 0.10)
			_stamp_tween.tween_callback(func():
				AppState.play_sfx("S04")
				if is_instance_valid(rec):
					var shake := rec.create_tween()
					shake.tween_property(rec, "position:y", base_rec_y + 5.0, 0.04)
					shake.tween_property(rec, "position:y", base_rec_y - 3.0, 0.04)
					shake.tween_property(rec, "position:y", base_rec_y, 0.05))
			_stamp_tween.tween_property(stamp, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# --- Bottom CTA Buttons ---
	var btn_y := rec_y + rec_h + (12.0 if show_ad_bonus else 18.0)
	_ad_bonus_btn = null
	if show_ad_bonus:
		var claimed := bool(bonus_ad.get("claimed", false))
		var avail := bool(bonus_ad.get("available", false)) and not claimed
		var rem_ad := int(bonus_ad.get("remaining", 0))
		var reward_krw := int(bonus_ad.get("reward_krw", 10000))
		_ad_bonus_btn = Button.new()
		_ad_bonus_btn.name = "AdBonusBtn"
		var has_ad_tex := catalog != null and Style.image_button(_ad_bonus_btn, catalog, "result.btn_result_ad_bonus")
		if has_ad_tex:
			_ad_bonus_btn.text = ""
		else:
			Style.button(_ad_bonus_btn, TEAL, true)
		var ad_txt := "보너스 수령 완료 (+%s)" % Rules.won(reward_krw) if claimed else (
				"광고 보고 게임 머니 +%s (%d/3)" % [Rules.won(reward_krw), rem_ad])
		if has_ad_tex:
			var ad_lbl := caption(_ad_bonus_btn, "AdLabel", Rect2(96, 0, 524, 58), ad_txt, 25 if _tall_phone else 23, Color("fffdf4") if avail else Color("dce5e2"))
			ad_lbl.add_theme_color_override("font_outline_color", Color("123b35"))
			ad_lbl.add_theme_constant_override("outline_size", 5)
		else:
			_ad_bonus_btn.text = ad_txt
		_ad_bonus_btn.disabled = not avail
		_ad_bonus_btn.pressed.connect(_on_ad_bonus_pressed)
		put(self, _ad_bonus_btn, "AdBonusBtn", Rect2(40, btn_y, 640, 62))
		btn_y += 72.0
	var cur_hp := int(AppState.player.get("health_pct", end_hp)) if not AppState.player.is_empty() else end_hp
	# Main CTA (1280x176 -> 640x88, 1:1) — updates live when returning from Pantry without re-settling
	_primary_cta = Button.new()
	_primary_cta.pressed.connect(func():
		AppState.play_sfx("S07" if _cta_can_work else "S05")
		requested.emit("brief" if _cta_can_work else "pantry"))
	put(self, _primary_cta, "PrimaryCta", Rect2(40, btn_y, 640, 88))
	_sync_primary_cta(cur_hp)

	# Secondary 2 buttons (620x156 -> 310x78, 1:1)
	var sub_y := btn_y + (96.0 if show_ad_bonus else 100.0)
	var rank_btn := Button.new()
	if catalog and Style.image_button(rank_btn, catalog, "result.btn_go_ranking"):
		rank_btn.text = ""
	else:
		Style.button(rank_btn, PAPER)
		rank_btn.text = "랭킹"
	rank_btn.pressed.connect(func():
		AppState.play_sfx("S05")
		requested.emit("ranking"))
	put(self, rank_btn, "RankingBtn", Rect2(40, sub_y, 310, 78))

	var lobby_btn := Button.new()
	if catalog and Style.image_button(lobby_btn, catalog, "result.btn_go_lobby"):
		lobby_btn.text = ""
	else:
		Style.button(lobby_btn, PAPER)
		lobby_btn.text = "로비로"
	lobby_btn.pressed.connect(func():
		AppState.play_sfx("S05", 1.0, true)
		closed.emit())
	put(self, lobby_btn, "LobbyBtn", Rect2(370, sub_y, 310, 78))


func on_resume_from_child() -> void:
	# v2.11 #6: Keep original receipt & earnings intact; update only bottom CTA (08) to current HP
	if not is_instance_valid(_primary_cta):
		return
	var fallback_hp := int(receipt.get("end_health_pct", 75))
	var cur_hp := int(AppState.player.get("health_pct", fallback_hp)) if not AppState.player.is_empty() else fallback_hp
	_sync_primary_cta(cur_hp)


func _sync_primary_cta(hp: int) -> void:
	if not is_instance_valid(_primary_cta):
		return
	_cta_can_work = Rules.can_work_player(AppState.player) if not AppState.player.is_empty() else Rules.can_work(hp)
	var main_slot := "result.btn_play_again" if _cta_can_work else "result.btn_go_pantry"
	if catalog and Style.image_button(_primary_cta, catalog, main_slot):
		_primary_cta.text = ""
	else:
		Style.button(_primary_cta, GOLD if _cta_can_work else TEAL, not _cta_can_work)
		_primary_cta.text = "형님, 한 판 더!" if _cta_can_work else "탕비실 가기"
		_primary_cta.add_theme_font_size_override("font_size", 30)


func _on_ad_bonus_pressed() -> void:
	if _bonus_busy or api == null or not api.has_method("claim_result_bonus_async"):
		return
	var bonus_ad: Dictionary = receipt.get("bonus_ad", {})
	if not bool(bonus_ad.get("available", false)) or bool(bonus_ad.get("claimed", false)):
		return
	var reward_krw := int(bonus_ad.get("reward_krw", 10000))
	var rem_ad := int(bonus_ad.get("remaining", 0))
	AppState.play_sfx("S05")
	offer("보너스 광고", "광고를 시청하고 게임 머니 %s을 받을까요?\n오늘 남은 횟수 %d회 / 3회" % [Rules.won(reward_krw), rem_ad],
			{"광고 보기": _claim_ad_bonus, "닫기": Callable()})


func _claim_ad_bonus() -> void:
	if _bonus_busy or api == null or not api.has_method("claim_result_bonus_async"):
		return
	_bonus_busy = true
	if is_instance_valid(_ad_bonus_btn):
		_ad_bonus_btn.disabled = true
	var sid := str(receipt.get("shift_id", ""))
	var res: Dictionary = await api.claim_result_bonus_async(sid, Dto.uuid_v4())
	if not is_inside_tree():
		return
	_bonus_busy = false
	if res.has("error"):
		AppState.play_sfx("S18")
		if is_instance_valid(_ad_bonus_btn):
			_ad_bonus_btn.disabled = false
		var msg := str(res.get("message", Dto.error_message(str(res.error)))) if api.is_remote() else "지금은 보너스를 받을 수 없어요."
		offer("보너스 안내", msg, {"닫기": Callable()})
		return
	AppState.play_sfx("S32")
	if res.has("player"):
		AppState.apply_player(res.player)
		receipt["after_balance"] = int(res.player.get("balance_krw", receipt.get("after_balance", 0)))
	if receipt.has("bonus_ad"):
		receipt["bonus_ad"]["claimed"] = true
		receipt["bonus_ad"]["available"] = false
		receipt["bonus_ad"]["remaining"] = int(res.get("remaining", 0))
	if is_instance_valid(_ad_bonus_btn):
		_ad_bonus_btn.disabled = true
		var ad_lbl: Label = _ad_bonus_btn.get_node_or_null("AdLabel")
		var rw := int(receipt.get("bonus_ad", {}).get("reward_krw", 10000))
		if ad_lbl:
			ad_lbl.text = "보너스 수령 완료 (+%s)" % Rules.won(rw)
			ad_lbl.add_theme_color_override("font_color", Color("dce5e2"))
		else:
			_ad_bonus_btn.text = "보너스 수령 완료 (+%s)" % Rules.won(rw)
	if is_instance_valid(_balance_lbl):
		_balance_lbl.text = "잔고  %s → %s" % [Rules.won(int(receipt.get("before_balance", 0))), Rules.won(int(receipt.get("after_balance", 0)))]


func _build_gold_fx(layer: Control, top_y: float) -> void:
	_fx_items.clear()
	var ids := ["result.fx_result_sparkle_gold", "result.fx_result_glow_orb", "result.fx_result_confetti_gold"]
	var positions := [
		Vector2(64, top_y + 40), Vector2(610, top_y + 30), Vector2(130, top_y + 170),
		Vector2(570, top_y + 160), Vector2(36, top_y + 420), Vector2(640, top_y + 450),
	]
	for idx: int in positions.size():
		var tex: Texture2D = catalog.texture(ids[idx % ids.size()])
		if not tex:
			continue
		var sp := TextureRect.new()
		sp.texture = tex
		sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sp.mouse_filter = MOUSE_FILTER_IGNORE
		put(layer, sp, "GoldFx%d" % idx, Rect2(positions[idx], Vector2(56, 56)))
		sp.pivot_offset_ratio = Vector2(0.5, 0.5)
		_fx_items.append({"node": sp, "phase": float(idx) * 1.1, "confetti": (idx % ids.size() == 2), "base": positions[idx]})


func _process(delta: float) -> void:
	if _fx_items.is_empty():
		return
	_fx_time += delta
	for item: Dictionary in _fx_items:
		var node: TextureRect = item.node
		if not is_instance_valid(node):
			continue
		var w := 0.5 + 0.5 * sin(_fx_time * 2.8 + float(item.phase))
		if bool(item.get("confetti", false)):
			var t := fposmod(_fx_time * 0.22 + float(item.phase) * 0.2, 1.0)
			var base: Vector2 = item.base
			node.position = Vector2(base.x + sin(_fx_time * 2.4 + float(item.phase)) * 18.0, base.y + t * 140.0)
			node.rotation_degrees = sin(_fx_time * 3.0 + float(item.phase)) * 28.0
			node.modulate.a = sin(t * PI) * 0.92
		else:
			node.scale = Vector2.ONE * lerpf(0.7, 1.15, w)
			node.modulate.a = lerpf(0.35, 0.95, w)


func _build_pending_ui() -> void:
	# PDF p.53 & SHIFT-13: Deferred settlement recovery modal ("급여 입금 확인 중...")
	var dim := ColorRect.new()
	dim.name = "PendingDim"
	dim.color = Color(0.08, 0.06, 0.04, 0.72)
	dim.mouse_filter = MOUSE_FILTER_STOP
	put(self, dim, "PendingDim", Rect2(-240, -240, 1200, 1800))

	# Expanded card with 1:1 vertical 3-slice draw so blue header stays crisp while cream interior gains ample height
	var mw := 656.0 if _tall_phone else 636.0
	var mh := 456.0 if _tall_phone else 432.0
	var mx := (720.0 - mw) * 0.5
	var my := 640.0 - mh * 0.5
	var card := Panel.new()
	card.name = "PendingModal"
	card.mouse_filter = MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	put(self, card, "PendingModal", Rect2(mx, my, mw, mh))

	var mtex: Texture2D = catalog.texture("result.ui_settle_pending_modal") if catalog else null
	var header_h := roundf(205.0 * (mw / 1080.0))
	if mtex:
		var frame := Control.new()
		frame.name = "Frame3Slice"
		frame.mouse_filter = MOUSE_FILTER_IGNORE
		put(card, frame, "Frame3Slice", Rect2(0, 0, mw, mh))
		frame.draw.connect(func():
			var tw := float(mtex.get_width())
			var th := float(mtex.get_height())
			var s := mw / tw
			var top_src := 205.0
			var bot_src := 60.0
			var top_dst := top_src * s
			var bot_dst := bot_src * s
			var mid_dst := maxf(4.0, mh - top_dst - bot_dst)
			frame.draw_texture_rect_region(mtex, Rect2(0, 0, mw, top_dst), Rect2(0, 0, tw, top_src))
			frame.draw_texture_rect_region(mtex, Rect2(0, top_dst, mw, mid_dst), Rect2(0, top_src, tw, th - top_src - bot_src))
			frame.draw_texture_rect_region(mtex, Rect2(0, top_dst + mid_dst, mw, bot_dst), Rect2(0, th - bot_src, tw, bot_src)))
	else:
		paint(card, PAPER, 20)
		caption(card, "Heading", Rect2(24, mh * 0.05, mw - 48, 52), "급여 입금 확인 중...", 30, PAPER)
		header_h = 84.0

	var body := caption(card, "Body", Rect2(32, header_h + 24.0, mw - 64.0, 102.0),
			"서버 응답이 지연되어 정산을 확인하고 있어요.\n확인 전까지 출격과 구매가 잠시 제한됩니다.",
			27 if _tall_phone else 25, INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing", 8)

	_pending_status = caption(card, "Status", Rect2(32, header_h + 136.0, mw - 64.0, 44.0),
			"잠시 후 [다시 확인]을 눌러 주세요.",
			24 if _tall_phone else 22, TEAL)

	var bw := 268.0 if _tall_phone else 258.0
	var bh := roundf(bw * 156.0 / 620.0)
	var gap := 24.0
	var bx0 := (mw - (bw * 2.0 + gap)) * 0.5
	var by := mh - bh - 34.0

	_recheck_btn = Button.new()
	_recheck_btn.name = "ReCheckBtn"
	if catalog and Style.image_button(_recheck_btn, catalog, "result.btn_recheck"):
		_recheck_btn.text = ""
	else:
		Style.button(_recheck_btn, GOLD)
		_recheck_btn.text = "다시 확인"
		_recheck_btn.add_theme_font_size_override("font_size", 25 if _tall_phone else 23)
	_recheck_btn.pressed.connect(_on_recheck_pressed)
	put(card, _recheck_btn, "ReCheckBtn", Rect2(bx0, by, bw, bh))

	var lobby_btn := Button.new()
	lobby_btn.name = "PendingLobbyBtn"
	if catalog and Style.image_button(lobby_btn, catalog, "result.btn_go_lobby"):
		lobby_btn.text = ""
	else:
		Style.button(lobby_btn, PAPER)
		lobby_btn.text = "로비로"
		lobby_btn.add_theme_font_size_override("font_size", 25 if _tall_phone else 23)
	lobby_btn.pressed.connect(func():
		AppState.play_sfx("S05", 1.0, true)
		closed.emit())
	put(card, lobby_btn, "PendingLobbyBtn", Rect2(bx0 + bw + gap, by, bw, bh))


func _on_recheck_pressed() -> void:
	if _pending_busy or api == null:
		return
	_pending_busy = true
	if is_instance_valid(_recheck_btn):
		_recheck_btn.disabled = true
	if is_instance_valid(_pending_status):
		_pending_status.text = "입금 상태를 다시 확인하고 있어요…"
	AppState.play_sfx("S05")
	if not api.is_remote():
		await get_tree().create_timer(0.35).timeout
		if not is_inside_tree():
			return
	var res: Dictionary = await api.resolve_pending_settlement_async()
	if not is_inside_tree():
		return
	_pending_busy = false
	if bool(res.get("settled", false)):
		if res.has("player") and res.player is Dictionary and not res.player.is_empty():
			AppState.apply_player(res.player)
		if bool(res.get("gave_up", false)):
			AppState.play_sfx("S05", 1.0, true)
			closed.emit()
			return
		receipt = res.duplicate(true)
		_animate_stamp = true
		AppState.play_sfx("S04")
		_build_content()
		return
	if is_instance_valid(_recheck_btn):
		_recheck_btn.disabled = false
	if is_instance_valid(_pending_status):
		_pending_status.text = "아직 확인 중이에요. 잠시 후 다시 확인해 주세요."
	AppState.play_sfx("S18")
