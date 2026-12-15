extends RefCounted
## 작은 배지와 제품의 임시 그림. 100×100 중심 좌표로 그린다.
const Style := preload("res://ui/skin.gd")
const INK := Style.INK
const GOLD := Style.GOLD
const PAPER := Style.CREAM
const COLORS := ["5dbcb3","f48e78","ffc444","80a9e1","d491cc","90bd7b"]


static func box(c: Control, rect: Rect2, color: Color, radius := 8) -> void:
	c.draw_style_box(Style.panel(color,radius,4),rect)


static func render(c: Control, id: String) -> void:
	var ratio := minf(c.size.x,c.size.y) / 100.0
	c.draw_set_transform(c.size / 2 - Vector2(50,50)*ratio,0,Vector2.ONE*ratio)
	if id == "qr":
		box(c,Rect2(0,0,100,100),Color.WHITE)
		for point in [Vector2(11,11),Vector2(63,11),Vector2(11,63)]:
			box(c,Rect2(point,Vector2(26,26)),PAPER,2)
			c.draw_rect(Rect2(point + Vector2(8,8),Vector2(10,10)),INK)
		c.draw_line(Vector2(18,83),Vector2(83,18),Color("d14a34"),7,true)
		return
	if id == "crown":
		preload("res://ui/icons.gd").shape(c,[Vector2(17,78),Vector2(8,23),Vector2(34,42),Vector2(50,12),Vector2(66,42),Vector2(92,23),Vector2(83,78)],GOLD,6)
		c.draw_circle(Vector2(50,55),7,Color("db503f"))
		return
	var index := id.to_int()
	var tint := Color(COLORS[absi(index) % COLORS.size()])
	if id.begins_with("snack-"):
		snack(c,absi(index),tint)
		return
	match id[0]:
		"H":
			box(c,Rect2(11,20,73,58),tint,26)
			box(c,Rect2(12,59,85,19),PAPER)
			c.draw_circle(Vector2(50,38),9,INK)
		"F":
			c.draw_line(Vector2(5,42),Vector2(95,42),INK,8)
			for x in [27,73]:
				c.draw_circle(Vector2(x,51),22,INK)
				c.draw_circle(Vector2(x,51),17,tint)
				c.draw_line(Vector2(x-6,53),Vector2(x+4,42),PAPER,5,true)
		"G":
			if id == "G00":
				tint = Color("ef5c45")
			for i in 4:
				box(c,Rect2(28+i*14,8+absi(i-1)*5,18,46),tint)
			box(c,Rect2(9,37,32,33),tint)
			box(c,Rect2(24,37,65,47),tint,16)
			c.draw_rect(Rect2(30,32,53,18),tint)
			box(c,Rect2(27,76,57,17),PAPER)
		"S":
			box(c,Rect2(11,16,47,61),tint)
			box(c,Rect2(11,48,82,35),tint,16)
			box(c,Rect2(9,71,87,16),PAPER)
			c.draw_line(Vector2(39,41),Vector2(55,41),INK,5)
		"T":
			box(c,Rect2(38,27,24,65),tint)
			box(c,Rect2(11,12,78,34),GOLD)
			box(c,Rect2(59,7,27,45),tint)


static func snack(c: Control, index: int, tint: Color) -> void:
	if index in [1,3,10,11,12]:
		box(c,Rect2(34,4,32,29),PAPER)
		box(c,Rect2(21,20,58,76),Color("83d2e8") if index == 1 else tint,15)
		box(c,Rect2(20,39,60,35),PAPER)
		c.draw_circle(Vector2(50,56),10,Style.TEAL)
	elif index in [2,6,18]:
		box(c,Rect2(21,24,60,65),tint,13)
		box(c,Rect2(13,17,76,18),PAPER)
		c.draw_circle(Vector2(50,55),12,INK)
	elif index in [4,9]:
		box(c,Rect2(21,5,58,84),Color("965237"))
		for x in [29,52]:
			for y in [12,32]:
				box(c,Rect2(x,y,19,17),Color("c77950"),3)
		box(c,Rect2(17,48,66,47),tint)
		c.draw_line(Vector2(30,71),Vector2(68,71),PAPER,7)
	elif index == 5:
		box(c,Rect2(5,23,90,55),Color("e29349"),26)
		for x in [34,54,74]:
			c.draw_line(Vector2(x,32),Vector2(x-9,47),PAPER,6,true)
	else:
		box(c,Rect2(16,10,68,80),tint)
		for y in [17,82]:
			c.draw_line(Vector2(20,y),Vector2(80,y),INK,4)
		c.draw_circle(Vector2(50,50),22,PAPER)
		c.draw_string(c.get_theme_default_font(),Vector2(22,59),str(index),HORIZONTAL_ALIGNMENT_CENTER,56,24,INK)
