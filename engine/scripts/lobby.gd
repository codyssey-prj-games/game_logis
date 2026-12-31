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
var _tall_phone := false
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
	for pair: Array in [[$Badge, "badge", "S07"], [$Ranking, "ranking", "S05"], [$Settings, "settings", "S05"],
			[$Locker, "locker", "S05"], [$Pantry, "pantry", "S05"], [$Depart, "brief", "S07"]]:
		var btn: Button = pair[0]
		var route_id: String = pair[1]
		var sfx_id: String = pair[2]
		btn.pressed.connect(func():
			AppState.play_sfx(sfx_id)
			requested.emit(route_id))
	$Bubble.add_theme_stylebox_override("normal", UiStyle.panel(UiStyle.CREAM, 24, 5, 4))

	UiStyle.display($Health)
	UiStyle.display($Balance)
	$Balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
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
	var was_tall := _tall_phone
	_tall_phone = inset.y > 40.0
	for node in get_children():
		if not node is Control:
			continue
		if not node.has_meta("origin"):
			node.set_meta("origin", node.position)
			node.set_meta("origin_size", node.size)
	if _tall_phone:
		# 630x1400 (tall phone): enlarge all lobby frames & buttons in exact 1:1 aspect ratio
		var k := 1.24
		var badge_orig: Vector2 = $Badge.get_meta("origin")
		var badge_anchor := Vector2(16.0 - inset.x, 15.0 - inset.y)
		for node in [$Badge, $Photo, $Nickname, $Rank, $Battery, $Health, $Coin, $Balance]:
			var orig_p: Vector2 = node.get_meta("origin")
			var orig_s: Vector2 = node.get_meta("origin_size")
			node.position = badge_anchor + (orig_p - badge_orig) * k
			node.size = orig_s * k
		var icon_sz := 112.0
		var icon_x := 708.0 + inset.x - icon_sz
		$Sound.position = Vector2(icon_x, 8.0 - inset.y)
		$Sound.size = Vector2(icon_sz, icon_sz)
		$Ranking.position = Vector2(icon_x, 114.0 - inset.y)
		$Ranking.size = Vector2(icon_sz, icon_sz)
		$Settings.position = Vector2(icon_x, 220.0 - inset.y)
		$Settings.size = Vector2(icon_sz, icon_sz)
		var bub_w := 580.0
		var bub_h := 139.0
		$Bubble.position = Vector2((720.0 - bub_w) * 0.5, 180.0)
		$Bubble.size = Vector2(bub_w, bub_h)
		var tag_w := 250.0
		var tag_h := 129.0
		$Locker.position = Vector2(18.0 - inset.x, 326.0)
		$Locker.size = Vector2(tag_w, tag_h)
		$Pantry.position = Vector2(702.0 + inset.x - tag_w, 326.0)
		$Pantry.size = Vector2(tag_w, tag_h)
		var dep_w := 604.0
		var dep_h := 141.0
		$Depart.position = Vector2((720.0 - dep_w) * 0.5, 1280.0 + inset.y - 38.0 - dep_h)
		$Depart.size = Vector2(dep_w, dep_h)
		$Help.position = $Help.get_meta("origin") + Vector2(-inset.x, -inset.y)
		$Help.size = $Help.get_meta("origin_size")
	else:
		for node in get_children():
			if not node is Control:
				continue
			node.size = node.get_meta("origin_size")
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
	_apply_responsive_fonts()
	if styled and was_tall != _tall_phone:
		_apply_chrome_scale()
	$Photo.queue_redraw()
	$Coin.queue_redraw()


func _icon_inset() -> Vector2:
	return Vector2(11, 11) if _tall_phone else Vector2(17, 17)


func _apply_responsive_fonts() -> void:
	var big := _tall_phone
	var nick_len: int = $Nickname.text.length()
	$Nickname.add_theme_font_size_override("font_size", (29 if nick_len > 6 else 35) if big else (23 if nick_len > 6 else 28))
	var lv := int(AppState.player.get("level", 1)) if not AppState.player.is_empty() else 1
	$Rank.add_theme_font_size_override("font_size", (21 if lv == 4 else 22) if big else (17 if lv == 4 else 18))
	$Rank.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	$Health.add_theme_font_size_override("font_size", 32 if big else 25)
	$Balance.add_theme_font_size_override("font_size", 34 if big else 27)
	$Bubble.add_theme_font_size_override("font_size", 28 if big else 22)


func _apply_chrome_scale() -> void:
	if not catalog:
		return
	var pad := _icon_inset()
	_sound()
	UiStyle.image_button($Ranking, catalog, "lobby.trophy", false, pad)
	UiStyle.image_button($Settings, catalog, "lobby.gear", false, pad)
	var bubble: Texture2D = catalog.texture("lobby.bubble")
	if bubble:
		var style := UiStyle.surface(bubble)
		style.content_margin_bottom = 27 if _tall_phone else 22
		style.content_margin_left = 21 if _tall_phone else 17
		style.content_margin_right = 21 if _tall_phone else 17
		$Bubble.add_theme_stylebox_override("normal", style)


func _sound() -> void:
	if catalog:
		UiStyle.image_button($Sound, catalog, "lobby.sound_off" if AppState.muted else "lobby.sound_on",
				false, _icon_inset())
	$Sound.queue_redraw()


func _style() -> void:
	styled = true
	UiStyle.image_button($Badge, catalog, "lobby.badge", false)
	_sound()
	if not UiStyle.image_button($Ranking, catalog, "lobby.trophy", false, _icon_inset()):
		$Ranking.draw.connect(func(): Icons.trophy($Ranking))
	if not UiStyle.image_button($Settings, catalog, "lobby.gear", false, _icon_inset()):
		$Settings.draw.connect(func(): Icons.gear($Settings))
	for tag in [$Locker, $Pantry]:
		if UiStyle.image_button(tag, catalog, "lobby.locker" if tag == $Locker else "lobby.pantry"):
			tag.text = ""
	var rank: Texture2D = catalog.texture("lobby.rank")
	if rank:
		$Rank.add_theme_stylebox_override("normal", UiStyle.surface(rank))
	_apply_chrome_scale()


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
	if AppState.player.is_empty() or not Rules.can_work_player(AppState.player):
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
	if not Rules.can_work_player(AppState.player):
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
	$Rank.text = "Lv.%d %s" % [p.level, p.rank]
	_apply_responsive_fonts()
	$Balance.text = Rules.won(p.balance_krw)
	$Photo.queue_redraw()
	$Health.text = "%d%%" % health
	$Battery.value = health
	UiStyle.gauge($Battery, catalog, "lobby", health)
	var can_work := Rules.can_work_player(p)
	if UiStyle.image_button($Depart, catalog, "lobby.start" if can_work else "lobby.charge",
			true, Vector2.ZERO, UiStyle.INK if can_work else Color.WHITE):
		$Depart.text = ""
	else:
		$Depart.text = "형님 출격  ›" if can_work else "체력 충전 필요!"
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
