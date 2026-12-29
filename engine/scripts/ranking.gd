extends "res://ui/page.gd"

const Dto := preload("res://scripts/api_dto.gd")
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
var my_rank: Dictionary = {}
var next_cursor := ""
var _loading_more := false
var _period_by_cat := {}
var _scroll_by_key := {}
var _cached_rows := {}
var _tall_phone := false
var _low_hp_modal: Control
var _fx_time := 0.0
var _fx_items: Array = []


func build() -> void:
	var vp := get_viewport_rect().size
	_tall_phone = (vp.x / maxf(1.0, vp.y)) < 0.52
	$BgArt.draw.connect(_draw_bg)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_responsive_layout()
	_apply_chrome()
	_build_fx()
	_build_category_tabs()
	$Growth.pressed.connect(func():
		AppState.play_sfx("S05")
		_save_scroll()
		requested.emit("growth"))
	$Week.pressed.connect(func():
		if category == "collection" or weekly:
			return
		AppState.play_sfx("S05")
		select(true))
	$All.pressed.connect(func():
		if category == "collection" or not weekly:
			return
		AppState.play_sfx("S05")
		select(false))
	$ErrorBanner/Retry.pressed.connect(func():
		AppState.play_sfx("S04")
		select(weekly))
	$Challenge.pressed.connect(func():
		AppState.play_sfx("S07")
		if not Rules.can_work_player(AppState.player):
			_open_low_hp_modal()
			return
		_save_scroll()
		requested.emit("brief"))
	AppState.player_changed.connect(_sync_challenge_btn)
	_sync_challenge_btn()
	select(true)


func back() -> void:
	if _low_hp_modal and is_instance_valid(_low_hp_modal):
		_close_low_hp_modal()
		return
	super.back()


func _on_viewport_resized() -> void:
	if not is_inside_tree():
		return
	_save_scroll()
	var vp := get_viewport_rect().size
	_tall_phone = (vp.x / maxf(1.0, vp.y)) < 0.52
	_apply_responsive_layout()
	_apply_chrome()
	_build_fx()
	_build_category_tabs()
	_render()
	$List.scroll_vertical = int(_scroll_by_key.get(_state_key(), 0))
	$BgArt.queue_redraw()
	if _low_hp_modal and is_instance_valid(_low_hp_modal):
		_open_low_hp_modal()


func _apply_responsive_layout() -> void:
	var safe := safe_canvas()
	if not _tall_phone:
		var top_y := maxf(20.0, safe.position.y + 12.0)
		var dy := top_y - 20.0
		$Header.position = Vector2(25, top_y)
		$Header.size = Vector2(670, 78)
		$Back.position = Vector2(36, top_y + 10.0)
		$Back.size = Vector2(58, 59)
		$Title.position = Vector2(120, top_y + 4.0)
		$Title.size = Vector2(480, 70)
		$Title.text = "랭킹"
		$Title.add_theme_font_size_override("font_size", 38)
		$Growth.position = Vector2(626, top_y + 10.0)
		$Growth.size = Vector2(58, 59)
		$CatTrack.position = Vector2(25, 106 + dy)
		$CatTrack.size = Vector2(670, 58)
		$CatTabs.position = Vector2(31, 112 + dy)
		$CatTabs.size = Vector2(658, 46)
		$PeriodTrack.position = Vector2(25, 172 + dy)
		$PeriodTrack.size = Vector2(670, 58)
		$Week.position = Vector2(33, 177 + dy)
		$Week.size = Vector2(323, 48)
		$All.position = Vector2(364, 177 + dy)
		$All.size = Vector2(323, 48)
		$AllTimeOnly.position = Vector2(25, 172 + dy)
		$AllTimeOnly.size = Vector2(670, 58)
		$CaptionPill.position = Vector2(50, 238 + dy)
		$CaptionPill.size = Vector2(620, 38)
		$Caption.position = Vector2(60, 238 + dy)
		$Caption.size = Vector2(600, 38)
		$Caption.add_theme_font_size_override("font_size", 21)
		$ErrorBanner.position = Vector2(25, 236 + dy)
		$ErrorBanner.size = Vector2(670, 56)
		$Podium.position = Vector2(25, 282 + dy)
		$Podium.size = Vector2(670, 304)
		var bot_end := minf(safe.end.y - 24.0, 1256.0)
		var chall_y := bot_end - 92.0
		var strip_y := chall_y - 86.0
		var tbl_y := 594.0 + dy
		var max_list_h := maxf(220.0, strip_y - 10.0 - tbl_y - 28.0)
		var vis_rows := maxi(3, int(floorf((max_list_h + 8.0 - 6.0) / 74.0)))
		var list_h := float(vis_rows) * 74.0 - 8.0 + 6.0
		var tbl_h := list_h + 28.0
		$Table.position = Vector2(25, tbl_y)
		$Table.size = Vector2(670, tbl_h)
		$List.position = Vector2(41, tbl_y + 14.0)
		$List.size = Vector2(638, list_h)
		$Strip.position = Vector2(25, strip_y)
		$Strip.size = Vector2(670, 74)
		$Self.position = Vector2(144, strip_y + 6.0)
		$Self.size = Vector2(536, 62)
		$Self.add_theme_font_size_override("font_size", 26)
		$Challenge.position = Vector2(25, chall_y)
		$Challenge.size = Vector2(670, 92)
		return
	var top_y := safe.position.y + 18.0
	var bot_end := safe.end.y - 28.0
	$Header.position = Vector2(25, top_y)
	$Header.size = Vector2(670, 94)
	$Back.position = Vector2(36, top_y + 10.0)
	$Back.size = Vector2(72, 73)
	$Title.position = Vector2(120, top_y + 4.0)
	$Title.size = Vector2(480, 86)
	$Title.text = "✦ 랭킹 ✦"
	$Title.add_theme_font_size_override("font_size", 44)
	$Growth.position = Vector2(612, top_y + 10.0)
	$Growth.size = Vector2(72, 73)
	$CatTrack.position = Vector2(25, top_y + 104.0)
	$CatTrack.size = Vector2(670, 68)
	$CatTabs.position = Vector2(31, top_y + 110.0)
	$CatTabs.size = Vector2(658, 56)
	$PeriodTrack.position = Vector2(25, top_y + 180.0)
	$PeriodTrack.size = Vector2(670, 68)
	$Week.position = Vector2(33, top_y + 186.0)
	$Week.size = Vector2(323, 56)
	$All.position = Vector2(364, top_y + 186.0)
	$All.size = Vector2(323, 56)
	$AllTimeOnly.position = Vector2(25, top_y + 180.0)
	$AllTimeOnly.size = Vector2(670, 68)
	$CaptionPill.position = Vector2(40, top_y + 256.0)
	$CaptionPill.size = Vector2(640, 46)
	$Caption.position = Vector2(50, top_y + 256.0)
	$Caption.size = Vector2(620, 46)
	$Caption.add_theme_font_size_override("font_size", 27)
	$ErrorBanner.position = Vector2(25, top_y + 254.0)
	$ErrorBanner.size = Vector2(670, 56)
	$ErrorBanner/ErrorText.add_theme_font_size_override("font_size", 22)
	$Podium.position = Vector2(25, top_y + 306.0)
	$Podium.size = Vector2(670, 336)
	var chall_y := bot_end - 92.0
	var strip_y := chall_y - 96.0
	var tbl_y := top_y + 650.0
	var max_list_h := maxf(280.0, strip_y - 12.0 - tbl_y - 28.0)
	# Exact integer multiple of tall-phone row stride (row_h=86, row_step=96) so no row is half-sliced at bottom
	var vis_rows := maxi(3, int(floorf((max_list_h + 10.0 - 6.0) / 96.0)))
	var list_h := float(vis_rows) * 96.0 - 10.0 + 6.0
	var tbl_h := list_h + 28.0
	$Table.position = Vector2(25, tbl_y)
	$Table.size = Vector2(670, tbl_h)
	$List.position = Vector2(41, tbl_y + 14.0)
	$List.size = Vector2(638, list_h)
	$Strip.position = Vector2(25, strip_y)
	$Strip.size = Vector2(670, 84)
	$Self.position = Vector2(148, strip_y + 6.0)
	$Self.size = Vector2(532, 72)
	$Self.add_theme_font_size_override("font_size", 30)
	$Challenge.position = Vector2(25, chall_y)
	$Challenge.size = Vector2(670, 92)


func _draw_vertical_3slice(ctrl: Control, tex: Texture2D, top_src: float, bot_src: float) -> void:
	var sz := ctrl.size
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var s := sz.x / maxf(1.0, tw)
	var top_dst := minf(top_src * s, sz.y * 0.45)
	var bot_dst := minf(bot_src * s, sz.y * 0.45)
	var mid_dst := maxf(0.0, sz.y - top_dst - bot_dst)
	var mid_src := maxf(1.0, th - top_src - bot_src)
	ctrl.draw_texture_rect_region(tex, Rect2(0, 0, sz.x, top_dst), Rect2(0, 0, tw, top_src))
	if mid_dst > 0.0:
		ctrl.draw_texture_rect_region(tex, Rect2(0, top_dst, sz.x, mid_dst), Rect2(0, top_src, tw, mid_src))
	ctrl.draw_texture_rect_region(tex, Rect2(0, sz.y - bot_dst, sz.x, bot_dst), Rect2(0, th - bot_src, tw, bot_src))


func _draw_bg() -> void:
	draw_bg_cover($BgArt, "ranking.bg")


func _apply_chrome() -> void:
	if not catalog:
		paint($Strip, GOLD)
		paint($Table, Color("1a2d3d"))
		return
	var hdr: Texture2D = catalog.texture("ranking.header_marquee")
	if hdr and not _tall_phone:
		$Header.add_theme_stylebox_override("panel", Style.surface(hdr))
		$Title.hide()
	else:
		var hbox := Style.panel(Color("1c354f"), 18, 3)
		hbox.border_color = GOLD
		$Header.add_theme_stylebox_override("panel", hbox)
		$Title.show()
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
	if all_bar and not _tall_phone:
		$AllTimeOnly.add_theme_stylebox_override("panel", Style.surface(all_bar))
	else:
		var abox := Style.panel(Color("182d42"), 16, 2)
		abox.border_color = Color("5a84a8")
		$AllTimeOnly.add_theme_stylebox_override("panel", abox)
		if $AllTimeOnly.get_node_or_null("Label") == null:
			caption($AllTimeOnly, "Label", Rect2(0, 0, 670, 68 if _tall_phone else 58), "✦ 역대 수집 기록 ✦", 28 if _tall_phone else 23, GOLD)
	var cap_tex: Texture2D = catalog.texture("ranking.caption_pill")
	if cap_tex:
		$CaptionPill.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		if not $CaptionPill.draw.is_connected(_draw_vertical_3slice):
			$CaptionPill.draw.connect(_draw_vertical_3slice.bind($CaptionPill, cap_tex, 20.0, 20.0))
		$CaptionPill.queue_redraw()
	var err_tex: Texture2D = catalog.texture("ranking.status_error")
	if err_tex:
		$ErrorBanner.add_theme_stylebox_override("panel", Style.surface(err_tex))
	if Style.image_button($ErrorBanner/Retry, catalog, "ranking.retry"):
		$ErrorBanner/Retry.text = ""
	var tbl_tex: Texture2D = catalog.texture("ranking.list_panel")
	if tbl_tex:
		$Table.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		if not $Table.draw.is_connected(_draw_vertical_3slice):
			$Table.draw.connect(_draw_vertical_3slice.bind($Table, tbl_tex, 72.0, 72.0))
		$Table.queue_redraw()
	else:
		paint($Table, Color("1a2d3d"))
	var my_tex: Texture2D = catalog.texture("ranking.my_rank_bar")
	if my_tex:
		if _tall_phone:
			$Strip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			if not $Strip.draw.is_connected(_draw_vertical_3slice):
				$Strip.draw.connect(_draw_vertical_3slice.bind($Strip, my_tex, 30.0, 30.0))
			$Strip.queue_redraw()
		else:
			$Strip.add_theme_stylebox_override("panel", Style.surface(my_tex))
	else:
		paint($Strip, GOLD)


func _build_fx() -> void:
	clear_list($Fx)
	_fx_items.clear()
	_fx_time = 0.65
	if not catalog:
		return
	var fx_dy := -144.0 if _tall_phone else 0.0
	var sun_tex: Texture2D = catalog.texture("ranking.fx_sunburst_rays_gold")
	if sun_tex:
		var sun := TextureRect.new()
		sun.texture = sun_tex
		sun.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sun.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sun.mouse_filter = MOUSE_FILTER_IGNORE
		put($Fx, sun, "Sunburst", Rect2(190, 210 + fx_dy, 340, 340))
		sun.pivot_offset_ratio = Vector2(0.5, 0.5)
		_fx_items.append({"node": sun, "kind": "sunburst", "delay": 0.0, "dur": 24.0})
	var fireworks := [
		["ranking.fx_firework_gold", Rect2(10, 236 + fx_dy, 148, 148), 0.0],
		["ranking.fx_firework_coral", Rect2(562, 244 + fx_dy, 148, 148), 1.2],
		["ranking.fx_firework_mint", Rect2(246, 224 + fx_dy, 118, 118), 2.3],
	]
	for idx: int in fireworks.size():
		var item: Array = fireworks[idx]
		var tex: Texture2D = catalog.texture(item[0])
		if tex:
			var sp := TextureRect.new()
			sp.texture = tex
			sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sp.mouse_filter = MOUSE_FILTER_IGNORE
			var r: Rect2 = item[1]
			put($Fx, sp, "Fw%d" % idx, r)
			sp.pivot_offset = r.size * 0.5
			_fx_items.append({"node": sp, "kind": "fw", "delay": float(item[2]), "dur": 3.6})
	var sparks := [
		["ranking.fx_sparkle_star_gold", Rect2(114, 286 + fx_dy, 36, 36), 0.1],
		["ranking.fx_sparkle_star_white", Rect2(566, 272 + fx_dy, 36, 36), 0.8],
		["ranking.fx_sparkle_star_gold", Rect2(54, 384 + fx_dy, 28, 28), 1.4],
		["ranking.fx_sparkle_star_white", Rect2(624, 368 + fx_dy, 28, 28), 0.4],
	]
	for idx: int in sparks.size():
		var item: Array = sparks[idx]
		var tex: Texture2D = catalog.texture(item[0])
		if tex:
			var sp := TextureRect.new()
			sp.texture = tex
			sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sp.mouse_filter = MOUSE_FILTER_IGNORE
			var r: Rect2 = item[1]
			put($Fx, sp, "Sp%d" % idx, r)
			sp.pivot_offset = r.size * 0.5
			_fx_items.append({"node": sp, "kind": "spark", "delay": float(item[2]), "dur": 2.2})
	var confetti_ids := [
		"ranking.fx_confetti_gold", "ranking.fx_confetti_coral",
		"ranking.fx_confetti_sky", "ranking.fx_confetti_mint",
	]
	var confetti_xs := [48.0, 146.0, 232.0, 326.0, 418.0, 504.0, 588.0, 654.0]
	var confetti_delays := [0.0, 1.4, 2.7, 0.7, 3.6, 2.0, 4.4, 1.1]
	var top_y: float = (110.0 if _tall_phone else 230.0)
	for idx: int in confetti_xs.size():
		var tex: Texture2D = catalog.texture(confetti_ids[idx % confetti_ids.size()])
		if tex:
			var sp := TextureRect.new()
			sp.texture = tex
			sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sp.mouse_filter = MOUSE_FILTER_IGNORE
			var r := Rect2(confetti_xs[idx], top_y, 28, 20)
			put($Fx, sp, "Cf%d" % idx, r)
			sp.pivot_offset = r.size * 0.5
			_fx_items.append({"node": sp, "kind": "confetti", "delay": confetti_delays[idx], "dur": 5.8, "base_x": confetti_xs[idx], "base_y": top_y})
	_update_fx()


func _process(delta: float) -> void:
	if _fx_items.is_empty():
		return
	_fx_time += delta
	_update_fx()


func _update_fx() -> void:
	for entry: Dictionary in _fx_items:
		var node: TextureRect = entry.node
		if not is_instance_valid(node):
			continue
		var dur: float = entry.dur
		var t: float = fposmod(_fx_time + float(entry.delay), dur) / dur
		var kind: String = entry.kind
		if kind == "sunburst":
			node.rotation = t * TAU
			node.modulate.a = 0.44 + 0.16 * sin(_fx_time * 1.8)
		elif kind == "fw":
			var sc: float
			var deg: float
			var al: float
			if t < 0.18:
				var u := t / 0.18
				u = 1.0 - pow(1.0 - u, 2.0)
				sc = lerpf(0.25, 1.06, u)
				deg = lerpf(-10.0, 4.0, u)
				al = lerpf(0.0, 0.92, u)
			elif t < 0.55:
				var u := (t - 0.18) / 0.37
				sc = lerpf(1.06, 1.18, u)
				deg = lerpf(4.0, 12.0, u)
				al = lerpf(0.92, 0.55, u)
			else:
				var u := (t - 0.55) / 0.45
				sc = lerpf(1.18, 1.26, u)
				deg = lerpf(12.0, 18.0, u)
				al = lerpf(0.55, 0.0, u)
			node.scale = Vector2(sc, sc)
			node.rotation = deg_to_rad(deg)
			node.modulate.a = al
		elif kind == "spark":
			var w := 0.5 - 0.5 * cos(t * TAU)
			var sc := lerpf(0.45, 1.15, w)
			node.scale = Vector2(sc, sc)
			node.rotation = deg_to_rad(lerpf(0.0, 25.0, w))
			node.modulate.a = lerpf(0.25, 1.0, w)
		elif kind == "confetti":
			var base_x: float = entry.base_x
			var base_y: float = entry.base_y
			node.position = Vector2(base_x + sin(t * TAU * 1.5) * 14.0, base_y + lerpf(-20.0, 460.0, t))
			node.rotation = deg_to_rad(lerpf(0.0, 320.0, t))
			var al := 0.88
			if t < 0.10:
				al = lerpf(0.0, 0.90, t / 0.10)
			elif t > 0.85:
				al = lerpf(0.85, 0.0, (t - 0.85) / 0.15)
			node.modulate.a = al


func _build_category_tabs() -> void:
	clear_list($CatTabs)
	var tab_h: float = 56.0 if _tall_phone else 46.0
	for idx: int in CATEGORIES.size():
		var meta: Dictionary = CATEGORIES[idx]
		var cat_id: String = meta.id
		var btn := Button.new()
		btn.name = cat_id
		btn.text = meta.label
		btn.pressed.connect(_select_category.bind(cat_id))
		put($CatTabs, btn, cat_id, Rect2(idx * 132.5, 0, 128, tab_h))
	_refresh_tab_styles()


func _refresh_tab_styles() -> void:
	var cat_font: int = 28 if _tall_phone else 24
	for meta: Dictionary in CATEGORIES:
		var cat_id: String = meta.id
		var btn: Button = $CatTabs.get_node_or_null(cat_id)
		if not btn:
			continue
		var active := category == cat_id
		btn.text = meta.label
		var box := Style.panel(GOLD if active else Color("1d3247"), 12, 2)
		box.border_color = INK if active else Color("5c82a3")
		if active:
			box.border_width_bottom = 4
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			btn.add_theme_stylebox_override(st, box)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		btn.add_theme_font_size_override("font_size", cat_font)
		var fg: Color = INK if active else Color("eef5fc")
		for col_st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(col_st, fg)
	var is_collection := category == "collection"
	$PeriodTrack.visible = not is_collection
	$Week.visible = not is_collection
	$All.visible = not is_collection
	$AllTimeOnly.visible = is_collection
	if not is_collection:
		_style_period_button($Week, "week", weekly)
		_style_period_button($All, "all", not weekly)


func _style_period_button(btn: Button, slug: String, active: bool) -> void:
	var tex: Texture2D = catalog.texture("ranking.tab_%s_%s" % [slug, "active" if active else "default"]) if (catalog and not _tall_phone) else null
	if tex:
		btn.text = ""
		var s := Style.surface(tex)
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			btn.add_theme_stylebox_override(st, s)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	else:
		btn.text = "이번 주" if slug == "week" else "역대"
		var box := Style.panel(GOLD if active else Color("1d3247"), 12, 2)
		box.border_color = INK if active else Color("5c82a3")
		if active:
			box.border_width_bottom = 4
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			btn.add_theme_stylebox_override(st, box)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		btn.add_theme_font_size_override("font_size", 30 if _tall_phone else 24)
		var fg: Color = INK if active else Color("eef5fc")
		for col_st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(col_st, fg)


func _sync_challenge_btn() -> void:
	var low_hp := not Rules.can_work_player(AppState.player)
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
	AppState.play_sfx("S05")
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
	if api and api.is_remote():
		var res: Dictionary = await api.fetch_rankings_async(target_cat, target_weekly, "")
		if not is_inside_tree() or token != request_no:
			return
		if res.has("error"):
			AppState.play_sfx("S18")
			$CaptionPill.hide()
			$Caption.hide()
			$ErrorBanner/ErrorText.text = str(res.get("message", Dto.error_message(str(res.error))))
			$ErrorBanner.show()
			var cache_key := "%s:%s" % [target_cat, "week" if target_weekly else "all"]
			rows = _cached_rows.get(cache_key, []) if _cached_rows.has(cache_key) else []
			my_rank = {}
			next_cursor = ""
			_render()
			return
		weekly = target_weekly
		_period_by_cat[target_cat] = weekly
		_refresh_tab_styles()
		rows = res.get("rows", [])
		my_rank = res.get("my_rank", {}) if res.get("my_rank") is Dictionary else {}
		next_cursor = str(res.get("next_cursor", ""))
		_cached_rows[_state_key()] = rows
		$Caption.text = _category_caption()
		_render()
		$List.scroll_vertical = int(_scroll_by_key.get(_state_key(), 0))
		return
	await get_tree().create_timer(0.15 if target_weekly else 0.08).timeout
	if not is_inside_tree() or token != request_no:
		return
	if api.scenario == "rank_failure":
		api.scenario = ""
		AppState.play_sfx("S18")
		$CaptionPill.hide()
		$Caption.hide()
		$ErrorBanner.show()
		var cache_key := "%s:%s" % [target_cat, "week" if target_weekly else "all"]
		# Never display stale rows from a different category when switching tabs fails
		rows = _cached_rows.get(cache_key, []) if _cached_rows.has(cache_key) else []
		my_rank = {}
		next_cursor = ""
		_render()
		return
	weekly = target_weekly
	_period_by_cat[target_cat] = weekly
	_refresh_tab_styles()
	if target_cat == "delivery":
		rows = api.ranking(weekly)
	else:
		rows = api.ranking_category(target_cat, weekly)
	my_rank = {}
	next_cursor = ""
	_cached_rows[_state_key()] = rows
	$Caption.text = _category_caption()
	_render()
	var saved_scroll := int(_scroll_by_key.get(_state_key(), 0))
	$List.scroll_vertical = saved_scroll


func _load_more() -> void:
	if _loading_more or next_cursor.is_empty() or not (api and api.is_remote()):
		return
	_loading_more = true
	var token := request_no
	var res: Dictionary = await api.fetch_rankings_async(category, weekly, next_cursor)
	_loading_more = false
	if not is_inside_tree() or token != request_no or res.has("error"):
		return
	var seen := {}
	for existing: Variant in rows:
		if existing is Dictionary:
			seen[str(existing.get("player_id", existing.get("id", "")))] = true
	for r: Variant in res.get("rows", []):
		if r is Dictionary:
			var rid := str(r.get("player_id", r.get("id", "")))
			if not seen.has(rid):
				seen[rid] = true
				rows.append(r)
	next_cursor = str(res.get("next_cursor", ""))
	_cached_rows[_state_key()] = rows
	var prev_scroll: int = int($List.scroll_vertical)
	_render()
	$List.scroll_vertical = prev_scroll


func _is_me(entry: Dictionary) -> bool:
	if entry.has("is_me"):
		return bool(entry.is_me)
	return (api == null or not api.is_remote()) and int(entry.get("id", -1)) == 4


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
	var row_h: float = 86.0 if _tall_phone else 66.0
	var row_step: float = 96.0 if _tall_phone else 74.0
	var more_h: float = 78.0 if (not next_cursor.is_empty() and api and api.is_remote()) else 0.0
	list.custom_minimum_size = Vector2(626, maxi(420, int(extra_count * row_step + more_h + 12)))
	$List.add_child(list)
	$List.scroll_vertical = 0
	for index: int in 3:
		if index < rows.size():
			var top_entry: Dictionary = rows[index]
			var top_mine: bool = _is_me(top_entry)
			var top_nick: String = str(top_entry.name) + (" (나)" if top_mine else "")
			var top_rank := int(top_entry.get("rank", index + 1))
			if top_mine:
				$Self.text = "%d위  ·  %s  ·  %s" % [top_rank, top_nick, _format_record(top_entry)]
			_podium(index, top_nick, top_entry, top_mine)
		else:
			_podium(index, "", {}, false)
	if not my_rank.is_empty():
		var my_rk := int(my_rank.get("rank", 0))
		if my_rk > 0:
			$Self.text = "%d위  ·  %s (나)  ·  %s" % [my_rk, str(my_rank.get("name", "")), _format_record(my_rank)]
	if rows.is_empty():
		caption(list, "Empty", Rect2(0, 140, 626, 80), "아직 등록된 기록이 없어요.", 24, Color("fff4d6"))
		return
	for index: int in range(3, rows.size()):
		var entry: Dictionary = rows[index]
		var mine: bool = _is_me(entry)
		var nickname: String = str(entry.name) + (" (나)" if mine else "")
		var rec := _format_record(entry)
		var rk := int(entry.get("rank", index + 1))
		if mine and my_rank.is_empty():
			$Self.text = "%d위  ·  %s  ·  %s" % [rk, nickname, rec]
		var y := (index - 3) * row_step + 4
		var stripe := Panel.new()
		var row_tex: Texture2D = catalog.texture("ranking.row_me" if mine else "ranking.row_default") if catalog else null
		if row_tex:
			if _tall_phone:
				stripe.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
				stripe.draw.connect(_draw_vertical_3slice.bind(stripe, row_tex, 32.0, 32.0))
			else:
				stripe.add_theme_stylebox_override("panel", Style.surface(row_tex))
		else:
			stripe.add_theme_stylebox_override("panel", Style.panel(Color("5c4a26") if mine else Color("273c4d"), 14, 2))
		put(list, stripe, "Rank%d" % rk, Rect2(3, y, 620, row_h))
		caption(stripe, "Position", Rect2(14, 0, 82, row_h), "%d위" % rk, 29 if _tall_phone else 25,
				GOLD if mine else Color("9cd6e8"))
		var name_lbl := caption(stripe, "Name", Rect2(100, 0, 242, row_h), nickname, 29 if _tall_phone else 25, Color("fff8e3"))
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption(stripe, "Level", Rect2(344, 0, 100, row_h), "Lv.%d" % int(entry.level), 25 if _tall_phone else 22, Color("99ebd9"))
		var val_lbl := caption(stripe, "Count", Rect2(446, 0, 158, row_h), rec, 30 if _tall_phone else 26,
				GOLD if mine else Color("fff4d6"))
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if not next_cursor.is_empty() and api and api.is_remote():
		var more_btn := action(list, "LoadMore", Rect2(163, extra_count * row_step + 10.0, 300, 56),
				"순위 더 보기", _load_more, Color("1d3247"), 22, "S05")
		for st: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			more_btn.add_theme_color_override(st, GOLD)


func _podium(index: int, nickname: String, entry: Dictionary, mine: bool) -> void:
	# index 0=1st(center), 1=2nd(left), 2=3rd(right) — tall cards with generous bottom padding & crisp large rank text
	var col_w: float = 212.0 if _tall_phone else 198.0
	var col_h: float = 336.0 if _tall_phone else 304.0
	var col_x: float = [229.0, 0.0, 458.0][index] if _tall_phone else [236.0, 14.0, 458.0][index]
	var card_h: float = 166.0 if _tall_phone else 154.0
	var ped_h: float = ([128.0, 102.0, 86.0] if _tall_phone else [116.0, 92.0, 78.0])[index]
	var ped_y: float = col_h - ped_h
	var card_y: float = ped_y - card_h - 4.0
	var rank_tag: String = ["1st", "2nd", "3rd"][index]
	var col := Control.new()
	col.mouse_filter = MOUSE_FILTER_IGNORE
	put($Podium, col, "Stand%d" % (index + 1), Rect2(col_x, 0, col_w, col_h))
	# Pedestal with crisp, large engine text (1위 / 2위 / 3위)
	var ped := Panel.new()
	ped.mouse_filter = MOUSE_FILTER_IGNORE
	var ped_bg: Color = [Color("f5bd2c"), Color("3c5169"), Color("5b3d28")][index]
	var ped_bd: Color = [Color("fff0a8"), Color("b7c9dc"), Color("d49f74")][index]
	var ped_fg: Color = [INK, Color("eef5fc"), Color("ffdfb8")][index]
	var ped_box := Style.panel(ped_bg, 14, 3)
	ped_box.border_color = ped_bd
	ped_box.border_width_bottom = 5
	ped.add_theme_stylebox_override("panel", ped_box)
	put(col, ped, "Pedestal", Rect2(0, ped_y, col_w, ped_h))
	var rank_sz: int = ([42, 36, 34] if _tall_phone else [36, 32, 30])[index]
	caption(ped, "Medal", Rect2(0, 0, col_w, ped_h - 4.0), "%d위" % (index + 1), rank_sz, ped_fg)
	# Card — clean single-border panel matching pedestal style (avoids double-line overlap from baked shadow)
	var card := Panel.new()
	card.mouse_filter = MOUSE_FILTER_IGNORE
	var card_bg: Color = [Color("3a2f1a"), Color("2a3a4c"), Color("3c2a1e")][index]
	var card_box := Style.panel(card_bg, 14, 3)
	card_box.border_color = ped_bd
	card.add_theme_stylebox_override("panel", card_box)
	put(col, card, "Card", Rect2(0, card_y, col_w, card_h))
	# Crown / Medal badge overlapping top of card
	var icon_id := "ranking.crown_1st" if index == 0 else ("ranking.medal_2nd" if index == 1 else "ranking.medal_3rd")
	var icon_tex: Texture2D = catalog.texture(icon_id) if catalog else null
	if icon_tex:
		var icon := TextureRect.new()
		icon.texture = icon_tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		var icon_sz: float = (68.0 if index == 0 else 58.0) if _tall_phone else (60.0 if index == 0 else 50.0)
		var icon_y: float = maxf(0.0, card_y - icon_sz * 0.62)
		put(col, icon, "Emblem", Rect2((col_w - icon_sz) * 0.5, icon_y, icon_sz, icon_sz))
	if entry.is_empty():
		caption(card, "Empty", Rect2(8, 54, col_w - 16, 44), "기록 대기", 22 if _tall_phone else 20, Color("b9c2cc"))
		return
	var name_sz: int = (24 if nickname.length() > 7 else 28) if _tall_phone else (21 if nickname.length() > 7 else 24)
	var name_lbl := caption(card, "Name", Rect2(8, 22, col_w - 16, 38), nickname, name_sz, GOLD if mine else Color("fff8e3"))
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption(card, "Level", Rect2(8, 62, col_w - 16, 30), "Lv.%d" % int(entry.level), 23 if _tall_phone else 20, Color("99ebd9"))
	var rec := _format_record(entry)
	var score_size: int = (28 if rec.length() > 7 else 34) if _tall_phone else (24 if rec.length() > 7 else 29)
	caption(card, "Score", Rect2(6, 96, col_w - 12, 46), rec, score_size, GOLD if index == 0 else Color("fff4d6"))


func _open_low_hp_modal() -> void:
	_close_low_hp_modal()
	freeze_input(true)
	var canvas := stage_canvas()
	var overlay := Control.new()
	overlay.name = "LowHpModal"
	overlay.mouse_filter = MOUSE_FILTER_STOP
	put(self, overlay, "LowHpModal", canvas)
	var dim_tex: Texture2D = catalog.texture("ranking.dim") if catalog else null
	if dim_tex:
		var dim_tr := TextureRect.new()
		dim_tr.texture = dim_tex
		dim_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dim_tr.stretch_mode = TextureRect.STRETCH_SCALE
		dim_tr.mouse_filter = MOUSE_FILTER_STOP
		put(overlay, dim_tr, "Dim", Rect2(Vector2.ZERO, canvas.size))
	else:
		var dim_rect := ColorRect.new()
		dim_rect.color = Color(0.05, 0.08, 0.12, 0.72)
		dim_rect.mouse_filter = MOUSE_FILTER_STOP
		put(overlay, dim_rect, "Dim", Rect2(Vector2.ZERO, canvas.size))
	# low_hp_panel: 1120x680 (1.6471:1)
	var pw: float = 640.0 if _tall_phone else 588.0
	var ph: float = roundf(pw * 680.0 / 1120.0)
	var px: float = (canvas.size.x - pw) * 0.5
	var py: float = (canvas.size.y - ph) * 0.5
	var card := Panel.new()
	var panel_tex: Texture2D = catalog.texture("ranking.low_hp_panel") if catalog else null
	if panel_tex:
		card.add_theme_stylebox_override("panel", Style.surface(panel_tex))
	else:
		paint(card, PAPER, 20)
	put(overlay, card, "Card", Rect2(px, py, pw, ph))
	caption(card, "Title", Rect2(24, 34 if _tall_phone else 28, pw - 48, 56),
			"체력 충전 필요!", 38 if _tall_phone else 34, Color("9c2b1e"))
	var body := caption(card, "Body", Rect2(28, 102 if _tall_phone else 92, pw - 56, 136),
			"체력이 30% 이상이어야 출격할 수 있어요.\n탕비실에서 체력을 회복해 주세요.",
			30 if _tall_phone else 27, INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# go_pantry & modal_close: 460x132 (3.4848:1)
	var bw: float = 268.0 if _tall_phone else 246.0
	var bh: float = roundf(bw * 132.0 / 460.0)
	var gap: float = 22.0
	var bx0: float = (pw - (bw * 2.0 + gap)) * 0.5
	var by: float = ph - bh - (36.0 if _tall_phone else 32.0)
	var close_btn := Button.new()
	if catalog and Style.image_button(close_btn, catalog, "ranking.modal_close"):
		close_btn.text = ""
	else:
		Style.button(close_btn, PAPER)
		close_btn.text = "닫기"
	close_btn.pressed.connect(func():
		AppState.play_sfx("S03")
		_close_low_hp_modal())
	put(card, close_btn, "Close", Rect2(bx0, by, bw, bh))
	var pantry_btn := Button.new()
	if catalog and Style.image_button(pantry_btn, catalog, "ranking.go_pantry"):
		pantry_btn.text = ""
	else:
		Style.button(pantry_btn, TEAL, true)
		pantry_btn.text = "탕비실로 이동"
	pantry_btn.pressed.connect(func():
		AppState.play_sfx("S04")
		_close_low_hp_modal()
		_save_scroll()
		requested.emit("pantry"))
	put(card, pantry_btn, "GoPantry", Rect2(bx0 + bw + gap, by, bw, bh))
	overlay.set_focus_behavior_recursive(Control.FOCUS_BEHAVIOR_ENABLED)
	overlay.set_mouse_behavior_recursive(Control.MOUSE_BEHAVIOR_ENABLED)
	_low_hp_modal = overlay


func _close_low_hp_modal() -> void:
	if _low_hp_modal and is_instance_valid(_low_hp_modal):
		_low_hp_modal.queue_free()
	_low_hp_modal = null
	freeze_input(false)
