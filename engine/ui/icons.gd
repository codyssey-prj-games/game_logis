extends RefCounted

const UiStyle := preload("res://ui/skin.gd")
const INK := UiStyle.INK
const GOLD := UiStyle.GOLD
const CREAM := UiStyle.CREAM


static func shape(c: Control, pts: Array, color: Color, width := 4.0) -> void:
	var path := PackedVector2Array(pts)
	c.draw_colored_polygon(path, color)
	if width > 0:
		path.append(path[0])
		c.draw_polyline(path, INK, width, true)


static func sound(c: Button, muted: bool) -> void:
	c.draw_set_transform(c.size / 2.0)
	if c.flat:
		c.draw_circle(Vector2.ZERO, 42, Color("fff2c9"))
	shape(c, [Vector2(-29,-10),Vector2(-17,-10),Vector2(0,-24),Vector2(0,24),Vector2(-17,10),Vector2(-29,10)], GOLD, 5)
	if muted:
		for d in [-1, 1]:
			c.draw_line(Vector2(9,-12*d),Vector2(32,12*d),Color("d64124"),7,true)
	else:
		for r in [17, 29]:
			c.draw_arc(Vector2.ZERO,r,-0.82,0.82,20,INK,5,true)


static func trophy(c: Control) -> void:
	for x in [32,70]:
		c.draw_circle(Vector2(x,42),13,INK,false,5,true)
	c.draw_line(Vector2(51,50),Vector2(51,77),INK,9)
	c.draw_line(Vector2(32,77),Vector2(70,77),INK,7)
	shape(c,[Vector2(29,23),Vector2(73,23),Vector2(70,49),Vector2(61,61),Vector2(41,61),Vector2(32,49)],GOLD,5)
	c.draw_line(Vector2(39,32),Vector2(41,45),CREAM,5,true)


static func gear(c: Control) -> void:
	var center := c.size / 2
	for i in 8:
		var v := Vector2.RIGHT.rotated(i * TAU / 8)
		c.draw_line(center + v * 17, center + v * 31, INK, 12,true)
	c.draw_circle(center, 24, INK)
	c.draw_circle(center, 11, CREAM)
	c.draw_circle(center, 7, UiStyle.TEAL)


static func badge(c: Control) -> void:
	c.draw_style_box(UiStyle.panel(INK, 13, 0), Rect2(10,161,408,62))
	c.draw_circle(Vector2(68,137), 20, UiStyle.TEAL)
	c.draw_string(c.get_theme_default_font(),Vector2(54,147),"?",HORIZONTAL_ALIGNMENT_CENTER,28,28,CREAM)
	c.draw_rect(Rect2(309,129,8,12), INK)


static func profile(c: Control) -> void:
	c.draw_style_box(UiStyle.panel(Color("7fcec0"), 12, 4),Rect2(0,0,100,102))
	c.draw_circle(Vector2(50,47),34,INK)
	c.draw_rect(Rect2(21,37,58,41),Color("eb965f"))
	c.draw_line(Vector2(23,39),Vector2(44,47),INK,7,true)
	c.draw_line(Vector2(77,39),Vector2(56,47),INK,7,true)
	for x in [38,62]:
		c.draw_circle(Vector2(x,51),4,INK)
	c.draw_line(Vector2(41,66),Vector2(59,66),INK,5)
	shape(c,[Vector2(8,98),Vector2(13,83),Vector2(32,75),Vector2(50,89),Vector2(68,75),Vector2(87,83),Vector2(92,98)], Color("305575"))


static func tail(c: Control) -> void:
	shape(c,[Vector2(242,98),Vector2(292,127),Vector2(283,98)],CREAM,5)
	c.draw_line(Vector2(239,96),Vector2(285,96),CREAM,9)


static func logo(c: Control, texture: Texture2D) -> void:
	if texture:
		c.draw_texture_rect(texture,Rect2(Vector2.ZERO,c.size),false)
		return
	var font := c.get_theme_default_font()
	c.draw_set_transform(Vector2(290,160),-0.065)
	var crown := [Vector2(-79,-71), Vector2(-96,-138),Vector2(-43,-113),Vector2(0,-162),Vector2(43,-113),Vector2(96,-138),Vector2(79,-71)]
	shape(c,crown,GOLD,10)
	for tip in [crown[1],crown[3],crown[5]]:
		c.draw_circle(tip,13,INK)
		c.draw_circle(tip,7,GOLD)
	c.draw_circle(Vector2(0,-115),14,INK)
	c.draw_circle(Vector2(0,-115),8,Color("ff6040"))
	var origin := Vector2(-300,64)
	c.draw_string_outline(font,origin+Vector2(0,14),"물류왕",HORIZONTAL_ALIGNMENT_CENTER,600,164,38,INK)
	c.draw_string_outline(font,origin,"물류왕",HORIZONTAL_ALIGNMENT_CENTER,600,164,31,INK)
	c.draw_string_outline(font,origin,"물류왕",HORIZONTAL_ALIGNMENT_CENTER,600,164,12,GOLD)
	c.draw_string(font,origin,"물류왕",HORIZONTAL_ALIGNMENT_CENTER,600,164,GOLD)
	c.draw_set_transform(Vector2(493,247),0.2)
	shape(c,[Vector2(-34,-28),Vector2(34,-28),Vector2(34,28),Vector2(-34,28)],Color("e78a3a"),7)
	c.draw_rect(Rect2(-9,-24,18,22),CREAM)
	c.draw_line(Vector2(-20,14),Vector2(-4,14),INK,4)


const PHOTO_PALETTES := [
	Color("7fcec0"), Color("f4b860"), Color("9ab8f5"),
	Color("e9967a"), Color("b79ced"), Color("ffd233"),
]


const RING_INSETS := {
	"badge.ring": 0.028,
	"lobby.ring": 0.039,
	"badge.slot_default": 0.042,
	"badge.slot_selected": 0.042,
}


static func photo_preview(node: Control, catalog: RefCounted, photo_id: String, ring_id := "", high_res := false) -> void:
	var avatar: Texture2D = catalog.texture("profile." + photo_id) if catalog else null
	if not avatar and photo_id == "1A" and catalog:
		avatar = catalog.texture("badge.avatar" if high_res else "profile.lv1")
	var inset_ratio: float = float(RING_INSETS.get(ring_id, 0.0))
	var pad: float = node.size.x * inset_ratio
	var avatar_rect := Rect2(Vector2(pad, pad), Vector2(node.size.x - pad * 2.0, node.size.x - pad * 2.0))
	if avatar:
		node.draw_texture_rect(avatar, avatar_rect, false)
	else:
		var lv := clampi(photo_id[0].to_int(), 1, 6) if photo_id.length() >= 1 else 1
		var variant := photo_id[1] if photo_id.length() >= 2 else "A"
		var radius := minf(node.size.x, node.size.y) * 0.48
		var center := node.size / 2.0
		var fill: Color = PHOTO_PALETTES[lv - 1]
		if variant == "B":
			fill = fill.lightened(0.14)
		elif variant == "C":
			fill = fill.darkened(0.12)
		node.draw_circle(center, radius, fill)
		node.draw_circle(center - Vector2(0, radius * 0.12), radius * 0.34, Color("eb965f"))
		node.draw_circle(center + Vector2(-radius * 0.12, -radius * 0.14), radius * 0.06, INK)
		node.draw_circle(center + Vector2(radius * 0.12, -radius * 0.14), radius * 0.06, INK)
		if variant == "C":
			node.draw_arc(center - Vector2(0, radius * 0.04), radius * 0.16, 0.2, PI - 0.2, 12, INK, 2.5, true)
		else:
			node.draw_line(center + Vector2(-radius * 0.12, radius * 0.02), center + Vector2(radius * 0.12, radius * 0.02), INK, 2.5, true)
		var font := node.get_theme_default_font()
		var font_size := maxi(14, roundi(node.size.x * 0.24))
		node.draw_string_outline(font, Vector2(0, node.size.y * 0.86), photo_id,
				HORIZONTAL_ALIGNMENT_CENTER, node.size.x, font_size, 5, INK)
		node.draw_string(font, Vector2(0, node.size.y * 0.86), photo_id,
				HORIZONTAL_ALIGNMENT_CENTER, node.size.x, font_size, Color.WHITE)
	var ring: Texture2D = catalog.texture(ring_id) if catalog and not ring_id.is_empty() else null
	if ring:
		node.draw_texture_rect(ring, Rect2(Vector2.ZERO, ring.get_size() * node.size.x / ring.get_width()), false)


static func portrait(node: Control, catalog: RefCounted, avatar_id: String, ring_id: String) -> void:
	var avatar: Texture2D = catalog.texture(avatar_id)
	if not avatar:
		if avatar_id.begins_with("profile.") and avatar_id.length() == 10:
			photo_preview(node, catalog, avatar_id.trim_prefix("profile."), ring_id)
			return
		node.draw_set_transform(Vector2.ZERO, 0, node.size / Vector2(100, 102))
		profile(node)
		return
	UiStyle.picture(node, avatar)
	var ring: Texture2D = catalog.texture(ring_id)
	if ring:
		node.draw_texture_rect(ring, Rect2(Vector2.ZERO, ring.get_size() * node.size.x / ring.get_width()), false)
