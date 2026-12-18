extends Control

signal requested(id: String)
signal sound_requested
signal pose_changed(pose_id: String)
const UiStyle := preload("res://ui/skin.gd")
const Icons := preload("res://ui/icons.gd")
const Rules := preload("res://scripts/rules.gd")
const Copy := preload("res://data/copy.gd")
const Data := preload("res://data/mock_catalog.gd")
const CELEBRATE_MS := 3000
const IDLE_TRIGGER_MS := 10000
const IDLE_POSE_MS := 4000
const IDLE_COOLDOWN_MS := 30000
var catalog: RefCounted
var blink: Tween
var bubble_time: Timer
var styled := false
var active_pose := "lobby.room"
var pose_suspended := false
var celebrated_ids := {}
var celebrate_until := 0
var last_input_at := 0
var idle_pose_until := 0
var next_idle_at := 0


func _ready() -> void:
	UiStyle.button($Badge, UiStyle.CREAM)
	UiStyle.button($Locker, UiStyle.GOLD)
	UiStyle.button($Pantry, UiStyle.TEAL, true)
	UiStyle.button($Depart)
	for button in [$Sound, $Ranking, $Settings]:
		UiStyle.button(button, UiStyle.CREAM)
	$Help.visible = false
	$Help.disabled = true
	$Photo.draw.connect(_photo)
	$Coin.draw.connect(func(): UiStyle.picture($Coin, catalog.texture("lobby.won")))
	$Sound.draw.connect(func():
		if not $Sound.get_theme_stylebox("normal") is StyleBoxTexture:
			Icons.sound($Sound, AppState.muted))
	$Sound.pressed.connect(sound_requested.emit)
	for pair: Array in [[$Badge, "badge", "S03"], [$Ranking, "ranking", "S03"], [$Settings, "settings", "S03"],
			[$Locker, "locker", "S03"], [$Pantry, "pantry", "S03"], [$Depart, "brief", "S04"]]:
		var btn: Button = pair[0]
		var route_id: String = pair[1]
		var sfx_id: String = pair[2]
		btn.pressed.connect(func():
			AppState.play_sfx(sfx_id)
			requested.emit(route_id))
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
	var photo_id: String = AppState.player.get("photo_id", "1A")
	Icons.photo_preview($Photo, catalog, photo_id, "lobby.ring", false)


func fit(inset: Vector2) -> void:
	for node in get_children():
		if not node is Control:
			continue
		if not node.has_meta("origin"):
			node.set_meta("origin", node.position)
		var offset := Vector2(-inset.x, -inset.y)
		if node in [$Sound, $Ranking, $Settings, $Pantry]:
			offset.x = inset.x
		elif node == $Depart:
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
	_sound()
	if not UiStyle.image_button($Ranking, catalog, "lobby.trophy", false, Vector2(17, 17)):
		$Ranking.draw.connect(func(): Icons.trophy($Ranking))
	if not UiStyle.image_button($Settings, catalog, "lobby.gear", false, Vector2(17, 17)):
		$Settings.draw.connect(func(): Icons.gear($Settings))
	for tag in [$Locker, $Pantry]:
		if UiStyle.image_button(tag, catalog, "lobby.locker" if tag == $Locker else "lobby.pantry"):
			tag.text = ""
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
	pose_suspended = false
	last_input_at = Time.get_ticks_msec()
	refresh()
	$Bubble.text = Copy.ENTRY.pick_random()
	$Bubble.show()
	bubble_time.start(2.0)


func trigger_celebration(result_id: String, now := -1) -> bool:
	if result_id.is_empty() or celebrated_ids.has(result_id):
		return false
	celebrated_ids[result_id] = true
	if AppState.player.is_empty() or not Rules.can_work(AppState.player.health_pct):
		return false
	var t := Time.get_ticks_msec() if now < 0 else now
	celebrate_until = t + CELEBRATE_MS
	last_input_at = celebrate_until
	idle_pose_until = 0
	AppState.play_sfx("S29")
	evaluate_pose(t)
	return true


func suspend_poses() -> void:
	pose_suspended = true
	celebrate_until = 0
	idle_pose_until = 0
	last_input_at = Time.get_ticks_msec()
	evaluate_pose(last_input_at)


func resume_poses() -> void:
	pose_suspended = false
	last_input_at = Time.get_ticks_msec()
	evaluate_pose(last_input_at)


func _input(event: InputEvent) -> void:
	if not visible or pose_suspended or process_mode == Node.PROCESS_MODE_DISABLED:
		return
	var active: bool = (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey) and event.is_pressed()
	if active:
		var now := Time.get_ticks_msec()
		last_input_at = now
		if idle_pose_until > now:
			idle_pose_until = 0
			evaluate_pose(now)


func _process(_delta: float) -> void:
	if not visible or pose_suspended or AppState.player.is_empty():
		return
	evaluate_pose(Time.get_ticks_msec())


func evaluate_pose(now: int) -> String:
	if AppState.player.is_empty():
		return active_pose
	var health: int = AppState.player.health_pct
	if not Rules.can_work(health):
		celebrate_until = 0
		idle_pose_until = 0
	elif not pose_suspended:
		if celebrate_until <= now and idle_pose_until <= now and now >= next_idle_at and now - last_input_at >= IDLE_TRIGGER_MS:
			idle_pose_until = now + IDLE_POSE_MS
			next_idle_at = now + IDLE_COOLDOWN_MS
	var next := Rules.lobby_pose(health, 0 if pose_suspended else celebrate_until, 0 if pose_suspended else idle_pose_until, now)
	if next != active_pose:
		active_pose = next
		pose_changed.emit(active_pose)
	return active_pose


func refresh() -> void:
	if not catalog or AppState.player.is_empty():
		return
	if not styled:
		_style()
	var p := AppState.player
	var health: int = p.health_pct
	$Nickname.text = p.name if p.registered else "신입 사원"
	$Nickname.add_theme_font_size_override("font_size", 23 if $Nickname.text.length() > 6 else 28)
	$Rank.add_theme_font_size_override("font_size", 15 if p.level == 4 else 16)
	$Rank.text = "Lv.%d %s" % [p.level, p.rank]
	$Balance.text = Rules.won(p.balance_krw)
	$Photo.queue_redraw()
	$Health.text = "%d%%" % health
	$Battery.value = health
	UiStyle.gauge($Battery, catalog, "lobby", health)
	if UiStyle.image_button($Depart, catalog, "lobby.start" if Rules.can_work(health) else "lobby.charge",
			true, Vector2.ZERO, UiStyle.INK if Rules.can_work(health) else Color.WHITE):
		$Depart.text = ""
	else:
		$Depart.text = "형님 출격  ›" if Rules.can_work(health) else "체력 충전 필요!"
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
	evaluate_pose(Time.get_ticks_msec())
