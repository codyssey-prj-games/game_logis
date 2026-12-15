extends Control

signal confirmed(value: String)
signal cancelled
const UiStyle := preload("res://ui/skin.gd")
var kind := ""
var busy := false
var catalog: RefCounted


func _ready() -> void:
	$Card.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.CREAM, 32, 8, 12))
	$Input.add_theme_stylebox_override("normal", UiStyle.panel(Color.WHITE, 14, 4))
	var focus := UiStyle.panel(Color.WHITE, 14, 4)
	focus.border_color = UiStyle.TEAL
	$Input.add_theme_stylebox_override("focus", focus)
	UiStyle.button($Confirm)
	UiStyle.button($Cancel,UiStyle.CREAM)
	$Cancel.pressed.connect(cancelled.emit)
	$Close.pressed.connect(cancelled.emit)
	$Alert.draw.connect(func(): UiStyle.picture($Alert, catalog.texture("title.alert")))
	$Input.text_changed.connect(_count)
	$Confirm.pressed.connect(_submit)
	$Input.text_submitted.connect(func(_text): _submit())


func open(mode: String, title: String, body: String, action: String, tag := "물류왕   /   MOCK") -> void:
	kind = mode
	busy = false
	$Kicker.text = tag
	$Heading.text = title
	$Input.visible = mode in ["name","rename"]
	$Cancel.visible = mode in ["rename","settings","recover"]
	$Confirm.add_theme_font_size_override("font_size",26 if $Cancel.visible else 34)
	$Message.text = body
	$Message.modulate = Color.WHITE
	$Confirm.text = action
	$Confirm.disabled = false
	$Input.editable = true
	_layout()
	show()
	if $Input.visible:
		$Input.grab_focus()
	else:
		$Confirm.grab_focus()


func _layout() -> void:
	var rename := kind == "rename"
	var intro := kind in ["name", "retry", "release", "update"]
	$Dim.color = catalog.dim("badge.dim" if rename else "title.dim" if intro else "lobby.dim")
	$Alert.visible = intro and not $Input.visible
	$Close.visible = rename
	$Kicker.visible = rename or not intro
	if not intro and not rename:
		$Card.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.CREAM, 32, 8, 12))
		UiStyle.place($Card, 58, 356, 604, 560)
		UiStyle.place($Kicker, 80, 391, 560, 42)
		UiStyle.place($Heading, 80, 444, 560, 70)
		UiStyle.place($Message, 100, 545, 520, 170)
		UiStyle.place($Cancel, 100, 774, 190, 100)
		UiStyle.place($Confirm, 306 if $Cancel.visible else 128, 774, 316 if $Cancel.visible else 464, 100)
		UiStyle.button($Cancel, UiStyle.CREAM)
		UiStyle.button($Confirm)
		$Message.add_theme_font_size_override("font_size", 24)
		return
	var panel_id := "badge.rename" if rename else "title.name" if $Input.visible else "title.error"
	var panel: Texture2D = catalog.texture(panel_id)
	$Card.add_theme_stylebox_override("panel", UiStyle.surface(panel) if panel else UiStyle.panel(UiStyle.CREAM))
	UiStyle.place($Card, 44, 424 if rename else 430, 632, 432 if rename else 419)
	$Message.add_theme_font_size_override("font_size", 22)
	if $Input.visible:
		UiStyle.place($Kicker, 80, 450, 560, 32)
		UiStyle.place($Heading, 80, 482 if rename else 463, 560, 62)
		UiStyle.place($Input, 110, 553, 500, 78)
		UiStyle.place($Message, 94, 634, 532, 74)
		var field: Texture2D = catalog.texture("badge.field" if rename else "title.field")
		if field:
			for state in ["normal", "focus", "read_only"]:
				$Input.add_theme_stylebox_override(state, UiStyle.surface(field))
	else:
		UiStyle.place($Heading, 80, 545, 560, 66)
		UiStyle.place($Message, 94, 611, 532, 75)
	if rename:
		UiStyle.place($Cancel, 119, 717, 226, 91)
		UiStyle.place($Confirm, 375, 717, 226, 91)
		UiStyle.image_button($Cancel, catalog, "badge.cancel")
		UiStyle.image_button($Confirm, catalog, "badge.save")
		if UiStyle.image_button($Close, catalog, "badge.close", true, Vector2(14, 12.5)):
			$Close.text = ""
	else:
		UiStyle.place($Confirm, 130, 710 if $Input.visible else 699, 460, 97)
		UiStyle.image_button($Confirm, catalog, "title.confirm" if $Input.visible else "title.retry")


func _submit() -> void:
	if busy or not visible:
		return
	busy = true
	$Confirm.disabled = true
	$Input.editable = false
	confirmed.emit($Input.text)


func set_nickname(value: String) -> void:
	$Input.text = value
	$Input.select_all()
	_count(value)


func _count(value: String) -> void:
	if kind == "rename":
		$Kicker.text = "사원증   /   %d/8자" % value.length()


func reject(message: String) -> void:
	$Message.text = message
	$Message.modulate = Color("fd6140")
	$Confirm.text = "다시 시도"
	$Confirm.disabled = false
	$Input.editable = true
	$Input.grab_focus()
	busy = false


func close() -> void:
	kind = ""
	hide()
	$Input.clear()
