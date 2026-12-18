extends Control
## Mock 코드 드로잉. 리소스가 있는 슬롯은 해당 텍스처를 우선한다.

const Icons := preload("res://ui/icons.gd")
const ItemArt := preload("res://ui/item_art.gd")
const INK := Color("122b36")
const SUN := Color("ffcf4b")
const PAPER := Color("fff1cc")
const STEEL := Color("438487")
const SKIN := Color("dd8151")
const NAVY := Color("254966")
const DAWN := ["f8a552","e56e4a","fabe54","ed7950","f59a54","fdc973"]
var catalog: RefCounted
var cut := 1
var room := false
var room_pose := "lobby.room"
var canvas := Rect2(0, 0, 720, 1280)


func _ready() -> void:
	AppState.player_changed.connect(queue_redraw)


func prepare(resources: RefCounted, intro: int) -> void:
	room = false
	catalog = resources
	cut = intro
	queue_redraw()


func show_room(pose_id := "lobby.room") -> void:
	room = true
	room_pose = pose_id
	queue_redraw()


func set_room_pose(pose_id: String) -> void:
	if room_pose == pose_id:
		return
	if catalog and room_pose != "lobby.room":
		catalog.release(room_pose)
	room_pose = pose_id
	if room:
		queue_redraw()


func _draw() -> void:
	rect(-1600,-1600,3920,4480,INK)
	if room:
		if cover(room_pose) or (room_pose != "lobby.room" and cover("lobby.room")):
			return
		locker_room()
		if not slot("lobby.hero",Rect2(125,646,470,434)):
			draw_set_transform(Vector2(360,651),0,Vector2(0.92,0.92))
			hero()
			_equipment()
	else:
		if not cover("title.cut%02d" % cut):
			warehouse()
		if slot("title.scrim", Rect2(canvas.position.x, 930, canvas.size.x, canvas.end.y - 930)):
			return
		var clear := Color(0,0,0,0)
		var shade := Color(0,0,0,0.72)
		draw_polygon(PackedVector2Array([Vector2(0,852),Vector2(720,852),Vector2(720,1110),Vector2(0,1110)]),
				PackedColorArray([clear,clear,shade,shade]))
		rect(0,1110,720,170,shade)


func _equipment() -> void:
	var tool := 0
	for id in AppState.player.get("equipped_ids",[]):
		var tint := Color(ItemArt.COLORS[id.to_int() % 6])
		match id[0]:
			"H":
				poly([-76,31,-63,-6,-37,-24,38,-24,65,-8,77,31],tint,7)
				rect(-82,24,164,20,tint,6)
			"F":
				line(-71,48,71,48,tint,10)
			"G":
				if id != "G00":
					for side in [-1,1]:
						line(167*side,270,190*side,262,tint,12)
			"S":
				for side in [-1,1]:
					line(20*side,435,146*side,435,tint,11)
			"T":
				var x: int = [-108,76,-66][tool]
				rect(x,303,32,57,tint,5)
				rect(x+5,288,22,26,SUN,4)
				tool += 1


func cover(id: String) -> bool:
	if not catalog:
		return false
	var texture: Texture2D = catalog.texture(id)
	if not texture:
		return false
	var scale_xy := canvas.size / texture.get_size()
	var extent := texture.get_size() * maxf(scale_xy.x, scale_xy.y)
	draw_texture_rect(texture, Rect2(canvas.get_center() - extent / 2, extent), false)
	return true


func slot(id: String, bounds: Rect2) -> bool:
	if catalog == null:
		return false
	var texture: Texture2D = catalog.texture(id)
	if texture == null:
		return false
	draw_texture_rect(texture, bounds, false)
	return true


func rect(x: float,y: float,w: float,h: float,fill: Color,rim := 0) -> void:
	draw_rect(Rect2(x,y,w,h),fill)
	if rim:
		draw_rect(Rect2(x,y,w,h),INK,false,rim)


func poly(points: Array, color: Color, width := 5.0) -> void:
	var vertices := []
	for i in range(0,points.size(),2):
		vertices.append(Vector2(points[i],points[i+1]))
	Icons.shape(self, vertices, color, width)


func line(x: float,y: float,x2: float,y2: float,color: Color,width: float) -> void:
	draw_line(Vector2(x,y),Vector2(x2,y2),color,width,true)


func carton(x: int, y: int, w: int, h: int) -> void:
	rect(x,y,w,h,Color("c37a41"),6)
	rect(x+4,y+4,w*0.72,h-8,Color("eea954"))
	rect(x+w*0.28,y+4,w*0.17,h*0.35,PAPER)
	rect(x+12,y+h*0.48,w*0.34,h*0.4,PAPER)
	for i in [0,4,7,12,19,22]:
		rect(x+16+i,y+h*0.55,2,h*0.22,INK)


func warehouse() -> void:
	rect(0,-500,720,1700,Color(DAWN[cut-1]))
	var sun := Vector2(360,680)
	for i in 22:
		var ray := Vector2.UP.rotated(i*TAU/22+cut*0.07)*1280
		draw_colored_polygon(PackedVector2Array([sun,sun+ray,sun+ray.rotated(0.126)]),Color("fff6b941"))
	draw_circle(sun,270,Color("ffe59b"))
	for i in 11:
		var height := 100 + (i*143+cut*91)%210
		rect(i*71,890-height,70,height,Color("ca7546"))
		rect(i*71+9,906-height,43,15,Color("ffbd68"))
	for x in [28,672]:
		rect(x,0,20,960,INK)
		for y in [520,710,900]:
			line(x,y,360,780,INK,14)
		for i in 8:
			rect(x+3,i*60+10,5,20,STEEL)
	for i in 3:
		carton(-23+i*5,798-i*117,160-i*7,115)
		carton(557+i*11,780-i*113,180,111)
	rect(0,897,720,480,INK)
	draw_set_transform(Vector2(360,486),0,Vector2(1.09,1.09))
	hero()
	draw_set_transform(Vector2.ZERO)
	carton(-33,866,218,140)
	carton(561,858,175,143)


func locker_room() -> void:
	rect(0,-400,720,1750,Color("204650"))
	rect(0,0,720,304,Color("29555b"))
	for x in range(0,721,90):
		line(x,0,x,305,Color("1b404b"),4)
	rect(0,294,720,47,Color("3d7478"),6)
	rect(104,302,404,20,PAPER)
	rect(125,322,360,8,Color("99e4cb"))
	rect(0,373,720,566,INK)
	for i in 5:
		var x := -38+i*160
		var metal := Color("478f90") if i%2 == 0 else Color("407e82")
		rect(x,385,153,525,metal,5)
		line(x+7,391,x+7,900,Color("70b4a8"),5)
		rect(x+126,390,21,513,Color("2c666c"))
		for y in [540,554,568,797,811,825]:
			line(x+35,y+3,x+103,y+3,Color("69aba3"),6)
			line(x+35,y,x+103,y,Color("204650"),6)
		rect(x+16,637,21,70,Color("9dc2af"),4)
		rect(x+21,647,11,23,INK)
		rect(x+81,609,40,18,Color("d1d8ad"))
		for y in [407,869]:
			draw_circle(Vector2(x+136,y),4,INK)
	rect(0,906,720,454,Color("326065"))
	for x in range(-240,1000,120):
		line(x,906,(x-360)*2+360,1350,Color("244a53"),4)
	for y in [930,966,1027,1127,1265]:
		line(0,y,720,y,Color("244a53"),5)
	for x in [54,644]:
		rect(x,937,23,126,INK)
	rect(0,912,720,62,Color("af6338"),6)
	rect(0,915,720,25,Color("f2ae5b"))
	carton(-26,808,140,102)
	carton(590,831,151,79)
	draw_set_transform(Vector2(360,1058),0,Vector2(1,0.11))
	draw_circle(Vector2.ZERO,241,Color("152f38"))
	draw_set_transform(Vector2.ZERO)


func hero() -> void:
	# 유잭맨의 뒷모습. 좌우 대칭인 실루엣과 조끼의 반사띠.
	var origin := Vector2(360,651) if room else Vector2(360,486)
	var scale_factor := 0.92 if room else 1.09
	for side in [-1,1]:
		draw_set_transform(origin,0,Vector2(side*scale_factor,scale_factor))
		poly([2,328,115,326,131,414,25,418,12,364,-4,364], Color("875131"),8)
		poly([90,339,115,337,122,398,75,398],Color("633e2e"),0)
		poly([20,396,122,396,149,417,156,439,147,449,15,449],Color("263441"),8)
		line(20,435,149,435,Color("bb8050"),7)
		poly([110,120,165,130,198,166,226,246,205,274,148,284,113,251],SKIN,8)
		poly([154,199,189,184,215,239,202,255,167,267],Color("ffa265"),0)
		line(185,196,194,215,Color("ffcb8d"),6)
		poly([104,112,174,127,202,165,213,193,157,220,114,196],PAPER,7)
		poly([123,152,153,179,184,201,154,214,117,195],Color("c1ccc1"),0)
	draw_set_transform(origin,0,Vector2.ONE*scale_factor)
	poly([-55,51,55,51,65,97,107,121,0,183,-107,121,-65,97],SKIN,8)
	poly([-57,45,58,45,63,65,48,88,-42,80],Color("b05234"),0)
	poly([-64,37,-59,10,-37,-1,34,-1,62,17,64,48,50,73,28,66,0,78,-47,70],INK,8)
	poly([-50,20,-32,6,29,6,48,19,9,14,-22,20],Color("375064"),0)
	for x in [-63,63]:
		draw_circle(Vector2(x,56),15,INK)
		draw_circle(Vector2(x,56),9,SKIN)
	poly([-69,94,-152,120,-173,155,-147,232,-123,329,123,329,147,232,173,155,152,120,69,94,0,128],NAVY,9)
	poly([-129,128,-151,138,-158,163,-121,305,118,305,145,211,106,258,0,281,-104,257],Color("19364e"),0)
	poly([-84,102,-69,86,0,109,69,86,84,102,0,142],Color("386784"),7)
	for d in [-1,1]:
		line(119*d,122,82*d,268,SUN,21)
		line(119*d,122,82*d,268,PAPER,6)
	line(-133,271,133,271,SUN,24)
	line(-133,271,133,271,PAPER,7)
	rect(-128,302,256,34,INK,5)
	rect(-38,308,76,23,Color("647d82"))
	rect(-57,156,114,84,INK,6)
	draw_string(get_theme_default_font(),Vector2(-57,222),"C",HORIZONTAL_ALIGNMENT_CENTER,114,72,SUN)
	for x in [-44,44]:
		draw_circle(Vector2(x,168),3,STEEL)
