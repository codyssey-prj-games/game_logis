extends "res://ui/page.gd"

const Gear := preload("res://scripts/equipment.gd")
const Dto := preload("res://scripts/api_dto.gd")
const TAB_KEYS := {"H": "hat", "F": "face", "G": "glove", "S": "shoe", "T": "tool"}
const EFFECT_META := [
	{"key": "time", "title": "시간 연장", "desc": "모자·얼굴 장비 합산 (최대 +12초)"},
	{"key": "stamina", "title": "체력 소모 감소", "desc": "장갑·신발 장비 합산 (최대 -24%)"},
	{"key": "capacity", "title": "적재량 증가", "desc": "도구 장비 합산 (기본 6개 + 최대 +6개)"},
]
var category := "G"
var pending := ""
var previous := ""
var status_token := 0
var toast_token := 0
var _toast_retry_cb: Callable = Callable()
var _content_x := 68.0
var _content_w := 584.0
var _scroll_bottom := 1184.0
var _tall_phone := false
var _remote_locker: Dictionary = {}
var _locker_req := 0


func build() -> void:
	Style.display($Title)
	Style.display($Level)
	Style.display($BalancePill/BalanceValue)
	$Tabs.mouse_filter = MOUSE_FILTER_PASS
	$Scroll/Grid.mouse_filter = MOUSE_FILTER_PASS
	$BgArt.draw.connect(_draw_bg)
	$Summary.draw.connect(_draw_summary_3slice)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_chrome()
	_apply_responsive_layout()
	$Level.pressed.connect(_open_level_guide)
	$ReplaceBanner/ReplaceCancel.pressed.connect(func():
		AppState.play_sfx("S03")
		_cancel())
	$Toast/ToastRetry.pressed.connect(func():
		AppState.play_sfx("S04")
		$Toast.hide()
		if _toast_retry_cb.is_valid():
			_toast_retry_cb.call())
	refresh()
	if api and api.is_remote():
		_load_remote_locker()


func _load_remote_locker() -> void:
	_locker_req += 1
	var token := _locker_req
	var data: Dictionary = await api.fetch_locker_async()
	if not is_inside_tree() or token != _locker_req:
		return
	if data.has("error"):
		_show_toast(str(data.get("message", "라커 정보를 불러오지 못했어요.")), _load_remote_locker)
		return
	_remote_locker = data
	if data.has("player") and data.player is Dictionary and not data.player.is_empty():
		AppState.apply_player(data.player)
	refresh()


func _item_price(id: String) -> Variant:
	if _remote_locker.has("items") and _remote_locker.items is Dictionary and _remote_locker.items.has(id):
		return _remote_locker.items[id].get("price", null)
	return Data.gear_price(id)


func _item_blocked_reason(id: String) -> String:
	if _remote_locker.has("items") and _remote_locker.items is Dictionary and _remote_locker.items.has(id):
		return str(_remote_locker.items[id].get("blocked_reason", ""))
	return ""


func _on_viewport_resized() -> void:
	if not is_inside_tree():
		return
	_apply_responsive_layout()
	$BgArt.queue_redraw()
	$Summary.queue_redraw()
	refresh()


func _apply_responsive_layout() -> void:
	var canvas := stage_canvas()
	var safe := safe_canvas()
	var aspect := canvas.size.x / maxf(1.0, canvas.size.y)
	_tall_phone = aspect < 0.52
	if _tall_phone:
		# 630x1400 (tall phone): honor mobile safe area while enlarging text, tabs & 3-row cards
		var hdr_top := maxf(-58.0, safe.position.y + 18.0)
		var dy := hdr_top + 58.0
		_content_x = 24.0
		_content_w = 668.0
		_scroll_bottom = minf(safe.end.y - 110.0, 1328.0)
		$ScrimTop.position.y = canvas.position.y
		$ScrimTop.size.y = 320.0 + dy
		$ScrimTop.modulate = Color(1, 1, 1, 0.82)
		$Back.position = Vector2(24.0, hdr_top)
		$Back.size = Vector2(72.0, 76.0)
		$Back.add_theme_font_size_override("font_size", 34)
		$Title.position = Vector2(108.0, hdr_top + 2.0)
		$Title.size = Vector2(204.0, 72.0)
		$Title.add_theme_font_size_override("font_size", 42)
		$BalancePill.position = Vector2(324.0, hdr_top + 8.0)
		$BalancePill.size = Vector2(224.0, 60.0)
		$BalancePill/BalanceValue.position = Vector2(56.0, 2.0)
		$BalancePill/BalanceValue.size = Vector2(152.0, 56.0)
		$BalancePill/BalanceValue.add_theme_font_size_override("font_size", 25)
		$Level.position = Vector2(560.0, hdr_top + 5.0)
		$Level.size = Vector2(132.0, 66.0)
		$Level.add_theme_font_size_override("font_size", 29)
		$Slots.position.y = 26.0 + dy
		$Slots.size.y = 36.0
		$Slots.add_theme_font_size_override("font_size", 25)
		$Slots.add_theme_constant_override("outline_size", 7)
		$Slots.add_theme_color_override("font_shadow_color", Color(0.04, 0.08, 0.12, 0.90))
		$Slots.add_theme_constant_override("shadow_offset_y", 2)
		$SaveStatus.position.y = 26.0 + dy
		$SaveStatus.size.y = 36.0
		$SaveStatus.add_theme_font_size_override("font_size", 22)
		$SaveStatus.add_theme_constant_override("outline_size", 7)
		$SaveStatus.add_theme_color_override("font_shadow_color", Color(0.04, 0.08, 0.12, 0.90))
		$SaveStatus.add_theme_constant_override("shadow_offset_y", 2)
		$Summary.position.y = 70.0 + dy
		$Summary.size.y = 88.0
		$Tabs.position.y = 166.0 + dy
		$Tabs.size.y = 90.0
		$MetaRow.position.y = 264.0 + dy
		$MetaRow.size.y = 46.0
		$MetaRow/MetaLeft.size.y = 44.0
		$MetaRow/MetaRight.size.y = 44.0
		$MetaRow/MetaLeft.add_theme_font_size_override("font_size", 23)
		$MetaRow/MetaRight.add_theme_font_size_override("font_size", 22)
		$ReplaceBanner.position.y = 260.0 + dy
		$ReplaceBanner.size.y = 52.0
		$ReplaceBanner/ReplaceText.size.y = 44.0
		$ReplaceBanner/ReplaceText.add_theme_font_size_override("font_size", 22)
		$ReplaceBanner/ReplaceCancel.size.y = 44.0
		$ReplaceBanner/ReplaceCancel.add_theme_font_size_override("font_size", 22)
		$Scroll.position.y = 318.0 + dy
	elif aspect > 0.64:
		# 960x1280 (tablet): top menu fixed (24..692), widen BG & locker opening, exact 3-row viewport with zero bottom slice
		var dy := maxf(0.0, safe.position.y)
		_content_x = 24.0
		_content_w = 668.0
		_scroll_bottom = minf(safe.end.y - 32.0, 1248.0)
		$ScrimTop.position.y = canvas.position.y
		$ScrimTop.size.y = 170.0 + dy
		$ScrimTop.modulate = Color(1, 1, 1, 0.56)
		$Back.position = Vector2(24.0, 20.0 + dy)
		$Back.size = Vector2(62.0, 64.0)
		$Back.add_theme_font_size_override("font_size", 28)
		$Title.position = Vector2(98.0, 22.0 + dy)
		$Title.size = Vector2(212.0, 60.0)
		$Title.add_theme_font_size_override("font_size", 34)
		$BalancePill.position = Vector2(374.0, 28.0 + dy)
		$BalancePill.size = Vector2(192.0, 50.0)
		$BalancePill/BalanceValue.position = Vector2(46.0, 2.0)
		$BalancePill/BalanceValue.size = Vector2(134.0, 46.0)
		$BalancePill/BalanceValue.add_theme_font_size_override("font_size", 20)
		$Level.position = Vector2(578.0, 24.0 + dy)
		$Level.size = Vector2(114.0, 56.0)
		$Level.add_theme_font_size_override("font_size", 23)
		$Slots.position.y = 90.0 + dy
		$Slots.size.y = 32.0
		$Slots.add_theme_font_size_override("font_size", 19)
		$SaveStatus.position.y = 90.0 + dy
		$SaveStatus.size.y = 32.0
		$SaveStatus.add_theme_font_size_override("font_size", 18)
		$Summary.position.y = 130.0 + dy
		$Summary.size.y = 70.0
		$Tabs.position.y = 208.0 + dy
		$Tabs.size.y = 76.0
		$MetaRow.position.y = 290.0 + dy
		$MetaRow.size.y = 42.0
		$MetaRow/MetaLeft.size.y = 38.0
		$MetaRow/MetaRight.size.y = 38.0
		$MetaRow/MetaLeft.add_theme_font_size_override("font_size", 18)
		$MetaRow/MetaRight.add_theme_font_size_override("font_size", 18)
		$ReplaceBanner.position.y = 288.0 + dy
		$ReplaceBanner.size.y = 46.0
		$ReplaceBanner/ReplaceText.size.y = 38.0
		$ReplaceBanner/ReplaceText.add_theme_font_size_override("font_size", 18)
		$ReplaceBanner/ReplaceCancel.size.y = 38.0
		$ReplaceBanner/ReplaceCancel.add_theme_font_size_override("font_size", 18)
		$Scroll.position.y = 338.0 + dy
	else:
		# 720x1280 (9:16 default): BG fixed, align top header to locker inner content width (68..652)
		var dy := maxf(0.0, safe.position.y)
		_content_x = 68.0
		_content_w = 584.0
		_scroll_bottom = minf(safe.end.y - 92.0, 1188.0)
		$ScrimTop.position.y = canvas.position.y
		$ScrimTop.size.y = 170.0 + dy
		$ScrimTop.modulate = Color(1, 1, 1, 0.56)
		$Back.position = Vector2(68.0, 22.0 + dy)
		$Back.size = Vector2(58.0, 60.0)
		$Back.add_theme_font_size_override("font_size", 28)
		$Title.position = Vector2(136.0, 22.0 + dy)
		$Title.size = Vector2(186.0, 60.0)
		$Title.add_theme_font_size_override("font_size", 34)
		$BalancePill.position = Vector2(334.0, 27.0 + dy)
		$BalancePill.size = Vector2(192.0, 50.0)
		$BalancePill/BalanceValue.position = Vector2(46.0, 2.0)
		$BalancePill/BalanceValue.size = Vector2(134.0, 46.0)
		$BalancePill/BalanceValue.add_theme_font_size_override("font_size", 20)
		$Level.position = Vector2(538.0, 24.0 + dy)
		$Level.size = Vector2(114.0, 56.0)
		$Level.add_theme_font_size_override("font_size", 23)
		$Slots.position.y = 90.0 + dy
		$Slots.size.y = 32.0
		$Slots.add_theme_font_size_override("font_size", 19)
		$SaveStatus.position.y = 90.0 + dy
		$SaveStatus.size.y = 32.0
		$SaveStatus.add_theme_font_size_override("font_size", 18)
		$Summary.position.y = 130.0 + dy
		$Summary.size.y = 70.0
		$Tabs.position.y = 208.0 + dy
		$Tabs.size.y = 76.0
		$MetaRow.position.y = 290.0 + dy
		$MetaRow.size.y = 42.0
		$MetaRow/MetaLeft.size.y = 38.0
		$MetaRow/MetaRight.size.y = 38.0
		$MetaRow/MetaLeft.add_theme_font_size_override("font_size", 18)
		$MetaRow/MetaRight.add_theme_font_size_override("font_size", 18)
		$ReplaceBanner.position.y = 288.0 + dy
		$ReplaceBanner.size.y = 46.0
		$ReplaceBanner/ReplaceText.size.y = 38.0
		$ReplaceBanner/ReplaceText.add_theme_font_size_override("font_size", 18)
		$ReplaceBanner/ReplaceCancel.size.y = 38.0
		$ReplaceBanner/ReplaceCancel.add_theme_font_size_override("font_size", 18)
		$Scroll.position.y = 338.0 + dy
	$Slots.position.x = _content_x
	$Slots.size.x = _content_w - 170.0
	$SaveStatus.position.x = _content_x + _content_w - 170.0
	$SaveStatus.size.x = 170.0
	$Summary.position.x = _content_x
	$Summary.size.x = _content_w
	$Summary.queue_redraw()
	$Tabs.position.x = _content_x
	$Tabs.size.x = _content_w
	$MetaRow.position.x = _content_x
	$MetaRow.size.x = _content_w
	var right_w := 284.0 if _tall_phone else 232.0
	$MetaRow/MetaLeft.size.x = _content_w - right_w - 8.0
	$MetaRow/MetaRight.position.x = _content_w - right_w - 4.0
	$MetaRow/MetaRight.size.x = right_w
	$ReplaceBanner.position.x = _content_x
	$ReplaceBanner.size.x = _content_w
	$ReplaceBanner/ReplaceText.size.x = _content_w - 112.0
	$ReplaceBanner/ReplaceCancel.position.x = _content_w - 104.0
	$Scroll.position.x = _content_x
	$Scroll.size.x = _content_w
	$Scroll.size.y = _scroll_bottom - $Scroll.position.y
	$Toast.position.x = _content_x
	$Toast.size.x = _content_w
	$Toast.position.y = minf(_scroll_bottom + 8.0, canvas.end.y - 84.0)
	$Toast/ToastRetry.position.x = _content_w - 114.0


func _draw_bg() -> void:
	var tex: Texture2D = catalog.texture("locker.bg") if catalog else null
	if not tex:
		return
	var canvas := stage_canvas()
	var aspect := canvas.size.x / maxf(1.0, canvas.size.y)
	if aspect > 0.64:
		# Tablet (960x1280): scale BG so inner locker cavity (~62% width) hugs top menu width (24..692)
		var target_w := maxf(canvas.size.x, 684.0 / 0.6201)
		var target_h := target_w * (float(tex.get_height()) / float(tex.get_width()))
		var rect := Rect2(360.0 - target_w * 0.5, -26.0, target_w, target_h)
		$BgArt.draw_texture_rect(tex, rect, false)
	else:
		draw_bg_cover($BgArt, "locker.bg")


func _apply_chrome() -> void:
	if not catalog:
		return
	var scrim: Texture2D = catalog.texture("locker.scrim_top")
	if scrim:
		$ScrimTop.texture = scrim
	if Style.image_button($Back, catalog, "locker.back"):
		$Back.text = ""
	var bal_tex: Texture2D = catalog.texture("locker.balance_pill")
	if bal_tex:
		$BalancePill.add_theme_stylebox_override("panel", Style.surface(bal_tex))
	Style.image_button($Level, catalog, "locker.level_pill", false)
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var lsb: StyleBox = $Level.get_theme_stylebox(st)
		if lsb:
			lsb.content_margin_bottom = 7.0
	var strip_tex: Texture2D = catalog.texture("locker.effects_strip")
	if strip_tex:
		$Summary.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		$Summary.queue_redraw()
	var rep_tex: Texture2D = catalog.texture("locker.replace_banner")
	if rep_tex:
		$ReplaceBanner.add_theme_stylebox_override("panel", Style.surface(rep_tex))
	if Style.image_button($ReplaceBanner/ReplaceCancel, catalog, "locker.replace_cancel"):
		$ReplaceBanner/ReplaceCancel.text = ""
	var toast_tex: Texture2D = catalog.texture("locker.toast_panel")
	if toast_tex:
		$Toast.add_theme_stylebox_override("panel", Style.surface(toast_tex))
	if Style.image_button($Toast/ToastRetry, catalog, "locker.toast_retry"):
		$Toast/ToastRetry.text = ""


func _set_save_status(text: String, is_error := false) -> void:
	status_token += 1
	var token := status_token
	$SaveStatus.text = text
	$SaveStatus.add_theme_color_override("font_color",
			Color("ff8674") if is_error else Color("99ebd9"))
	if not text.is_empty():
		get_tree().create_timer(2.4).timeout.connect(func():
			if is_inside_tree() and status_token == token:
				$SaveStatus.text = "")


func _show_toast(msg: String, retry_cb := Callable()) -> void:
	toast_token += 1
	var token := toast_token
	_toast_retry_cb = retry_cb
	$Toast/ToastMsg.text = msg
	$Toast/ToastRetry.visible = retry_cb.is_valid()
	$Toast/ToastMsg.size.x = (_content_w - 148.0) if retry_cb.is_valid() else (_content_w - 40.0)
	$Toast.show()
	get_tree().create_timer(4.2 if retry_cb.is_valid() else 2.6).timeout.connect(func():
		if is_inside_tree() and toast_token == token:
			$Toast.hide())


func _effect_display(totals: Dictionary, key: String) -> String:
	var val: int = int(totals[key])
	if val > 0:
		match key:
			"time":
				return "+%d초" % val
			"stamina":
				return "-%d%%" % val
			"capacity":
				return "+%d개" % val
	return "—"


func refresh() -> void:
	var player := AppState.player
	var ids: Array = player.equipped_ids
	var owned: Array = player.owned_ids
	var limit := int(_remote_locker.get("slot_limit", Gear.limit(player.level)))
	$BalancePill/BalanceValue.text = Rules.won(int(player.balance_krw))
	$Level.text = "Lv.%d" % player.level
	var next := "최대 한도" if limit == 4 else "다음 확장 Lv.%d" % (limit * 2 - 1)
	$Slots.text = "남은 칸 %d / %d  ·  %s" % [limit - ids.size(), limit, next]
	var totals := Gear.summary_totals(ids)
	if _remote_locker.has("effects") and _remote_locker.effects is Dictionary and not _remote_locker.effects.is_empty():
		var eff: Dictionary = _remote_locker.effects
		totals = {
			"time": int(round(float(eff.get("extra_time_ms", 0)) / 1000.0)),
			"stamina": int(eff.get("hp_discount_pct", 0)),
			"capacity": int(eff.get("extra_capacity", 0)),
		}
	clear_list($Summary)
	var sum_h := float($Summary.size.y)
	var cell_w := (_content_w - 4.0) / 3.0
	for idx: int in EFFECT_META.size():
		var meta: Dictionary = EFFECT_META[idx]
		var key: String = meta.key
		var cell := Button.new()
		cell.text = ""
		cell.flat = true
		var empty_sb := StyleBoxEmpty.new()
		var hover_sb := StyleBoxFlat.new()
		hover_sb.bg_color = Color(0.25, 0.18, 0.10, 0.08)
		hover_sb.set_corner_radius_all(10)
		cell.add_theme_stylebox_override("normal", empty_sb)
		cell.add_theme_stylebox_override("focus", empty_sb)
		cell.add_theme_stylebox_override("hover", hover_sb)
		cell.add_theme_stylebox_override("pressed", hover_sb)
		cell.pressed.connect(func():
			AppState.play_sfx("S05")
			_open_effect_guide(idx))
		put($Summary, cell, "Effect%d" % idx, Rect2(2.0 + idx * cell_w, 2.0, cell_w, sum_h - 4.0))
		if _tall_phone:
			caption(cell, "Name", Rect2(4.0, 5.0, cell_w - 8.0, 32.0), meta.title, 24, Color("5a4638"))
		else:
			caption(cell, "Name", Rect2(4.0, 3.0, cell_w - 8.0, 26.0), meta.title, 18, Color("5a4638"))
		var val_text := _effect_display(totals, key)
		var val_color := TEAL if val_text != "—" else INK
		if _tall_phone:
			caption(cell, "Value", Rect2(4.0, 39.0, cell_w - 8.0, 38.0), val_text, 28, val_color)
		else:
			caption(cell, "Value", Rect2(4.0, 30.0, cell_w - 8.0, 32.0), val_text, 21, val_color)
		if idx > 0:
			var div := ColorRect.new()
			div.name = "Div%d" % idx
			div.color = Color(0.55, 0.48, 0.39, 0.48)
			div.mouse_filter = MOUSE_FILTER_IGNORE
			var dh := floorf(sum_h * 0.54)
			put($Summary, div, "Div%d" % idx, Rect2(2.0 + idx * cell_w - 1.0, (sum_h - dh) * 0.46, 2.0, dh))
	$MetaRow.visible = pending.is_empty()
	$ReplaceBanner.visible = not pending.is_empty()
	if not pending.is_empty():
		$ReplaceBanner/ReplaceText.text = "%s 교체 · 장갑 외 착용 장비 선택" % Data.GEAR[pending]
	var cat_items: Array = Data.GEAR_ORDER.get(category, [])
	var cat_owned := 0
	var cat_equipped := 0
	for cid: String in cat_items:
		if owned.has(cid):
			cat_owned += 1
		if ids.has(cid):
			cat_equipped += 1
	$MetaRow/MetaLeft.text = "%s 보유 %d / %d종 · 착용 %d개" % [
			Data.TYPES[category], cat_owned, cat_items.size(), cat_equipped]
	clear_list($Tabs)
	var tab_gap := 6.0
	var tab_w := (_content_w - tab_gap * 4.0) / 5.0
	var tab_h := 72.0 if _tall_phone else (62.0 if _content_w >= 640.0 else 58.0)
	var ti := 0
	for key: String in Data.TYPES:
		var count := 0
		for item: Variant in ids:
			if str(item)[0] == key:
				count += 1
		var x := ti * (tab_w + tab_gap)
		var tab_btn := Button.new()
		tab_btn.name = key
		tab_btn.text = ""
		var active_tex: Texture2D = catalog.texture("locker.tab_active") if catalog else null
		var default_tex: Texture2D = catalog.texture("locker.tab_default") if catalog else null
		var pressed_tex: Texture2D = catalog.texture("locker.tab_pressed") if catalog else null
		var chosen: Texture2D = active_tex if category == key else default_tex
		var tab_font_sz := 27 if _tall_phone else (22 if _content_w >= 640.0 else 21)
		if chosen:
			tab_btn.set_meta("slice_tex_normal", chosen)
			tab_btn.set_meta("slice_tex_pressed", pressed_tex if pressed_tex else chosen)
			tab_btn.draw.connect(_draw_tab_3slice.bind(tab_btn))
			tab_btn.button_down.connect(tab_btn.queue_redraw)
			tab_btn.button_up.connect(tab_btn.queue_redraw)
			var empty := StyleBoxEmpty.new()
			for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
				tab_btn.add_theme_stylebox_override(st, empty)
		else:
			Style.button(tab_btn, GOLD if category == key else PAPER)
		tab_btn.pressed.connect(_select_tab.bind(key))
		put($Tabs, tab_btn, key, Rect2(x, 14.0, tab_w, tab_h))
		caption(tab_btn, "Label", Rect2(4.0, 0.0, tab_w - 8.0, tab_h - 5.0), Data.TYPES[key], tab_font_sz, Color("2b1e17"))
		if count > 0:
			var badge := Panel.new()
			badge.mouse_filter = MOUSE_FILTER_IGNORE
			var btex: Texture2D = catalog.texture("locker.tab_bubble") if catalog else null
			var bw := 42.0 if _tall_phone else 36.0
			var bh := 44.0 if _tall_phone else 38.0
			if btex:
				badge.add_theme_stylebox_override("panel", Style.surface(btex))
			else:
				badge.add_theme_stylebox_override("panel", Style.panel(Color("f26b3a"), 20, 2))
			put($Tabs, badge, key + "Count", Rect2(x + tab_w - bw + 6.0, -4.0 if _tall_phone else -2.0, bw, bh))
			caption(badge, "Num", Rect2(0, 0, bw, bh - 4.0), str(count), 22 if _tall_phone else 18, Color.WHITE)
		ti += 1
	var grid: Control = $Scroll/Grid
	clear_list(grid)
	var wide := _content_w >= 640.0
	var grid_w := _content_w - 20.0
	var is_empty_locker: bool = api != null and str(api.get("scenario")) == "empty_gear" and owned.size() <= 1 and category != "G"
	if is_empty_locker:
		grid.custom_minimum_size = Vector2(grid_w, 420.0)
		var empty_box := Panel.new()
		var etex: Texture2D = catalog.texture("locker.empty_panel") if catalog else null
		if etex:
			empty_box.add_theme_stylebox_override("panel", Style.surface(etex))
		else:
			paint(empty_box, PAPER)
		var ew := minf(560.0, grid_w - 24.0)
		put(grid, empty_box, "Empty", Rect2((grid_w - ew) * 0.5, 96.0, ew, 216.0))
		caption(empty_box, "Title", Rect2(20.0, 48.0, ew - 40.0, 44.0), "라커가 비어 있습니다.", 26, INK)
		caption(empty_box, "Sub", Rect2(20.0, 104.0, ew - 40.0, 42.0), "근무를 완수해 새 장비를 채워보세요!", 20, TEAL)
		return
	var card_gap := 12.0
	var card_w := floorf((grid_w - card_gap) * 0.5)
	var card_h := 326.0 if _tall_phone else (294.0 if wide else 274.0)
	var row_stride := card_h + (12.0 if _tall_phone else 10.0)
	var rows := ceili(cat_items.size() / 2.0)
	grid.custom_minimum_size = Vector2(grid_w, maxf(420.0, rows * row_stride + 6.0))
	var balance := int(player.balance_krw)
	for idx: int in cat_items.size():
		var id: String = cat_items[idx]
		var is_owned := owned.has(id)
		var worn := ids.has(id)
		var can_replace := worn and category != "G"
		var price: Variant = _item_price(id)
		var card := Button.new()
		card.name = id
		card.text = ""
		card.pressed.connect(_on_card_pressed.bind(id))
		card.draw.connect(_draw_gear_card.bind(card))
		card.button_down.connect(card.queue_redraw)
		card.button_up.connect(card.queue_redraw)
		_style_card(card, is_owned, worn, not pending.is_empty() and can_replace)
		var col := idx % 2
		var row := idx / 2
		put(grid, card, id, Rect2(col * (card_w + card_gap), 4.0 + row * row_stride, card_w, card_h))
		# Gear icon centered strictly inside the card's 15-sliced inner art box
		var thumb_sz := 160.0 if _tall_phone else (148.0 if wide else 136.0)
		var thumb_y := 24.0 if _tall_phone else (26.0 if wide else 25.0)
		_gear_thumb(card, id, Rect2((card_w - thumb_sz) * 0.5, thumb_y, thumb_sz, thumb_sz), 15, not is_owned)
		# Top-left status icon (check / replace check / unowned lock) inside inner box
		if worn:
			var chk_id := "locker.check_replace" if not pending.is_empty() and can_replace else "locker.check_equipped"
			var chk_tex: Texture2D = catalog.texture(chk_id) if catalog else null
			if chk_tex:
				var chk := TextureRect.new()
				chk.texture = chk_tex
				chk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				chk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				chk.mouse_filter = MOUSE_FILTER_IGNORE
				var cs := 40.0 if wide else 36.0
				put(card, chk, "Check", Rect2(18, 22, cs, cs))
			else:
				caption(card, "Check", Rect2(14, 18, 82, 36), "✓ 착용", 18, TEAL)
		elif not is_owned:
			var lock_tex: Texture2D = catalog.texture("locker.unowned_lock") if catalog else null
			if lock_tex:
				var lk := TextureRect.new()
				lk.texture = lock_tex
				lk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				lk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				lk.mouse_filter = MOUSE_FILTER_IGNORE
				var ls := 36.0 if wide else 32.0
				put(card, lk, "Lock", Rect2(18, 22, ls, ls))
		# Bottom-left pill inside art box ("교체 대상" only; "기본" badge omitted as duplicate & <18px)
		var pill_y := 136.0 if wide else 126.0
		if not pending.is_empty() and can_replace:
			var rp := Panel.new()
			rp.mouse_filter = MOUSE_FILTER_IGNORE
			var rp_tex: Texture2D = catalog.texture("locker.replace_pill") if catalog else null
			if rp_tex:
				rp.add_theme_stylebox_override("panel", Style.surface(rp_tex))
			else:
				rp.add_theme_stylebox_override("panel", Style.panel(Color("e85d45"), 14, 0))
			put(card, rp, "ReplaceTag", Rect2(18.0, pill_y, 108.0, 34.0))
			caption(rp, "Text", Rect2(0, 0, 108, 34), "교체 대상", 18, Color.WHITE)
		# Top-right ⓘ Info button inside inner box
		var info_btn := Button.new()
		info_btn.name = "Info"
		info_btn.text = "ⓘ"
		var info_id := "locker.info_equipped" if worn else "locker.info"
		if catalog and Style.image_button(info_btn, catalog, info_id):
			info_btn.text = ""
		else:
			Style.button(info_btn, INK, true)
			info_btn.add_theme_font_size_override("font_size", 22)
		info_btn.pressed.connect(func():
			AppState.play_sfx("S05")
			_info(id))
		var info_sz := 48.0 if wide else 44.0
		put(card, info_btn, "Info", Rect2(card_w - info_sz - 18.0, 22.0, info_sz, info_sz))
		# Lower section: Large crisp single-line Name + 3-sliced Effect/Price pill
		var name_y := 196.0 if _tall_phone else (185.0 if wide else 172.0)
		var name_h := 44.0 if _tall_phone else 38.0
		var name_max := 29 if _tall_phone else (24 if wide else 22)
		var name_pad := 18.0 if _tall_phone else 12.0
		var name_box_w := card_w - name_pad * 2.0
		var name_label := caption(card, "Name", Rect2(name_pad, name_y, name_box_w, name_h), Data.GEAR[id],
				name_max, INK if is_owned else Color("5c554d"))
		_fit_single_line(name_label, name_box_w - 4.0, name_max, 21 if _tall_phone else 18)
		var tag_panel := Panel.new()
		tag_panel.mouse_filter = MOUSE_FILTER_IGNORE
		tag_panel.draw.connect(_draw_tag_3slice.bind(tag_panel))
		var tag_text := ""
		var tag_color := INK
		var tag_tex_id := "locker.effect_tag"
		var unlock_lv := Data.gear_unlock_level(id)
		var srv_blocked := _item_blocked_reason(id)
		var level_locked := (not is_owned) and ((int(player.get("level", 1)) < unlock_lv) or srv_blocked == "LOCKED_ITEM")
		if is_owned:
			tag_text = Gear.effect_text(id)
			tag_tex_id = "locker.effect_tag_equipped" if worn else "locker.effect_tag"
			tag_color = TEAL if worn else Color("5a4638")
		elif level_locked:
			tag_text = "Lv.%d 해금" % unlock_lv
			tag_tex_id = "locker.effect_tag"
			tag_color = Color("6b6258")
		else:
			if price != null:
				var affordable := balance >= int(price)
				tag_text = Rules.won(int(price))
				tag_tex_id = "locker.price_ok" if affordable else "locker.price_low"
				tag_color = INK if affordable else Color("a32b1c")
			else:
				tag_text = "획득 경로 협의 중"
				tag_tex_id = "locker.effect_tag"
				tag_color = Color("6b6258")
		var tag_tex: Texture2D = catalog.texture(tag_tex_id) if catalog else null
		if tag_tex:
			tag_panel.set_meta("tag_tex", tag_tex)
			tag_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		else:
			tag_panel.add_theme_stylebox_override("panel", Style.panel(GOLD if not is_owned else Color("ece1c4"), 12, 2))
		var tag_w := card_w - (30.0 if _tall_phone else 36.0)
		var tag_h := 56.0 if _tall_phone else (44.0 if wide else 40.0)
		var tag_y := 250.0 if _tall_phone else (231.0 if wide else 216.0)
		put(card, tag_panel, "Tag", Rect2((card_w - tag_w) * 0.5, tag_y, tag_w, tag_h))
		var tag_max := 24 if _tall_phone else (19 if wide else 18)
		var val_lbl := caption(tag_panel, "Val", Rect2(6.0, 0.0, tag_w - 12.0, tag_h), tag_text, tag_max, tag_color)
		_fit_single_line(val_lbl, tag_w - 14.0, tag_max, 18)
		if not pending.is_empty() and not can_replace:
			card.modulate = Color(0.68, 0.72, 0.74, 0.72)
			card.disabled = true


func _fit_single_line(label: Label, max_w: float, max_size: int, min_size: int) -> void:
	var font: Font = label.get_theme_default_font()
	var sz := max_size
	while sz > min_size and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_w:
		sz -= 1
	label.add_theme_font_size_override("font_size", sz)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _gear_thumb(parent: Node, id: String, box: Rect2, radius := 16, dim_unowned := false) -> void:
	var icon_tex: Texture2D = catalog.texture("gear." + id) if catalog else null
	if icon_tex:
		var clip := Panel.new()
		clip.mouse_filter = MOUSE_FILTER_IGNORE
		clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		var mask := StyleBoxFlat.new()
		mask.bg_color = Color.WHITE
		mask.set_corner_radius_all(radius)
		clip.add_theme_stylebox_override("panel", mask)
		put(parent, clip, "Art", box)
		var icon := TextureRect.new()
		icon.texture = icon_tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		if dim_unowned:
			icon.modulate = Color(0.88, 0.88, 0.88, 0.74)
		put(clip, icon, "Img", Rect2(Vector2.ZERO, box.size))
	else:
		illustration(parent, box, id)


func _style_card(card: Button, is_owned: bool, worn: bool, is_replace_target: bool) -> void:
	if catalog:
		var normal_id := "locker.card_replace" if is_replace_target else (
				"locker.card_equipped" if worn else (
				"locker.card_default" if is_owned else "locker.card_unowned"))
		var pressed_id := "locker.card_replace" if is_replace_target else (
				"locker.card_equipped" if worn else (
				"locker.card_pressed" if is_owned else "locker.card_unowned_pressed"))
		var normal_tex: Texture2D = catalog.texture(normal_id)
		var pressed_tex: Texture2D = catalog.texture(pressed_id)
		if normal_tex:
			card.set_meta("card_tex_normal", normal_tex)
			card.set_meta("card_tex_pressed", pressed_tex if pressed_tex else normal_tex)
			var empty := StyleBoxEmpty.new()
			for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
				card.add_theme_stylebox_override(st, empty)
			card.queue_redraw()
			return
	card.remove_meta("card_tex_normal")
	Style.button(card, Color("c9f3dd") if worn else PAPER)


func _draw_summary_3slice() -> void:
	var tex: Texture2D = catalog.texture("locker.effects_strip") if catalog else null
	if not tex:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var w := float($Summary.size.x)
	var h := float($Summary.size.y)
	if tw <= 0.0 or th <= 0.0 or w <= 0.0 or h <= 0.0:
		return
	var cap_src := 44.0
	var cap_dst := minf(cap_src * (h / th), w * 0.35)
	$Summary.draw_texture_rect_region(tex, Rect2(0.0, 0.0, cap_dst, h), Rect2(0.0, 0.0, cap_src, th))
	$Summary.draw_texture_rect_region(tex, Rect2(cap_dst, 0.0, maxf(0.0, w - cap_dst * 2.0), h), Rect2(120.0, 0.0, 220.0, th))
	$Summary.draw_texture_rect_region(tex, Rect2(w - cap_dst, 0.0, cap_dst, h), Rect2(tw - cap_src, 0.0, cap_src, th))


func _draw_tab_3slice(btn: Button) -> void:
	if not btn.has_meta("slice_tex_normal"):
		return
	var tex: Texture2D = btn.get_meta("slice_tex_pressed") if btn.button_pressed else btn.get_meta("slice_tex_normal")
	_draw_3slice_ctrl(btn, tex, 30.0)


func _draw_tag_3slice(panel: Panel) -> void:
	if not panel.has_meta("tag_tex"):
		return
	var tex: Texture2D = panel.get_meta("tag_tex")
	_draw_3slice_ctrl(panel, tex, 24.0)


func _draw_3slice_ctrl(ctrl: Control, tex: Texture2D, cap_src: float) -> void:
	if not tex:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var w := float(ctrl.size.x)
	var h := float(ctrl.size.y)
	if tw <= 0.0 or th <= 0.0 or w <= 0.0 or h <= 0.0:
		return
	var csrc := minf(cap_src, tw * 0.35)
	var cdst := minf(csrc * (h / th), w * 0.42)
	var mid_src_w := maxf(4.0, tw - csrc * 2.0)
	ctrl.draw_texture_rect_region(tex, Rect2(0.0, 0.0, cdst, h), Rect2(0.0, 0.0, csrc, th))
	ctrl.draw_texture_rect_region(tex, Rect2(cdst, 0.0, maxf(0.0, w - cdst * 2.0), h), Rect2(csrc, 0.0, mid_src_w, th))
	ctrl.draw_texture_rect_region(tex, Rect2(w - cdst, 0.0, cdst, h), Rect2(tw - csrc, 0.0, csrc, th))


func _draw_gear_card(card: Button) -> void:
	if not card.has_meta("card_tex_normal"):
		return
	var tex: Texture2D = card.get_meta("card_tex_pressed") if card.button_pressed else card.get_meta("card_tex_normal")
	if not tex:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var w := float(card.size.x)
	var h := float(card.size.y)
	if tw <= 0.0 or th <= 0.0 or w <= 0.0 or h <= 0.0:
		return
	var tint := Color("b0b0b0") if card.disabled else Color.WHITE
	var s := w / tw
	var sx: Array[float] = [0.0, 76.0, tw - 76.0, tw]
	var cap_x := minf(76.0 * s, w * 0.4)
	var dx: Array[float] = [0.0, cap_x, w - cap_x, w]
	var sy: Array[float] = [0.0, 76.0, 290.0, 352.0, th - 64.0, th]
	var top_h := 76.0 * s
	var well_bot_cap_h := 62.0 * s
	var bot_h := 64.0 * s
	var well_bot_y := h * (0.585 if _tall_phone else 0.613)
	var dy3 := clampf(well_bot_y + 20.0 * s, top_h + well_bot_cap_h + 2.0, h - bot_h - 2.0)
	var dy2 := dy3 - well_bot_cap_h
	var dy: Array[float] = [0.0, top_h, dy2, dy3, h - bot_h, h]
	for ry in range(5):
		var sh := sy[ry + 1] - sy[ry]
		var dh := dy[ry + 1] - dy[ry]
		if sh <= 0.0 or dh <= 0.0:
			continue
		for rx in range(3):
			var sw := sx[rx + 1] - sx[rx]
			var dw := dx[rx + 1] - dx[rx]
			if sw <= 0.0 or dw <= 0.0:
				continue
			card.draw_texture_rect_region(tex, Rect2(dx[rx], dy[ry], dw, dh), Rect2(sx[rx], sy[ry], sw, sh), tint)


func _open_popup_shell(card_size: Vector2, panel_tex_id := "") -> Panel:
	dismiss()
	freeze_input(true)
	popup = ColorRect.new()
	popup.color = catalog.dim("locker.dim") if catalog else Color(0, 0, 0, 0.65)
	popup.mouse_behavior_recursive = MOUSE_BEHAVIOR_ENABLED
	popup.focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	popup.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			popup.accept_event()
			dismiss())
	put(self, popup, "Options", Rect2(-1200, -1400, 3120, 4080))
	var card := Panel.new()
	card.mouse_filter = MOUSE_FILTER_STOP
	var tex: Texture2D = catalog.texture(panel_tex_id) if catalog and not panel_tex_id.is_empty() else null
	if tex:
		card.add_theme_stylebox_override("panel", Style.surface(tex))
	else:
		paint(card, PAPER)
	put(popup, card, "Card", Rect2(1560.0 - card_size.x * 0.5, 2040.0 - card_size.y * 0.5, card_size.x, card_size.y))
	return card


func _locker_pill_style(fill: Color, radius := 16, rim := 3, depth := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = Color("2b1e17")
	box.set_border_width_all(rim)
	box.set_corner_radius_all(radius)
	box.shadow_color = Color("2b1e17")
	box.shadow_offset = Vector2(0, depth)
	box.shadow_size = 0
	return box


func _locker_button_style(btn: Button, fill: Color, light_text := false) -> void:
	btn.add_theme_stylebox_override("normal", _locker_pill_style(fill, 15, 3, 5))
	btn.add_theme_stylebox_override("hover", _locker_pill_style(fill.lightened(0.08), 15, 3, 5))
	btn.add_theme_stylebox_override("pressed", _locker_pill_style(fill.darkened(0.1), 15, 3, 2))
	btn.add_theme_stylebox_override("disabled", _locker_pill_style(Color("b6b0a6"), 15, 3, 2))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var fg := Color.WHITE if light_text else Color("2b1e17")
	for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(st, fg)


func _info(id: String) -> void:
	var player := AppState.player
	var is_owned: bool = player.owned_ids.has(id)
	var worn: bool = player.equipped_ids.has(id)
	var price: Variant = _item_price(id)
	var big := _tall_phone
	var cw := 664.0 if big else 560.0
	var ch := 564.0 if big else 500.0
	var card := _open_popup_shell(Vector2(cw, ch), "locker.detail_panel")
	# Top pills: category + tag
	var pill_w := 184.0 if big else 150.0
	var pill_h := 50.0 if big else 42.0
	var pill_gap := 16.0 if big else 12.0
	var pill_x0 := (cw - (pill_w * 2.0 + pill_gap)) * 0.5
	var pill_y := 24.0
	var cat_pill := Panel.new()
	var cat_tex: Texture2D = catalog.texture("locker.detail_cat") if catalog else null
	if cat_tex:
		cat_pill.add_theme_stylebox_override("panel", Style.surface(cat_tex))
	else:
		cat_pill.add_theme_stylebox_override("panel", _locker_pill_style(TEAL, 16, 3, 2))
	put(card, cat_pill, "CatPill", Rect2(pill_x0, pill_y, pill_w, pill_h))
	caption(cat_pill, "Text", Rect2(0, 0, pill_w, pill_h), "%s 장비" % Data.TYPES[id[0]], 23 if big else 19, Color.WHITE)
	var tag_pill := Panel.new()
	tag_pill.add_theme_stylebox_override("panel", _locker_pill_style(Color("f5ebd2"), roundi(pill_h * 0.5), 3, 0))
	put(card, tag_pill, "TagPill", Rect2(pill_x0 + pill_w + pill_gap, pill_y, pill_w, pill_h))
	caption(tag_pill, "Text", Rect2(4, 0, pill_w - 8.0, pill_h), Data.gear_tag(id), 22 if big else 18, Color("2b1e17"))
	# Icon inside panel's baked rounded box (x: 32.5%..67.5%, y: 15.5%..56.5%)
	var icon_sz := 196.0 if big else 152.0
	var icon_y := 104.0 if big else 102.0
	_gear_thumb(card, id, Rect2((cw - icon_sz) * 0.5, icon_y, icon_sz, icon_sz), 20 if big else 18, false)
	caption(card, "Title", Rect2(28, 336 if big else 296, cw - 56.0, 48 if big else 42), Data.GEAR[id], 35 if big else 27, INK)
	var raw_eff := Gear.effect_text(id)
	var unlock_lv := Data.gear_unlock_level(id)
	var level_locked := (not is_owned) and (int(player.get("level", 1)) < unlock_lv)
	var eff_line := "%s  ·  %s" % [Data.EFFECTS[id[0]], raw_eff] if raw_eff in ["기본 착장", "효과 협의 중"] else raw_eff
	if not is_owned and price != null:
		eff_line += "  ·  %s" % Rules.won(int(price))
	if level_locked:
		eff_line += " (Lv.%d 해금)" % unlock_lv
	caption(card, "Body", Rect2(28, 388 if big else 342, cw - 56.0, 44 if big else 40), eff_line, 26 if big else 21, TEAL if not level_locked else Color("a32b1c"))
	var show_act := is_owned or price != null
	var btn_w := 266.0 if big else 224.0
	var btn_h := 82.0 if big else 68.0
	var btn_y := 452.0 if big else 404.0
	var btn_gap := 28.0 if big else 20.0
	var btn_x0 := (cw - (btn_w * 2.0 + btn_gap)) * 0.5
	var close_rect := Rect2(btn_x0, btn_y, btn_w, btn_h) if show_act else Rect2((cw - btn_w) * 0.5, btn_y, btn_w, btn_h)
	var close_btn := Button.new()
	close_btn.name = "Option0"
	close_btn.text = "닫기"
	if catalog and Style.image_button(close_btn, catalog, "locker.detail_close"):
		close_btn.text = ""
	else:
		_locker_button_style(close_btn, GOLD, false)
	close_btn.pressed.connect(func():
		AppState.play_sfx("S03")
		dismiss())
	put(card, close_btn, "Option0", close_rect)
	if show_act:
		var act_btn := Button.new()
		act_btn.name = "Option1"
		act_btn.add_theme_font_size_override("font_size", 28 if big else 24)
		if not is_owned:
			act_btn.text = "Lv.%d 필요" % unlock_lv if level_locked else "구매하기"
			if catalog and Style.image_button(act_btn, catalog, "locker.purchase_confirm"):
				act_btn.text = ""
				var dis_tex: Texture2D = catalog.texture("locker.purchase_confirm_disabled")
				if dis_tex:
					act_btn.add_theme_stylebox_override("disabled", Style.surface(dis_tex))
			else:
				_locker_button_style(act_btn, GOLD, false)
			act_btn.disabled = level_locked
			act_btn.pressed.connect(func():
				AppState.play_sfx("S04")
				dismiss()
				_open_purchase(id))
		elif id == "G00" and worn:
			act_btn.text = "기본 착용 중"
			act_btn.disabled = true
			var basic_dis: Texture2D = catalog.texture("locker.basic_equipped_disabled") if catalog else null
			if basic_dis:
				act_btn.text = ""
				var st_box := Style.surface(basic_dis)
				for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
					act_btn.add_theme_stylebox_override(st, st_box)
				act_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			else:
				_locker_button_style(act_btn, Color("b6b0a6"), false)
		else:
			act_btn.text = "해제하기" if worn else "착용하기"
			var slot_id := "locker.unequip" if worn else "locker.equip"
			if catalog and Style.image_button(act_btn, catalog, slot_id):
				act_btn.text = ""
			else:
				_locker_button_style(act_btn, TEAL, true)
			act_btn.pressed.connect(func():
				AppState.play_sfx("S05")
				dismiss()
				_equip(id))
		put(card, act_btn, "Option1", Rect2(btn_x0 + btn_w + btn_gap, btn_y, btn_w, btn_h))


func _open_purchase(id: String) -> void:
	var price: Variant = _item_price(id)
	if price == null:
		_info(id)
		return
	var cost := int(price)
	var balance := int(AppState.player.balance_krw)
	var unlock_lv := Data.gear_unlock_level(id)
	var level_locked := int(AppState.player.get("level", 1)) < unlock_lv or _item_blocked_reason(id) == "LOCKED_ITEM"
	var affordable := (not level_locked) and (balance >= cost)
	var big := _tall_phone
	var cw := 664.0 if big else 580.0
	var ch := 562.0 if big else 512.0
	var card := _open_popup_shell(Vector2(cw, ch), "locker.purchase_panel")
	# Icon + name + effect
	var icon_sz := 168.0 if big else 140.0
	_gear_thumb(card, id, Rect2((cw - icon_sz) * 0.5, 76.0 if big else 74.0, icon_sz, icon_sz), 20 if big else 18, false)
	caption(card, "Title", Rect2(28, 250 if big else 220, cw - 56.0, 46 if big else 40), Data.GEAR[id], 33 if big else 26, INK)
	caption(card, "Effect", Rect2(28, 296 if big else 260, cw - 56.0, 38 if big else 34), "%s  ·  %s" % [Data.TYPES[id[0]], Gear.effect_text(id)], 25 if big else 20, TEAL)
	var summary_box := Panel.new()
	var sum_sb := Style.panel(Color("f5e8c8"), 16, 2)
	sum_sb.border_color = Color("2b1e17")
	summary_box.add_theme_stylebox_override("panel", sum_sb)
	var sum_w := 556.0 if big else 468.0
	var sum_h := 104.0 if big else 92.0
	put(card, summary_box, "Summary", Rect2((cw - sum_w) * 0.5, 342 if big else 304, sum_w, sum_h))
	caption(summary_box, "PriceRow", Rect2(18, 10, sum_w - 36.0, 40 if big else 34), "가격  %s" % Rules.won(cost), 27 if big else 22, INK)
	var bal_line := "Lv.%d 승급 후 구매할 수 있어요." % unlock_lv if level_locked else (
			"잔고  %s  →  %s" % [Rules.won(balance), Rules.won(balance - cost)] if affordable else (
			"잔고가 %s 부족해요. (보유 %s)" % [Rules.won(cost - balance), Rules.won(balance)]))
	caption(summary_box, "BalRow", Rect2(18, 54 if big else 48, sum_w - 36.0, 40 if big else 34), bal_line, 24 if big else 19,
			TEAL if affordable else Color("b63222"))
	var btn_w := 266.0 if big else 224.0
	var btn_h := 82.0 if big else 70.0
	var btn_y := 460.0 if big else 414.0
	var btn_gap := 28.0 if big else 28.0
	var btn_x0 := (cw - (btn_w * 2.0 + btn_gap)) * 0.5
	var cancel_btn := Button.new()
	cancel_btn.name = "Option0"
	cancel_btn.text = "취소"
	if catalog and Style.image_button(cancel_btn, catalog, "locker.purchase_cancel"):
		cancel_btn.text = ""
	else:
		Style.button(cancel_btn, PAPER)
	cancel_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	cancel_btn.pressed.connect(func():
		AppState.play_sfx("S03")
		dismiss())
	put(card, cancel_btn, "Option0", Rect2(btn_x0, btn_y, btn_w, btn_h))
	var buy_btn := Button.new()
	buy_btn.name = "Option1"
	buy_btn.text = "구매하기"
	if catalog and Style.image_button(buy_btn, catalog, "locker.purchase_confirm"):
		buy_btn.text = ""
		var dis_tex: Texture2D = catalog.texture("locker.purchase_confirm_disabled")
		if dis_tex:
			buy_btn.add_theme_stylebox_override("disabled", Style.surface(dis_tex))
	else:
		Style.button(buy_btn, GOLD)
	buy_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	buy_btn.disabled = not affordable
	buy_btn.pressed.connect(_confirm_purchase.bind(id))
	put(card, buy_btn, "Option1", Rect2(btn_x0 + btn_w + btn_gap, btn_y, btn_w, btn_h))


func _confirm_purchase(id: String) -> void:
	if busy:
		return
	busy = true
	var res: Dictionary = await api.buy_gear_async(id)
	if not is_inside_tree():
		return
	busy = false
	dismiss()
	if res.has("error"):
		AppState.play_sfx("S18")
		_set_save_status("구매 실패", true)
		var err_code := str(res.error)
		if err_code in ["save", "NETWORK_ERROR", "TIMEOUT", "TEMPORARY_UNAVAILABLE"] or bool(res.get("pending", false)):
			offer("구매 저장 실패", "장비 구매를 완료하지 못했어요.\n잔고는 차감되지 않았습니다.",
					{"다시 시도": _confirm_purchase.bind(id), "취소": Callable()})
		else:
			_show_toast(str(res.get("message", Dto.error_message(err_code))) if api and api.is_remote() else "구매할 수 없는 장비예요.")
			if api and api.is_remote() and err_code == "REVISION_CONFLICT":
				_load_remote_locker()
		return
	AppState.play_sfx("S32")
	AppState.play_sfx("S04", 1.0, true)
	AppState.apply_player(res.player)
	var calc := Gear.change(AppState.player.equipped_ids, AppState.player.level, id, "")
	if not calc.has("error"):
		busy = true
		var eq_res: Dictionary = await api.equip_async(calc.ids)
		if not is_inside_tree():
			return
		busy = false
		if str(eq_res.get("error", "")).is_empty() and eq_res.has("player"):
			AppState.apply_player(eq_res.player)
			pending = ""
			_set_save_status("구매 · 착용 완료 ✓")
			_show_toast("%s 구매 및 착용 완료!" % Data.GEAR[id])
		else:
			_set_save_status("구매 완료 ✓")
			_show_toast("%s 구매 완료! 탭하여 착용하세요." % Data.GEAR[id])
	elif str(calc.error) == "limit":
		pending = id
		previous = category
		_set_save_status("교체할 장비 선택")
		_show_toast("%s 구매 완료! 교체할 장비를 선택하세요." % Data.GEAR[id])
	else:
		_set_save_status("구매 완료 ✓")
		_show_toast("%s 구매 완료! 탭하여 착용하세요." % Data.GEAR[id])
	refresh()
	if api and api.is_remote():
		_load_remote_locker()


func _open_level_guide() -> void:
	if busy or popup:
		return
	AppState.play_sfx("S05")
	var lv: int = int(AppState.player.level)
	var card := _open_popup_shell(Vector2(560, 420), "")
	caption(card, "Title", Rect2(28, 30, 504, 48), "레벨별 장착 한도 안내", 30, INK)
	var body_lines := [
		"기본 장갑 1개를 포함해 직급 레벨에 따라",
		"동시에 착용할 수 있는 장비 수가 늘어납니다.",
		"",
		"• Lv.1~2  :  최대 2개%s" % ("   ← 현재" if lv <= 2 else ""),
		"• Lv.3~4  :  최대 3개%s" % ("   ← 현재" if lv in [3, 4] else ""),
		"• Lv.5~6  :  최대 4개%s" % ("   ← 현재" if lv >= 5 else ""),
	]
	var body := caption(card, "Body", Rect2(44, 92, 472, 210), "\n".join(body_lines), 22, TEAL)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close_btn := Button.new()
	close_btn.name = "Option0"
	close_btn.text = "닫기"
	if catalog and Style.image_button(close_btn, catalog, "locker.detail_close"):
		close_btn.text = ""
	else:
		Style.button(close_btn, GOLD)
	close_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	close_btn.pressed.connect(func():
		AppState.play_sfx("S03")
		dismiss())
	put(card, close_btn, "Option0", Rect2(168, 324, 224, 68))


func _open_effect_guide(idx: int) -> void:
	if busy or popup:
		return
	AppState.play_sfx("S05")
	var meta: Dictionary = EFFECT_META[idx]
	var key: String = meta.key
	var ids: Array = AppState.player.equipped_ids
	var contrib := Gear.contributors(ids, key)
	var lines := PackedStringArray([meta.desc, ""])
	if contrib.is_empty():
		lines.append("현재 착용 중인 해당 효과 장비가 없어요.")
	else:
		for cid: String in contrib:
			lines.append("• %s  —  %s" % [Data.GEAR[cid], Gear.effect_text(cid)])
	var card := _open_popup_shell(Vector2(560, 420), "")
	caption(card, "Title", Rect2(28, 30, 504, 48), "%s 상세" % meta.title, 30, INK)
	var body := caption(card, "Body", Rect2(40, 96, 480, 206), "\n".join(lines), 22, TEAL)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close_btn := Button.new()
	close_btn.name = "Option0"
	close_btn.text = "닫기"
	if catalog and Style.image_button(close_btn, catalog, "locker.detail_close"):
		close_btn.text = ""
	else:
		Style.button(close_btn, GOLD)
	close_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	close_btn.pressed.connect(func():
		AppState.play_sfx("S03")
		dismiss())
	put(card, close_btn, "Option0", Rect2(168, 324, 224, 68))


func _select_tab(key: String) -> void:
	# 무음 규칙: 이미 선택된 탭 재터치는 무음.
	if category == key:
		return
	AppState.play_sfx("S05")
	_select(key)


func _select(key: String) -> void:
	category = key
	$Scroll.scroll_vertical = 0
	refresh()


func _on_card_pressed(id: String) -> void:
	if busy or popup:
		return
	if pending.is_empty() and not AppState.player.owned_ids.has(id):
		AppState.play_sfx("S05")
		_open_purchase(id)
		return
	_equip(id)


func _equip(id: String) -> void:
	if busy or popup:
		return
	var replacement := id if pending else ""
	var target := pending if pending else id
	if target == "G00" and AppState.player.equipped_ids.has("G00"):
		AppState.play_sfx("S18")
		_show_toast("장갑은 항상 착용해요.")
		return
	if not AppState.player.owned_ids.has(target):
		AppState.play_sfx("S18")
		_show_toast("다른 장비를 선택해 주세요.")
		return
	var calc := Gear.change(AppState.player.equipped_ids, AppState.player.level, target, replacement)
	if calc.has("error"):
		if str(calc.error) == "limit":
			AppState.play_sfx("S05")
			pending = target
			previous = category
			refresh()
			return
		AppState.play_sfx("S18")
		_show_toast("다른 장비를 선택해 주세요.")
		return
	busy = true
	var response: Dictionary = await api.equip_async(calc.ids)
	if not is_inside_tree():
		return
	busy = false
	var err_code := str(response.get("error", ""))
	if err_code.is_empty():
		AppState.play_sfx("S17")
		AppState.apply_player(response.player)
		pending = ""
		_set_save_status("저장됨 ✓")
		_select(target[0])
		if api and api.is_remote():
			_load_remote_locker()
	elif err_code in ["save", "NETWORK_ERROR", "TIMEOUT", "TEMPORARY_UNAVAILABLE"]:
		AppState.play_sfx("S18")
		_set_save_status("저장 실패", true)
		offer("장비 저장 실패", "이전 착용 상태를 유지합니다.\n다시 시도해 주세요.",
				{"다시 시도": _equip.bind(id), "취소": _cancel})
	else:
		AppState.play_sfx("S18")
		_show_toast(str(response.get("message", Dto.error_message(err_code))) if api and api.is_remote() else "다른 장비를 선택해 주세요.")
		if api and api.is_remote() and err_code == "REVISION_CONFLICT":
			_load_remote_locker()


func _cancel() -> void:
	if pending:
		pending = ""
		_select(previous)


func back() -> void:
	if not popup and pending:
		_cancel()
	else:
		super.back()
