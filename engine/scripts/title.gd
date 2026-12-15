extends Control

signal tapped
signal sound_requested
const UiStyle := preload("res://ui/skin.gd")
const Copy := preload("res://data/copy.gd")
const Icons := preload("res://ui/icons.gd")
var logo_texture: Texture2D
var stamp: Tween
var catalog: RefCounted
var safe := Vector2.ZERO


func _ready() -> void:
	UiStyle.meter($Progress, UiStyle.GOLD)
	$Sound.flat = true
	$Sound.pressed.connect(sound_requested.emit)
	$Sound.draw.connect(func():
		if not $Sound.get_theme_stylebox("normal") is StyleBoxTexture:
			Icons.sound($Sound, AppState.muted))
	AppState.sound_changed.connect(_sound)
	$Version.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	$Logo.draw.connect(func(): Icons.logo($Logo, logo_texture))


func fit(inset: Vector2) -> void:
	safe = inset
	var width := 389.0 if inset.x < 80 else (720 + inset.x * 2) * 0.41
	if not logo_texture:
		width = 580
	UiStyle.place($Logo, 360 - width / 2, 43 - inset.y * 0.60, width, width / 2)
	$Logo.pivot_offset = $Logo.size / 2
	UiStyle.place($Sound, 602 + inset.x, 20 - inset.y, 96, 96)
	for label in [$Percent, $Version, $Delay, $Studio, $Progress]:
		if not label.has_meta("base_y"):
			label.set_meta("base_y", label.position.y)
		label.position.y = label.get_meta("base_y") + inset.y


func _sound() -> void:
	if catalog:
		UiStyle.image_button($Sound, catalog, "title.sound_off" if AppState.muted else "title.sound_on",
				false, Vector2(17, 17))
	$Sound.queue_redraw()


func start(_cut: int, resources: RefCounted) -> void:
	catalog = resources
	set_logo(catalog.texture("title.logo"))
	fit(safe)
	_sound()
	var pill: Texture2D = catalog.texture("title.slow")
	if pill:
		$Delay.add_theme_stylebox_override("normal", UiStyle.surface(pill))
	$Delay.text = Copy.STALL.pick_random()
	display(0, false)
	if stamp:
		stamp.kill()
	$Logo.scale = Vector2.ONE * 1.45
	$Logo.modulate.a = 0
	stamp = create_tween()
	stamp.tween_property($Logo, "scale", Vector2.ONE * 0.94, 0.17).set_trans(Tween.TRANS_QUAD)
	stamp.parallel().tween_property($Logo, "modulate:a", 1.0, 0.14)
	stamp.tween_property($Logo, "scale", Vector2.ONE, 0.08)


func set_logo(texture: Texture2D) -> void:
	logo_texture = texture
	$Logo.queue_redraw()


func display(percent: int, stalled: bool) -> void:
	if $Progress.value != percent or not $Progress.get_theme_stylebox("background") is StyleBoxTexture:
		$Progress.value = percent
		UiStyle.gauge($Progress, catalog, "title", percent)
	$Percent.text = "%d%%" % percent
	$Delay.visible = stalled


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped.emit()
		accept_event()
