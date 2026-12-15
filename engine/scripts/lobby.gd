extends Control

signal requested(id: String)
signal sound_requested
const UiStyle := preload("res://ui/skin.gd")
const Icons := preload("res://ui/icons.gd")
const Rules := preload("res://scripts/rules.gd")
const Copy := preload("res://data/copy.gd")
const Data := preload("res://data/mock_catalog.gd")
var catalog: RefCounted
var blink: Tween
var bubble_time: Timer
var styled := false


func _ready() -> void:
	UiStyle.button($Badge, UiStyle.CREAM)
	UiStyle.button($Locker, UiStyle.GOLD)
	UiStyle.button($Pantry, UiStyle.TEAL, true)
	UiStyle.button($Depart)
	for button in [$Sound, $Ranking, $Settings]:
		UiStyle.button(button, UiStyle.CREAM)
	$Help.pressed.connect(requested.emit.bind("badge"))
	$Photo.draw.connect(_photo)
	$Coin.draw.connect(func(): UiStyle.picture($Coin, catalog.texture("lobby.won")))
	$Sound.draw.connect(func():
		if not $Sound.get_theme_stylebox("normal") is StyleBoxTexture:
			Icons.sound($Sound, AppState.muted))
	$Pantry.tooltip_text = "탕비실 · 간식·휴식"
	$Sound.pressed.connect(sound_requested.emit)
	$Sound.tooltip_text = "소리"
	$Ranking.tooltip_text = "랭킹"
	$Settings.tooltip_text = "설정"
	$Badge.pressed.connect(requested.emit.bind("badge"))
	$Ranking.pressed.connect(requested.emit.bind("ranking"))
	$Settings.pressed.connect(requested.emit.bind("settings"))
	$Locker.pressed.connect(requested.emit.bind("locker"))
	$Pantry.pressed.connect(requested.emit.bind("pantry"))
	$Depart.pressed.connect(requested.emit.bind("brief"))
	$Bubble.add_theme_stylebox_override("normal", UiStyle.panel(UiStyle.CREAM, 24, 5, 4))

	bubble_time = Timer.new()
	bubble_time.one_shot = true
	bubble_time.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(bubble_time)
	bubble_time.timeout.connect($Bubble.hide)
	AppState.player_changed.connect(refresh)
	AppState.sound_changed.connect(_sound)


func _photo() -> void:
	if not catalog or AppState.player.is_empty():
		return
	Icons.portrait($Photo, catalog, AppState.player.avatar_asset_id, "lobby.ring")


func fit(inset: Vector2) -> void:
	for node in get_children():
		if not node is Control:
			continue
		if not node.has_meta("origin"):
			node.set_meta("origin", node.position)
		var offset := Vector2(-inset.x, -inset.y)
		if node in [$Sound, $Ranking, $Settings, $Pantry]:
			offset.x = inset.x
		elif node in [$Depart, $Mock]:
			offset = Vector2(0, inset.y)
		elif node == $Bubble:
			offset = Vector2(0, -inset.y * 0.45)
		if node in [$Locker, $Pantry]:
			offset.y = -inset.y * 0.45
		node.position = node.get_meta("origin") + offset


func _sound() -> void:
	if catalog:
		UiStyle.image_button($Sound, catalog, "lobby.sound_off" if AppState.muted else "lobby.sound_on",
				false, Vector2(17, 17))
	$Sound.queue_redraw()


func _style() -> void:
	styled = true
	UiStyle.image_button($Badge, catalog, "lobby.badge", false)
	if UiStyle.image_button($Help, catalog, "lobby.help", true, Vector2(29, 27.5)):
		$Help.text = ""
	_sound()
	if not UiStyle.image_button($Ranking, catalog, "lobby.trophy", false, Vector2(17, 17)):
		$Ranking.draw.connect(func(): Icons.trophy($Ranking))
	if not UiStyle.image_button($Settings, catalog, "lobby.gear", false, Vector2(17, 17)):
		$Settings.draw.connect(func(): Icons.gear($Settings))
	for tag in [$Locker, $Pantry]:
		if UiStyle.image_button(tag, catalog, "lobby.locker" if tag == $Locker else "lobby.pantry"):
			for state in ["normal", "pressed", "disabled"]:
				var box: StyleBox = tag.get_theme_stylebox(state)
				box.content_margin_left = 61
				box.content_margin_bottom = 27
	var rank: Texture2D = catalog.texture("lobby.rank")
	if rank:
		$Rank.add_theme_stylebox_override("normal", UiStyle.surface(rank))
	var bubble: Texture2D = catalog.texture("lobby.bubble")
	if bubble:
		var style := UiStyle.surface(bubble)
		style.content_margin_bottom = 22
		style.content_margin_left = 17
		style.content_margin_right = 17
		$Bubble.add_theme_stylebox_override("normal", style)


func enter() -> void:
	refresh()
	$Bubble.text = Copy.ENTRY.pick_random()
	$Bubble.show()
	bubble_time.start(2.0)


func refresh() -> void:
	if not catalog:
		return
	if not styled:
		_style()
	var p := AppState.player
	var health: int = p.health_pct
	$Nickname.text = p.name if p.registered else "신입 사원"
	$Nickname.add_theme_font_size_override("font_size", 23 if $Nickname.text.length() > 6 else 28)
	$Rank.add_theme_font_size_override("font_size", 14 if p.level == 4 else 16)
	$Rank.text = "Lv.%d %s" % [p.level, p.rank]
	$Balance.text = Rules.won(p.balance_krw)
	$Photo.queue_redraw()
	$Health.text = "%d%%" % health
	$Battery.value = health
	UiStyle.gauge($Battery, catalog, "lobby", health)
	$Depart.text = "형님 출격  ›" if Rules.can_work(health) else "체력 충전 필요!"
	UiStyle.image_button($Depart, catalog, "lobby.start" if Rules.can_work(health) else "lobby.charge",
			true, Vector2.ZERO, UiStyle.INK if Rules.can_work(health) else Color.WHITE)
	var worn := PackedStringArray()
	for id in p.equipped_ids:
		worn.append(Data.GEAR[id])
	$Mock.tooltip_text = " / ".join(worn)
	$Mock.visible = p.equipped_ids != ["G00"]
	$Mock.text = " / ".join(worn)
	$Mock.add_theme_constant_override("outline_size", 5)
	$Mock.add_theme_color_override("font_outline_color", UiStyle.INK)
	$Mock.add_theme_color_override("font_color", Color.WHITE)
	$Mock.add_theme_font_size_override("font_size",16 if $Mock.text.length() > 42 else 18)
	$Mock.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if blink:
		blink.kill()
	$Health.modulate = Color.WHITE
	$Battery.modulate = Color.WHITE
	$Health.add_theme_color_override("font_color", Rules.battery_color(health) if health < 30 else UiStyle.INK)
	if health <= 10:
		blink = create_tween().set_loops()
		blink.tween_property($Health, "modulate:a", 0.35, 0.45)
		blink.parallel().tween_property($Battery,"modulate:a",0.35,0.45)
		blink.tween_property($Health, "modulate:a", 1.0, 0.45)
		blink.parallel().tween_property($Battery,"modulate:a",1.0,0.45)
