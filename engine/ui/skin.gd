extends RefCounted

const INK := Color("2b1e17")
const CREAM := Color("fff6df")
const GOLD := Color("ffcb38")
const TEAL := Color("146d6f")
const MUTED := Color("6b5443")
const DANGER := Color("b3261e")
const AMOUNT := Color("8f4a00")
const DISPLAY := preload("res://ui/display_font.tres")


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
