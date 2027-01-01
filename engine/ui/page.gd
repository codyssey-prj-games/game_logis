extends Control
## 메인 장면의 한 화면. 하위 팝업은 현재 화면의 입력만 막는다.

signal closed
signal requested(id: String)
const Style := preload("res://ui/skin.gd")
const Rules := preload("res://scripts/rules.gd")
const Data := preload("res://data/mock_catalog.gd")
const Icons := preload("res://ui/icons.gd")
const Art := preload("res://ui/item_art.gd")
const INK := Style.INK
const PAPER := Style.CREAM
const GOLD := Style.GOLD
const TEAL := Style.TEAL
var api: Object
var catalog: RefCounted
var busy := false
var popup: ColorRect


func _ready() -> void:
	for child in get_children():
		if child is Button:
			Style.button(child, GOLD)
		if child is Panel:
			paint(child, PAPER)
	if has_node("Back"):
		$Back.pressed.connect(func():
			AppState.play_sfx("S03")
			back())
	if has_node("Close"):
		Style.button($Close, INK, true)
		$Close.pressed.connect(func():
			AppState.play_sfx("S03")
			back())
		$Backdrop.gui_input.connect(_outside)
	if has_node("BgArt"):
		get_viewport().size_changed.connect(func():
			if is_inside_tree() and has_node("BgArt"):
				$BgArt.queue_redraw())
	build()


func _find_stage() -> Control:
	var cur := get_parent()
	while cur:
		if cur is Control and cur.name == "Stage":
			return cur
		cur = cur.get_parent()
	return get_parent() as Control


func stage_canvas() -> Rect2:
	var stage := _find_stage()
	if stage and stage.scale.x > 0.0:
		var root := stage.get_parent() as Control
		if root and root.size.x > 0.0 and root.size.y > 0.0:
			return Rect2(-stage.position / stage.scale.x, root.size / stage.scale.x)
	return Rect2(0, 0, 720, 1280)


func safe_canvas() -> Rect2:
	var stage := _find_stage()
	if stage and stage.has_meta("safe_rect"):
		return stage.get_meta("safe_rect")
	return stage_canvas()


func draw_bg_cover(node: Control, asset_id: String) -> void:
	var tex: Texture2D = catalog.texture(asset_id) if catalog else null
	if not tex:
		return
	var canvas := stage_canvas()
	var scale_f := maxf(canvas.size.x / tex.get_width(), canvas.size.y / tex.get_height())
	var drawn := tex.get_size() * scale_f
	var rect := Rect2(canvas.get_center() - drawn * 0.5 - node.position, drawn)
	node.draw_texture_rect(tex, rect, false)


func draw_bg_cabinet(node: Control, asset_id: String) -> void:
	var tex: Texture2D = catalog.texture(asset_id) if catalog else null
	if not tex:
		return
	var canvas := stage_canvas()
	var rect := Rect2(canvas.position - node.position, canvas.size)
	node.draw_texture_rect(tex, rect, false)


func build() -> void:
	pass


func _outside(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		$Backdrop.accept_event()
		back()


func back() -> void:
	if busy:
		return
	if popup:
		dismiss()
	else:
		closed.emit()


func paint(panel: Panel, fill: Color, radius := 24) -> void:
	panel.add_theme_stylebox_override("panel", Style.panel(fill, radius, 5, 5))


func clear_list(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func put(parent: Node, node: Control, id: String, box: Rect2) -> void:
	node.name = id
	parent.add_child(node)
	node.position = box.position
	node.size = box.size


func caption(parent: Node, id: String, box: Rect2, value: String, font_size := 26, color := INK) -> Label:
	var node := Label.new()
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.mouse_filter = MOUSE_FILTER_IGNORE
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",color)
	node.text = value
	node.clip_text = true
	put(parent,node,id,box)
	return node


func action(parent: Node, id: String, box: Rect2, value: String, callback: Callable,
		fill := GOLD, font_size := 26, sfx := "S05") -> Button:
	var node := Button.new()
	node.text = value
	node.add_theme_font_size_override("font_size",font_size)
	Style.button(node,fill,fill == TEAL or fill == INK)
	node.pressed.connect(func():
		if not sfx.is_empty():
			AppState.play_sfx(sfx)
		callback.call())
	put(parent,node,id,box)
	return node


func illustration(parent: Node, box: Rect2, id: String) -> Control:
	var canvas := Control.new()
	canvas.mouse_filter = MOUSE_FILTER_IGNORE
	put(parent,canvas,"Icon",box)
	canvas.draw.connect(Art.render.bind(canvas,id))
	return canvas


func freeze_input(locked: bool) -> void:
	set_focus_behavior_recursive(FOCUS_BEHAVIOR_DISABLED if locked else FOCUS_BEHAVIOR_INHERITED)
	set_mouse_behavior_recursive(MOUSE_BEHAVIOR_DISABLED if locked else MOUSE_BEHAVIOR_INHERITED)


func dismiss() -> void:
	if popup:
		remove_child(popup)
		popup.queue_free()
		popup = null
		freeze_input(false)


func offer(title: String, message: String, options: Dictionary, icon := "") -> void:
	dismiss()
	freeze_input(true)
	popup = ColorRect.new()
	popup.color = Color(0,0,0,0.65)
	popup.mouse_behavior_recursive = MOUSE_BEHAVIOR_ENABLED
	popup.focus_behavior_recursive = FOCUS_BEHAVIOR_ENABLED
	put(self,popup,"Options",Rect2(-1200,-1400,3120,4080))
	var card_w := 604.0
	var pad_x := 44.0
	var inner_w := card_w - pad_x * 2.0
	var pad_top := 42.0
	var pad_bot := 50.0
	var title_h := 52.0
	var icon_h := 210.0 if icon != "" else 0.0
	var icon_gap := 16.0 if icon != "" else 0.0
	var btn_h := 80.0
	var btn_gap := 14.0
	var card := Panel.new()
	var is_danger := title.contains("실패") or title.contains("충전") or title.contains("부족")
	card.add_theme_stylebox_override("panel", Style.modal_panel_asset(is_danger))
	var title_label := caption(card,"Title",Rect2(pad_x, pad_top, inner_w, title_h),title,34)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var y := pad_top + title_h + 16.0
	if icon != "":
		illustration(card,Rect2((card_w - 210.0) * 0.5, y, 210.0, icon_h),icon)
		y += icon_h + icon_gap
	var body := caption(card,"Body",Rect2(pad_x, y, inner_w, 44.0),message,24,TEAL)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var body_h := Style.measure_wrapped_height(body, inner_w, 24, 40.0)
	body.size.y = body_h
	y += body_h + 28.0
	var first_btn: Button = null
	var i := 0
	for label in options:
		var handler: Callable = options[label]
		var opt_sfx := "S03" if label in ["닫기", "취소", "로비로 돌아가기", "중단"] else (
				"S04" if label in ["확인", "다시 시도", "구매 결과 미리보기"] else (
				"" if label == "시청 완료" else "S05"))
		var btn := action(card,"Option%d" % i,Rect2(pad_x, y, inner_w, btn_h),
				label,_choose.bind(handler),GOLD if i == 0 else PAPER,26,opt_sfx)
		Style.asset_button(btn, "gold" if i == 0 else "cream")
		if i == 0:
			first_btn = btn
		y += btn_h + btn_gap
		i += 1
	var card_h := (y - (btn_gap if i > 0 else 0.0)) + pad_bot
	put(popup,card,"Card",Rect2(1560.0 - card_w * 0.5, 2040.0 - card_h * 0.5, card_w, card_h))
	if first_btn:
		first_btn.grab_focus()


func _choose(handler: Callable) -> void:
	dismiss()
	if handler.is_valid():
		handler.call()


func notify_user(title: String, message: String) -> void:
	offer(title,message,{"확인":Callable()})
