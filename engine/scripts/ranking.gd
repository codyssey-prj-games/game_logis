extends "res://ui/page.gd"

const CATEGORIES := [
	{"id": "delivery", "slug": "logis", "label": "물류왕", "caption": "한 판 최고 운반량 · 단위: 개"},
	{"id": "speed", "slug": "speed", "label": "분류왕", "caption": "첫 40개 최단 근무 시간 · 짧은 순"},
	{"id": "stamina", "slug": "stamina", "label": "체력왕", "caption": "첫 40개 최소 체력 소모 · 낮은 순"},
	{"id": "collection", "slug": "buyer", "label": "구매왕", "caption": "유효 구매한 서로 다른 장비 종류 수 · 역대 전용"},
	{"id": "wage", "slug": "pay", "label": "정산왕", "caption": "한 판 정상 정산 근무 급여 · 높은 순"},
]

var category := "delivery"
var weekly := true
var request_no := 0
var rows := []
var _period_by_cat := {}
var _scroll_by_key := {}
var _cached_rows := {}
var _rays_node: TextureRect
var _fx_time := 0.0


func build() -> void:
	$BgArt.draw.connect(_draw_bg)
	_apply_chrome()
	_build_fx()
	_build_category_tabs()
	$Growth.pressed.connect(func():
		AppState.play_sfx("S03")
		_save_scroll()
		requested.emit("growth"))
	$Week.pressed.connect(func():
		if category == "collection" or weekly:
			return
		AppState.play_sfx("S03")
		select(true))
	$All.pressed.connect(func():
		if category == "collection" or not weekly:
			return
		AppState.play_sfx("S03")
		select(false))
	$ErrorBanner/Retry.pressed.connect(func():
		AppState.play_sfx("S04")
		select(weekly))
	$Challenge.pressed.connect(func():
		AppState.play_sfx("S04")
		_save_scroll()
		requested.emit("brief"))
	AppState.player_changed.connect(_sync_challenge_btn)
	_sync_challenge_btn()
	select(true)


func _process(delta: float) -> void:
	_fx_time += delta
	if _rays_node and is_instance_valid(_rays_node):
		_rays_node.rotation = fmod(_fx_time * 0.32, TAU)


func _draw_bg() -> void:
	draw_bg_cover($BgArt, "ranking.bg")


func _apply_chrome() -> void:
	if not catalog:
		paint($Strip, GOLD)
		paint($Table, Color("1a2d3d"))
		return
	var hdr: Texture2D = catalog.texture("ranking.header_marquee")
	if hdr:
		$Header.add_theme_stylebox_override("panel", Style.surface(hdr))
		$Title.hide()
	if Style.image_button($Back, catalog, "ranking.back"):
		$Back.text = ""
	if Style.image_button($Growth, catalog, "ranking.growth_crown"):
		$Growth.text = ""
	var ctrack: Texture2D = catalog.texture("ranking.cat_tabs_track")
	if ctrack:
		$CatTrack.add_theme_stylebox_override("panel", Style.surface(ctrack))
	var ptrack: Texture2D = catalog.texture("ranking.tabs_track")
	if ptrack:
		$PeriodTrack.add_theme_stylebox_override("panel", Style.surface(ptrack))
	var all_bar: Texture2D = catalog.texture("ranking.alltime_only")
	if all_bar:
		$AllTimeOnly.add_theme_stylebox_override("panel", Style.surface(all_bar))
	var cap_tex: Texture2D = catalog.texture("ranking.caption_pill")
	if cap_tex:
		$CaptionPill.add_theme_stylebox_override("panel", Style.surface(cap_tex))
	var err_tex: Texture2D = catalog.texture("ranking.status_error")
	if err_tex:
		$ErrorBanner.add_theme_stylebox_override("panel", Style.surface(err_tex))
	if Style.image_button($ErrorBanner/Retry, catalog, "ranking.retry"):
		$ErrorBanner/Retry.text = ""
	var tbl_tex: Texture2D = catalog.texture("ranking.list_panel")
	if tbl_tex:
		$Table.add_theme_stylebox_override("panel", Style.surface(tbl_tex))
	else:
		paint($Table, Color("1a2d3d"))
	var my_tex: Texture2D = catalog.texture("ranking.my_rank_bar")
	if my_tex:
		$Strip.add_theme_stylebox_override("panel", Style.surface(my_tex))
	else:
		paint($Strip, GOLD)


func _build_fx() -> void:
	clear_list($Fx)
	_rays_node = null
	if not catalog:
		return
	var rays_tex: Texture2D = catalog.texture("ranking.fx_sunburst_rays_gold")
	if rays_tex:
		var rays := TextureRect.new()
		rays.texture = rays_tex
		rays.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rays.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rays.mouse_filter = MOUSE_FILTER_IGNORE
		rays.modulate = Color(1, 1, 1, 0.36)
		put($Fx, rays, "Rays", Rect2(130, 196, 460, 460))
		rays.pivot_offset = Vector2(230, 230)
		_rays_node = rays
	var accents := [
		["ranking.fx_firework_gold", Rect2(18, 250, 112, 112), 0.72],
		["ranking.fx_firework_coral", Rect2(592, 246, 108, 108), 0.7],
		["ranking.fx_firework_mint", Rect2(268, 232, 92, 92), 0.55],
		["ranking.fx_sparkle_star_gold", Rect2(204, 294, 34, 34), 0.92],
		["ranking.fx_sparkle_star_white", Rect2(484, 298, 28, 28), 0.88],
		["ranking.fx_confetti_gold", Rect2(46, 304, 28, 19), 0.84],
		["ranking.fx_confetti_coral", Rect2(174, 326, 26, 17), 0.82],
		["ranking.fx_confetti_sky", Rect2(526, 330, 26, 17), 0.82],
		["ranking.fx_confetti_mint", Rect2(646, 314, 28, 19), 0.84],
	]
	for idx: int in accents.size():
		var item: Array = accents[idx]
		var tex: Texture2D = catalog.texture(item[0])
		if tex:
			var sp := TextureRect.new()
			sp.texture = tex
			sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sp.mouse_filter = MOUSE_FILTER_IGNORE
			sp.modulate = Color(1, 1, 1, float(item[2]))
			put($Fx, sp, "Fx%d" % idx, item[1])


func _build_category_tabs() -> void:
	clear_list($CatTabs)
	for idx: int in CATEGORIES.size():
		var meta: Dictionary = CATEGORIES[idx]
		var cat_id: String = meta.id
		var btn := Button.new()
		btn.name = cat_id
		btn.text = meta.label
		btn.pressed.connect(_select_category.bind(cat_id))
		put($CatTabs, btn, cat_id, Rect2(idx * 132.5, 0, 128, 43))
	_refresh_tab_styles()


func _refresh_tab_styles() -> void:
	for meta: Dictionary in CATEGORIES:
		var cat_id: String = meta.id
		var btn: Button = $CatTabs.get_node_or_null(cat_id)
		if not btn:
			continue
		var active := category == cat_id
		var tex_id := "ranking.cat_%s_%s" % [meta.slug, "active" if active else "default"]
		var tex: Texture2D = catalog.texture(tex_id) if catalog else null
		if tex:
			btn.text = ""
			var s := Style.surface(tex)
			for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
				btn.add_theme_stylebox_override(st, s)
			btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		else:
			Style.button(btn, GOLD if active else PAPER)
			btn.add_theme_font_size_override("font_size", 20)
	var is_collection := category == "collection"
	$PeriodTrack.visible = not is_collection
	$Week.visible = not is_collection
	$All.visible = not is_collection
	$AllTimeOnly.visible = is_collection
	if not is_collection:
		_style_period_button($Week, "week", weekly)
		_style_period_button($All, "all", not weekly)


func _style_period_button(btn: Button, slug: String, active: bool) -> void:
	var tex: Texture2D = catalog.texture("ranking.tab_%s_%s" % [slug, "active" if active else "default"]) if catalog else null
	if tex:
		btn.text = ""
		var s := Style.surface(tex)
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			btn.add_theme_stylebox_override(st, s)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	else:
		Style.button(btn, GOLD if active else PAPER)


func _sync_challenge_btn() -> void:
	var low_hp := not Rules.can_work(int(AppState.player.get("health_pct", 100)))
	var slot_id := "ranking.challenge_low_hp" if low_hp else "ranking.challenge"
	if catalog and Style.image_button($Challenge, catalog, slot_id):
		$Challenge.text = ""
	else:
		Style.button($Challenge, TEAL if low_hp else GOLD, low_hp)
		$Challenge.text = "형님, 한 판 더!"


func _state_key() -> String:
	return "%s:%s" % [category, "week" if weekly else "all"]


func _save_scroll() -> void:
	_scroll_by_key[_state_key()] = $List.scroll_vertical


func _category_caption() -> String:
	for meta: Dictionary in CATEGORIES:
		if meta.id == category:
			return meta.caption
	return "한 판 최고 운반량 · 단위: 개"


func _select_category(next_cat: String) -> void:
	if category == next_cat:
		return
	AppState.play_sfx("S03")
	_save_scroll()
	_period_by_cat[category] = weekly
	category = next_cat
	var next_weekly := false if category == "collection" else bool(_period_by_cat.get(category, true))
	select(next_weekly)


func select(period: bool) -> void:
	_save_scroll()
	request_no += 1
	var token := request_no
	var target_cat := category
	var target_weekly := false if target_cat == "collection" else period
	$ErrorBanner.hide()
	$CaptionPill.show()
	$Caption.show()
	$Caption.text = "순위를 확인하고 있어요…"
	_refresh_tab_styles()
	await get_tree().create_timer(0.15 if target_weekly else 0.08).timeout
	if not is_inside_tree() or token != request_no:
		return
	if api.scenario == "rank_failure":
		api.scenario = ""
		AppState.play_sfx("S18")
		$CaptionPill.hide()
		$Caption.hide()
		$ErrorBanner.show()
		var cached: Array = _cached_rows.get("%s:%s" % [target_cat, "week" if target_weekly else "all"], rows)
		rows = cached
		_render()
		return
	weekly = target_weekly
	_period_by_cat[target_cat] = weekly
	_refresh_tab_styles()
	if target_cat == "delivery":
		rows = api.ranking(weekly)
	else:
		rows = api.ranking_category(target_cat, weekly)
	_cached_rows[_state_key()] = rows
	$Caption.text = _category_caption()
	_render()
	var saved_scroll := int(_scroll_by_key.get(_state_key(), 0))
	$List.scroll_vertical = saved_scroll


func _format_record(entry: Dictionary) -> String:
	if entry.has("record"):
		return str(entry.record)
	return "%d개" % int(entry.get("delivered", 0))


func _render() -> void:
	clear_list($Podium)
	clear_list($List)
	$Self.text = "순위 없음  ·  첫 기록 대기"
	var list := Control.new()
	list.name = "Rows"
	var extra_count := maxi(0, rows.size() - 3)
	list.custom_minimum_size = Vector2(626, maxi(420, extra_count * 74 + 12))
	$List.add_child(list)
	$List.scroll_vertical = 0
	for index: int in 3:
		if index < rows.size():
			var top_entry: Dictionary = rows[index]
			var top_mine: bool = int(top_entry.id) == 4
			var top_nick: String = str(top_entry.name) + (" (나)" if top_mine else "")
			if top_mine:
				$Self.text = "%d위  ·  %s  ·  %s" % [index + 1, top_nick, _format_record(top_entry)]
			_podium(index, top_nick, top_entry, top_mine)
		else:
			_podium(index, "", {}, false)
	if rows.is_empty():
		caption(list, "Empty", Rect2(0, 140, 626, 80), "아직 등록된 기록이 없어요.", 24, Color("fff4d6"))
		return
	for index: int in range(3, rows.size()):
		var entry: Dictionary = rows[index]
		var mine: bool = int(entry.id) == 4
		var nickname: String = str(entry.name) + (" (나)" if mine else "")
		var rec := _format_record(entry)
		if mine:
			$Self.text = "%d위  ·  %s  ·  %s" % [index + 1, nickname, rec]
		var y := (index - 3) * 74 + 4
		var stripe := Panel.new()
		var row_tex: Texture2D = catalog.texture("ranking.row_me" if mine else "ranking.row_default") if catalog else null
		if row_tex:
			stripe.add_theme_stylebox_override("panel", Style.surface(row_tex))
		else:
			stripe.add_theme_stylebox_override("panel", Style.panel(Color("5c4a26") if mine else Color("273c4d"), 14, 2))
		put(list, stripe, "Rank%d" % (index + 1), Rect2(4, y, 618, 66))
		caption(stripe, "Position", Rect2(14, 0, 74, 66), "%d위" % (index + 1), 21,
				GOLD if mine else Color("9cd6e8"))
		var name_lbl := caption(stripe, "Name", Rect2(94, 0, 248, 66), nickname, 21, Color("fff8e3"))
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption(stripe, "Level", Rect2(346, 0, 96, 66), "Lv.%d" % int(entry.level), 19, Color("99ebd9"))
		var val_lbl := caption(stripe, "Count", Rect2(444, 0, 156, 66), rec, 22,
				GOLD if mine else Color("fff4d6"))
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _podium(index: int, nickname: String, entry: Dictionary, mine: bool) -> void:
	# index 0=1st(center), 1=2nd(left), 2=3rd(right)
	var col_x: float = [229.0, 0.0, 458.0][index]
	var card_y: float = [46.0, 68.0, 80.0][index]
	var card_h: float = [136.0, 132.0, 132.0][index]
	var ped_y: float = [180.0, 198.0, 210.0][index]
	var ped_h: float = [112.0, 94.0, 82.0][index]
	var rank_tag: String = ["1st", "2nd", "3rd"][index]
	var col := Control.new()
	col.mouse_filter = MOUSE_FILTER_IGNORE
	put($Podium, col, "Stand%d" % (index + 1), Rect2(col_x, 0, 212, 294))
	# Pedestal (1위 / 2위 / 3위 baked in)
	var ped := Panel.new()
	ped.mouse_filter = MOUSE_FILTER_IGNORE
	var ped_tex: Texture2D = catalog.texture("ranking.podium_pedestal_" + rank_tag) if catalog else null
	if ped_tex:
		ped.add_theme_stylebox_override("panel", Style.surface(ped_tex))
	else:
		paint(ped, [GOLD, Color("dee7e7"), Color("ecad77")][index], 14)
	put(col, ped, "Pedestal", Rect2(0, ped_y, 212, ped_h))
	if not ped_tex:
		caption(ped, "Medal", Rect2(0, 8, 212, 48), "%d위" % (index + 1), 28, INK)
	# Card
	var card := Panel.new()
	card.mouse_filter = MOUSE_FILTER_IGNORE
	var card_tex: Texture2D = catalog.texture("ranking.podium_card_" + rank_tag) if catalog else null
	if card_tex:
		card.add_theme_stylebox_override("panel", Style.surface(card_tex))
	else:
		paint(card, Color("382d1a") if index == 0 else Color("243647"), 14)
	put(col, card, "Card", Rect2(0, card_y, 212, card_h))
	# Crown / Medal badge overlapping top of card
	var icon_id := "ranking.crown_1st" if index == 0 else ("ranking.medal_2nd" if index == 1 else "ranking.medal_3rd")
	var icon_tex: Texture2D = catalog.texture(icon_id) if catalog else null
	if icon_tex:
		var icon := TextureRect.new()
		icon.texture = icon_tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		var icon_sz := 64.0 if index == 0 else 54.0
		var icon_y := 0.0 if index == 0 else (card_y - 36.0)
		put(col, icon, "Emblem", Rect2((212.0 - icon_sz) * 0.5, icon_y, icon_sz, icon_sz))
	if entry.is_empty():
		caption(card, "Empty", Rect2(8, 46, 196, 44), "기록 대기", 20, Color("b9c2cc"))
		return
	var name_lbl := caption(card, "Name", Rect2(10, 22, 192, 34), nickname,
			17 if nickname.length() > 8 else 20, GOLD if mine else Color("fff8e3"))
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption(card, "Level", Rect2(10, 54, 192, 26), "Lv.%d" % int(entry.level), 16, Color("99ebd9"))
	var rec := _format_record(entry)
	var score_size := 21 if rec.length() > 7 else 25
	caption(card, "Score", Rect2(8, 82, 196, 38), rec, score_size, GOLD if index == 0 else Color("fff4d6"))
