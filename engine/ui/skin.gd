extends RefCounted

const INK := Color("2b1e17")
const CREAM := Color("fff6df")
const GOLD := Color("ffcb38")
const TEAL := Color("146d6f")
const MUTED := Color("6b5443")
const DANGER := Color("b3261e")
const AMOUNT := Color("8f4a00")
const DISPLAY := preload("res://ui/display_font.tres")
const GOTHIC := preload("res://assets/fonts/Pretendard-Bold.ttf")
const _TEX_MODAL_BASE := "res://assets/Intro/ui/ui_error_modal_panel.webp"
# Single cohesive Pantry button family with full default/pressed/disabled sets
const _TEX_BTN_GOLD_DEF := "res://assets/Pantry/ui/btn_buy_price_default.webp"
const _TEX_BTN_GOLD_PRS := "res://assets/Pantry/ui/btn_buy_price_pressed.webp"
const _TEX_BTN_GOLD_DIS := "res://assets/Pantry/ui/btn_buy_price_disabled.webp"
const _TEX_BTN_TEAL_DEF := "res://assets/Pantry/ui/btn_rest_ad_bar_default.webp"
const _TEX_BTN_TEAL_PRS := "res://assets/Pantry/ui/btn_rest_ad_bar_pressed.webp"
const _TEX_BTN_TEAL_DIS := "res://assets/Pantry/ui/btn_rest_ad_bar_disabled.webp"
const _TEX_BTN_CREAM_SRC_DEF := "res://assets/Pantry/ui/btn_modal_close_default.webp"
const _TEX_BTN_CREAM_SRC_PRS := "res://assets/Pantry/ui/btn_modal_close_pressed.webp"
static var _tex_cache: Dictionary = {}


static func _cached_tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path] as Texture2D


## btn_modal_close_*.webp(460x126)의 중앙 라벨 영역(140..320)을 제외하고 좌·우 빈 영역을 이어
## btn_buy_price와 동일 규격의 순수 빈 크림 버튼 텍스처(280x126)를 런타임 캐싱한다.
static func _blank_cream_tex(path: String) -> Texture2D:
	var key := "blank_cream:" + path
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var src := _cached_tex(path)
	if not src:
		return null
	var src_img := src.get_image()
	if not src_img:
		return null
	if src_img.is_compressed():
		src_img.decompress()
	var w := src_img.get_width()
	var h := src_img.get_height()
	var left_w := 140
	var right_x := 320
	var right_w := w - right_x
	if right_w <= 0 or w < right_x:
		_tex_cache[key] = src
		return src
	var dst_img := Image.create(left_w + right_w, h, false, src_img.get_format())
	dst_img.blit_rect(src_img, Rect2i(0, 0, left_w, h), Vector2i.ZERO)
	dst_img.blit_rect(src_img, Rect2i(right_x, 0, right_w, h), Vector2i(left_w, 0))
	var out := ImageTexture.create_from_image(dst_img)
	_tex_cache[key] = out
	return out


static func slice9(texture: Texture2D, ml: float, mt: float, mr: float, mb: float,
		tint := Color.WHITE, pad := Vector4.ZERO, expand := 0.0) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.modulate_color = tint
	style.texture_margin_left = ml
	style.texture_margin_top = mt
	style.texture_margin_right = mr
	style.texture_margin_bottom = mb
	style.content_margin_left = pad.x
	style.content_margin_top = pad.y
	style.content_margin_right = pad.z
	style.content_margin_bottom = pad.w
	if expand != 0.0:
		style.expand_margin_left = expand
		style.expand_margin_top = expand
		style.expand_margin_right = expand
		style.expand_margin_bottom = expand
	return style


## 9-slice 모서리·테두리가 원본 2x 두께로 그려지지 않도록 기존 화면 축소 배율에 맞춰 리사이즈·캐싱한다.
static func _scaled_tex(tex: Texture2D, scale: float, key_prefix: String) -> Texture2D:
	if not tex:
		return null
	var key := "scaled:%s:%.3f" % [key_prefix, scale]
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var img := tex.get_image()
	if not img:
		return tex
	if img.is_compressed():
		img.decompress()
	var nw := maxi(4, roundi(float(img.get_width()) * scale))
	var nh := maxi(4, roundi(float(img.get_height()) * scale))
	img.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
	var out := ImageTexture.create_from_image(img)
	_tex_cache[key] = out
	return out


## 기존 일반 팝업 빈 프레임 애셋(Intro/ui_error_modal_panel)을 기존 title.error 배율(x0.656)로 9-slice 적용.
static func modal_panel_asset(_danger := false) -> StyleBox:
	var tex := _cached_tex(_TEX_MODAL_BASE)
	if not tex:
		return panel(CREAM, 32, 8, 12)
	var scaled := _scaled_tex(tex, 0.656, _TEX_MODAL_BASE)
	return slice9(scaled, 42.0, 42.0, 42.0, 42.0)


## 동일 패밀리(Pantry btn_buy_price / btn_rest_ad_bar / btn_modal_close) 9-slice 공용 버튼("gold" | "cream" | "teal").
## 모든 variant가 별도의 _default + _pressed + _disabled 세트를 가지며, 기존 화면 배율(x0.58) 및 고딕체(Pretendard-Bold)를 사용한다.
static func asset_button(node: Button, variant := "gold") -> bool:
	var ntex: Texture2D
	var ptex: Texture2D
	var dtex: Texture2D
	var nkey := ""
	var pkey := ""
	var dkey := ""
	var fg := INK
	if variant == "gold":
		nkey = _TEX_BTN_GOLD_DEF
		pkey = _TEX_BTN_GOLD_PRS
		dkey = _TEX_BTN_GOLD_DIS
		ntex = _cached_tex(nkey)
		ptex = _cached_tex(pkey)
		dtex = _cached_tex(dkey)
		fg = INK
	elif variant == "teal":
		nkey = _TEX_BTN_TEAL_DEF
		pkey = _TEX_BTN_TEAL_PRS
		dkey = _TEX_BTN_TEAL_DIS
		ntex = _cached_tex(nkey)
		ptex = _cached_tex(pkey)
		dtex = _cached_tex(dkey)
		fg = Color.WHITE
	else:
		nkey = "blank_cream:" + _TEX_BTN_CREAM_SRC_DEF
		pkey = "blank_cream:" + _TEX_BTN_CREAM_SRC_PRS
		dkey = _TEX_BTN_GOLD_DIS
		ntex = _blank_cream_tex(_TEX_BTN_CREAM_SRC_DEF)
		ptex = _blank_cream_tex(_TEX_BTN_CREAM_SRC_PRS)
		dtex = _cached_tex(dkey)
		fg = INK
	if not ntex or not ptex:
		button(node, GOLD if variant == "gold" else (TEAL if variant == "teal" else CREAM), variant == "teal")
		return false
	if not dtex:
		dtex = ntex
		dkey = nkey
	const BTN_SCALE := 0.58
	var s_ntex := _scaled_tex(ntex, BTN_SCALE, nkey)
	var s_ptex := _scaled_tex(ptex, BTN_SCALE, pkey)
	var s_dtex := _scaled_tex(dtex, BTN_SCALE, dkey)
	var ml := 19.0
	var mt := 20.0
	var mr := 19.0
	var mb := 16.0
	var pad_def := Vector4(16.0, 0.0, 16.0, 5.0)
	var pad_prs := Vector4(16.0, 4.0, 16.0, 1.0)
	var pad_dis := Vector4(16.0, 1.0, 16.0, 1.0)
	var base := slice9(s_ntex, ml, mt, mr, mb, Color.WHITE, pad_def)
	var hover := slice9(s_ntex, ml, mt, mr, mb, Color(1.03, 1.03, 1.03, 1.0), pad_def)
	var down := slice9(s_ptex, ml, mt, mr, mb, Color.WHITE, pad_prs)
	var dis := slice9(s_dtex, ml, mt, mr, mb, Color.WHITE, pad_dis)
	node.flat = false
	node.set_meta("ui_btn_family", "pantry_btn_9slice")
	node.add_theme_font_override("font", GOTHIC)
	node.add_theme_stylebox_override("normal", base)
	node.add_theme_stylebox_override("hover", hover)
	node.add_theme_stylebox_override("pressed", down)
	node.add_theme_stylebox_override("hover_pressed", down)
	node.add_theme_stylebox_override("disabled", dis)
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
		node.add_theme_color_override(state, fg)
	node.add_theme_color_override("font_disabled_color", Color("7d7265"))
	return true


## 텍스트 줄바꿈 실제 필요 높이를 계산해 모달 본문 과다 여백이나 잘림을 방지한다.
static func measure_wrapped_height(label: Label, max_width: float, font_size: int, min_h := 36.0) -> float:
	label.clip_text = false
	var font: Font = label.get_theme_font("font")
	if not font:
		font = ThemeDB.fallback_font
	var line_sp := float(label.get_theme_constant("line_spacing"))
	var para := TextParagraph.new()
	para.width = max_width
	para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var total_h := 0.0
	var total_lines := 0
	for raw_line: String in label.text.split("\n"):
		if raw_line.is_empty():
			total_h += font.get_height(font_size)
			total_lines += 1
			continue
		para.clear()
		para.add_string(raw_line, font, font_size)
		var lc := maxi(1, para.get_line_count())
		for li in lc:
			total_h += maxf(para.get_line_size(li).y, font.get_height(font_size))
		total_lines += lc
	if total_lines > 1:
		total_h += line_sp * float(total_lines - 1)
	return maxf(min_h, ceilf(total_h) + 8.0)


## 제목·대표 버튼·핵심 숫자용 서체. 유저 이름과 본문에는 기본 서체를 쓴다.
static func display(node: Control) -> void:
	node.add_theme_font_override("font", DISPLAY)


## 이미지 애셋과 같은 갈색 먹 테두리와 두꺼운 아랫단을 가진 판.
static func card(fill: Color, radius := 16, lip := 5, rim := 4) -> StyleBoxFlat:
	var box := panel(fill, radius, rim)
	box.border_width_bottom = rim + lip
	return box


static func panel(fill: Color, radius := 18, rim := 5, depth := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = INK
	box.set_border_width_all(rim)
	box.set_corner_radius_all(radius)
	box.shadow_color = INK
	box.shadow_offset = Vector2(0, depth)
	box.shadow_size = 1 if depth else 0
	return box


static func button(node: Button, fill := GOLD, light_text := false) -> void:
	node.add_theme_stylebox_override("normal", card(fill))
	node.add_theme_stylebox_override("hover", card(fill.lightened(0.1)))
	node.add_theme_stylebox_override("pressed", card(fill.darkened(0.13), 16, 1))
	node.add_theme_stylebox_override("disabled", card(Color("cfc4b0"), 16, 0))
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if light_text:
		for state in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
			node.add_theme_color_override(state, CREAM)


static func meter(node: ProgressBar, fill: Color) -> void:
	node.add_theme_stylebox_override("background", panel(INK, 6, 0))
	node.add_theme_stylebox_override("fill", panel(fill, 6, 0))


static func surface(texture: Texture2D, tint := Color.WHITE, inset := Vector2.ZERO) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.modulate_color = tint
	style.expand_margin_left = -inset.x
	style.expand_margin_right = -inset.x
	style.expand_margin_top = -inset.y
	style.expand_margin_bottom = -inset.y
	return style


static func image_button(node: Button, catalog: RefCounted, id: String, paired := true,
		inset := Vector2.ZERO, ink := INK) -> bool:
	var normal: Texture2D = catalog.texture(id + "_default" if paired else id)
	if not normal:
		button(node)
		return false
	var down: Texture2D = catalog.texture(id + "_pressed") if paired else null
	var base := surface(normal, Color.WHITE, inset)
	var pressed := surface(down if down else normal, Color.WHITE if down else Color("cccccc"), inset)
	node.flat = false
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["normal", "hover"]:
		node.add_theme_stylebox_override(state, base)
	for state in ["pressed", "hover_pressed"]:
		node.add_theme_stylebox_override(state, pressed)
	node.add_theme_stylebox_override("disabled", surface(normal, Color("aaaaaa"), inset))
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)
	return true


static func place(node: Control, x: float, y: float, w: float, h: float) -> void:
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)


static func picture(node: Control, texture: Texture2D) -> void:
	if texture:
		node.draw_texture_rect(texture, Rect2(Vector2.ZERO, node.size), false)


static func gauge(node: ProgressBar, catalog: RefCounted, prefix: String, value: int) -> void:
	var state := "fill" if prefix == "title" else (
			"critical" if value <= 10 else "warning" if value < 30 else "normal")
	var track: Texture2D = catalog.texture(prefix + ".track")
	var fill: Texture2D = catalog.texture(prefix + "." + state)
	if not track or not fill:
		meter(node, GOLD if prefix == "title" else preload("res://scripts/rules.gd").battery_color(value))
		return
	node.add_theme_stylebox_override("background", surface(track))
	# Keep the ends at their original scale. Only reveal the earned portion.
	var clipped := surface(fill)
	clipped.region_rect = Rect2(Vector2.ZERO, fill.get_size() * Vector2(node.ratio, 1))
	node.add_theme_stylebox_override("fill", clipped)
