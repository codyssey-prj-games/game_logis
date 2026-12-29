extends Control

const Gate := preload("res://scripts/loading_gate.gd")
const MockApi := preload("res://scripts/mock_api.gd")
const HttpApi := preload("res://scripts/http_api.gd")
const Dto := preload("res://scripts/api_dto.gd")
const Rules := preload("res://scripts/rules.gd")
const Catalog := preload("res://scripts/asset_catalog.gd")
const Data := preload("res://data/mock_catalog.gd")
const Gear := preload("res://scripts/equipment.gd")
const PAGES := {
	"badge":preload("res://scenes/badge.tscn"),
	"locker":preload("res://scenes/locker.tscn"),
	"brief":preload("res://scenes/brief.tscn"),
	"pantry":preload("res://scenes/pantry.tscn"),
	"ranking":preload("res://scenes/ranking.tscn"),
	"growth":preload("res://scenes/growth.tscn"),
	"sorting":preload("res://scenes/sorting.tscn"),
	"outbound":preload("res://scenes/outbound.tscn"),
	"result":preload("res://scenes/result.tscn"),
}
const ERRORS := {
	"invalid": "한글·영문·숫자 2~8자만 입력해 주세요.\n공백과 특수문자는 사용할 수 없어요.",
	"duplicate": "이미 현장에 같은 이름의 사원이 있습니다. 다른 이름을 입력해 주세요.",
	"blocked": "사용할 수 없는 이름입니다.",
	"save": "이름을 저장하지 못했어요. 다시 시도해 주세요."
}
@onready var title := $Stage/Title
@onready var lobby := $Stage/Lobby
@onready var modal := $Stage/Modal
@onready var art := $Stage/Art
var gate: Gate
var api: Object = MockApi.new()
var catalog := Catalog.new()
var cut := randi_range(1, 6)
var paused_at := -1
var page: Control
var suspended: Control
var _seen_handoff_line := false
var _handoff_active := false
var _handoff_tween: Tween
var _settling := false
var _boot_error_msg := ""
var _startup_recovery: Dictionary = {}


func _ready() -> void:
	get_tree().auto_accept_quit = false
	resized.connect(_fit)
	_fit()
	title.tapped.connect(_tick.bind(true))
	title.sound_requested.connect(_sound)
	lobby.sound_requested.connect(_sound)
	lobby.requested.connect(_route)
	lobby.pose_changed.connect(art.set_room_pose)
	modal.confirmed.connect(_confirm)
	modal.cancelled.connect(_back)
	modal.account_action.connect(_on_account_action)
	var api_mode := OS.get_environment("LOGIS_API_MODE").to_lower()
	var api_url := OS.get_environment("LOGIS_API_URL")
	var invite_key := OS.get_environment("LOGIS_TRIAL_INVITE")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--api="):
			api_mode = arg.trim_prefix("--api=").to_lower()
		elif arg.begins_with("--api-url="):
			api_url = arg.trim_prefix("--api-url=")
		elif arg.begins_with("--invite="):
			invite_key = arg.trim_prefix("--invite=")
	if api_mode in ["local", "remote"] or (not OS.is_debug_build() and api_mode != "mock"):
		var http := HttpApi.new()
		http.name = "HttpApi"
		add_child(http)
		var env_name := "remote" if (api_mode == "remote" or (not OS.is_debug_build() and api_mode.is_empty())) else "local"
		var plat := "android" if OS.get_name() == "Android" else ("ios" if OS.get_name() == "iOS" else "android")
		var ver_str := str(ProjectSettings.get_setting("application/config/version", "1"))
		var build_num := maxi(1, int(ProjectSettings.get_setting("application/config/build", ver_str.to_int())))
		http.configure(env_name, api_url, invite_key, plat, build_num)
		api = http
	else:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--mock="):
				api.scenario = arg.trim_prefix("--mock=")
			if arg.begins_with("--health="):
				api.health = clampi(arg.trim_prefix("--health=").to_int(),0,100)
			if arg.begins_with("--level="):
				api.level = clampi(arg.trim_prefix("--level=").to_int(),1,6)
			if arg.begins_with("--balance="):
				api.balance = maxi(0, arg.trim_prefix("--balance=").to_int())
			if arg == "--first-shift":
				api.first_shift = true
			if arg == "--second-shift":
				api.completed_shifts = 1
			if arg.begins_with("--completed-shifts="):
				api.completed_shifts = maxi(0, arg.trim_prefix("--completed-shifts=").to_int())
	_boot()


func _fit() -> void:
	var area := Rect2(Vector2.ZERO, size)
	if OS.has_feature("mobile"):
		var pixels := Vector2(DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if safe.has_area() and pixels.x > 0 and pixels.y > 0:
			area = area.intersection(Rect2(safe.position * size / pixels, safe.size * size / pixels))
	var factor := minf(area.size.x / 720, area.size.y / 1280)
	$Stage.scale = Vector2.ONE * factor
	$Stage.position = area.get_center() - $Stage.size * factor * 0.5
	$Stage.set_meta("safe_rect", Rect2((area.position - $Stage.position) / factor, area.size / factor))
	art.canvas = Rect2(-$Stage.position / factor, size / factor)
	art.queue_redraw()
	var inset: Vector2 = (area.size / factor - $Stage.size) / 2
	title.fit(inset)
	lobby.fit(inset)
	if modal.visible:
		modal.relayout()
	if page and is_instance_valid(page) and page.has_method("_on_viewport_resized"):
		page.call_deferred("_on_viewport_resized")


func _boot() -> void:
	_boot_error_msg = ""
	_startup_recovery = {}
	gate = Gate.new(Time.get_ticks_msec())
	var attempt := gate
	catalog.prepare()
	art.prepare(catalog, cut)
	title.start(cut, catalog)
	modal.catalog = catalog
	AppState.load_settings()
	AppState.play_bgm("B01")
	gate.report(Time.get_ticks_msec(), 1, 0, 0)
	await get_tree().process_frame
	if gate != attempt:
		return
	if not OS.is_debug_build() and not api.is_remote():
		_lock("release", "연결 준비 중", "테스트 계정은 개발 환경에서만 사용할 수 있어요.", "다시 확인")
		return
	if not catalog.missing.is_empty():
		print("Fallback slots: ", ", ".join(catalog.missing))
	lobby.catalog = catalog
	gate.report(Time.get_ticks_msec(), 1, 1, 0)
	if not api.is_remote() and api.scenario in ["slow", "timeout"]:
		await get_tree().create_timer(6.2 if api.scenario == "slow" else 16.0).timeout
	else:
		await get_tree().process_frame
	if gate != attempt or gate.state != Gate.State.LOADING:
		return
	var result: Dictionary = await api.bootstrap_async()
	if not is_inside_tree() or gate != attempt or gate.state != Gate.State.LOADING:
		return
	if result.has("error"):
		var err_code := str(result.error)
		_boot_error_msg = str(result.get("message", ""))
		gate.state = Gate.State.UPDATE if err_code in ["update", "UPDATE_REQUIRED"] else Gate.State.FAILED
	else:
		gate.report(Time.get_ticks_msec(), 1, 1, 1)
		if gate.state == Gate.State.READY:
			AppState.apply_player(result.player, true)
			if api.is_remote() and bool(AppState.player.get("registered", false)):
				var lob: Dictionary = await api.fetch_lobby_async()
				if not is_inside_tree() or gate != attempt:
					return
				if not lob.has("error") and lob.has("player"):
					AppState.apply_player(lob.player)
				var act_shift: Variant = lob.get("active_shift", result.get("active_shift", null))
				var unclaimed: Array = lob.get("unclaimed_ad_rewards", []) if lob.get("unclaimed_ad_rewards") is Array else []
				_startup_recovery = await api.recover_startup_async(act_shift, unclaimed)
				if not is_inside_tree() or gate != attempt:
					return
				if _startup_recovery.has("player") and _startup_recovery.player is Dictionary and not _startup_recovery.player.is_empty():
					AppState.apply_player(_startup_recovery.player)
	_tick()


func _process(_delta: float) -> void:
	if title.visible and paused_at < 0:
		_tick()


func _tick(tapped := false) -> void:
	if gate == null or modal.visible or not title.visible or paused_at >= 0:
		return
	var now := Time.get_ticks_msec()
	var enter := gate.advance(now,tapped)
	title.display(gate.shown_percent(now), gate.stalled(now))
	if enter:
		# 무음 규칙: 타이틀 4초 이후 화면 진입 탭은 무음.
		title.hide()
		catalog.release("title.cut")
		art.show_room(lobby.evaluate_pose(now) if AppState.player.registered else "lobby.room")
		lobby.modulate.a = 1.0 if AppState.player.registered else 0.0
		lobby.show()
		if AppState.player.registered:
			lobby.enter()
			_consume_startup_recovery()
		else:
			var reg_tag := "C구역   /   신입 등록" if api.is_remote() else "C구역   /   신입 등록 · MOCK"
			_lock("name", "내 이름은 뭐였지..?", "한글·영문·숫자 2~8자\n공백과 특수문자는 제외해 주세요.", "확인", reg_tag)
		return
	if gate.state == Gate.State.FAILED:
		var fail_body := _boot_error_msg if not _boot_error_msg.is_empty() else "네트워크 연결을 확인해 주세요."
		_lock("retry", "작업장 연결 실패", fail_body, "다시 시도")
	elif gate.state == Gate.State.UPDATE:
		var upd_body := _boot_error_msg if not _boot_error_msg.is_empty() else "최신 버전으로 업데이트해 주세요."
		_lock("update", "업데이트가 필요해요", upd_body, "다시 확인")


func _consume_startup_recovery() -> void:
	if _startup_recovery.is_empty():
		return
	var rec_data := _startup_recovery
	_startup_recovery = {}
	if rec_data.has("recovered_receipt") and rec_data.recovered_receipt is Dictionary:
		_open_result_page(rec_data.recovered_receipt)
	elif rec_data.has("pending_receipt") and rec_data.pending_receipt is Dictionary:
		_open_result_page(rec_data.pending_receipt)


func _open_result_page(res: Dictionary) -> void:
	AppState.stop_loop_sfx()
	AppState.play_bgm("B01")
	if page:
		_dispose_page(page)
		page = null
	lobby.suspend_poses()
	lobby.process_mode = Node.PROCESS_MODE_DISABLED
	lobby.set_focus_behavior_recursive(Control.FOCUS_BEHAVIOR_DISABLED)
	lobby.set_mouse_behavior_recursive(Control.MOUSE_BEHAVIOR_DISABLED)
	var rc := PAGES["result"].instantiate()
	rc.api = api
	rc.catalog = catalog
	rc.configure(res)
	rc.closed.connect(_return_to_parent)
	rc.requested.connect(_route)
	page = rc
	$Stage.add_child(page)
	$Stage.move_child(modal, -1)


func _default_modal_tag() -> String:
	return "물류왕" if api.is_remote() else "물류왕   /   MOCK"


func _lock(mode: String, heading: String, body: String, action: String, tag := "") -> void:
	var final_tag := tag if not tag.is_empty() else _default_modal_tag()
	if page:
		page.freeze_input(true)
	if lobby.visible:
		lobby.suspend_poses()
	for screen in [lobby, title]:
		screen.process_mode = Node.PROCESS_MODE_DISABLED
		screen.set_focus_behavior_recursive(Control.FOCUS_BEHAVIOR_DISABLED)
		screen.set_mouse_behavior_recursive(Control.MOUSE_BEHAVIOR_DISABLED)
	modal.open(mode, heading, body, action, final_tag)


func _unlock() -> void:
	modal.close()
	if page:
		page.freeze_input(false)
		return
	for screen in [lobby, title]:
		screen.process_mode = Node.PROCESS_MODE_INHERIT
		screen.set_focus_behavior_recursive(Control.FOCUS_BEHAVIOR_INHERITED)
		screen.set_mouse_behavior_recursive(Control.MOUSE_BEHAVIOR_INHERITED)
	if lobby.visible and AppState.player.get("registered", false):
		lobby.resume_poses()


func _dispose_page(node: Control) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.hide()
	if node.get_parent():
		node.get_parent().remove_child(node)
	node.queue_free()


func _confirm(value: String) -> void:
	var mode: String = modal.kind
	if mode in ["name", "rename"]:
		var result: Dictionary = await api.register_async(value, mode == "rename")
		if not is_inside_tree():
			return
		if result.has("error"):
			var err_key := str(result.error)
			var err_msg: String = str(ERRORS.get(err_key, result.get("message", Dto.error_message(err_key))))
			modal.reject(err_msg)
			return
		AppState.apply_player(result.player)
		_unlock()
		if mode == "name":
			lobby.modulate.a = 1.0
			lobby.enter()
			if api.is_remote():
				_refresh_lobby_remote()
		return
	_unlock()
	if mode in ["retry", "update", "release"]:
		if not api.is_remote() and api.scenario in ["offline", "expired", "timeout"]:
			api.scenario = ""
		_boot()
	elif mode == "recover":
		_route("pantry")
	elif mode == "pending_settle":
		var res: Dictionary = await api.resolve_pending_settlement_async()
		if not is_inside_tree():
			return
		if res.has("player") and res.player is Dictionary and not res.player.is_empty():
			AppState.apply_player(res.player)
		if res.has("settled") and not bool(res.get("gave_up", false)):
			_open_result_page(res)
	elif mode == "settings":
		if not api.is_remote() and api.has_method("preview_threshold"):
			var preview: Dictionary = api.preview_threshold()
			if preview.has("player"):
				AppState.apply_player(preview.player)
			else:
				_lock("save_error", "저장 실패", "시연 체력을 저장하지 못했어요.", "확인")
	elif mode == "delete_confirm":
		var del_res: Dictionary = await api.delete_account_async("DELETE")
		if not is_inside_tree():
			return
		if del_res.has("error"):
			var err_msg: String = str(del_res.get("message", "계정을 삭제하지 못했어요. 잠시 후 다시 시도해 주세요."))
			_lock("save_error", "계정 삭제 실패", err_msg, "확인")
			return
		AppState.reset_player()
		if del_res.has("player") and del_res.player is Dictionary and not del_res.player.is_empty():
			AppState.apply_player(del_res.player, true)
		lobby.hide()
		title.show()
		_boot()


func _refresh_lobby_remote() -> void:
	if not api.is_remote():
		return
	var lob: Dictionary = await api.fetch_lobby_async()
	if not is_inside_tree():
		return
	if not lob.has("error") and lob.has("player") and lob.player is Dictionary:
		AppState.apply_player(lob.player)


func _on_account_action(action: String) -> void:
	if action == "google_link":
		var res: Dictionary = await api.link_google_async("" if api.is_remote() else "worker@gmail.com")
		if not is_inside_tree():
			return
		if res.has("error"):
			AppState.play_sfx("S18")
			modal.set_settings_notice(str(res.get("message", "Google 계정 연결에 실패했어요.")), true)
			return
		AppState.play_sfx("S04")
		AppState.apply_player(res.player)
		modal.set_settings_notice("Google 계정이 연결되었어요.")
	elif action == "google_restore":
		var res: Dictionary = await api.restore_google_async("" if api.is_remote() else "worker@gmail.com")
		if not is_inside_tree():
			return
		if res.has("error"):
			AppState.play_sfx("S18")
			var err_msg := "연결된 기존 계정이 없어요. 게스트로 계속할 수 있어요." if str(res.error) == "ACCOUNT_NOT_LINKED" else str(res.get("message", "계정을 불러오지 못했어요."))
			modal.set_settings_notice(err_msg, true)
			return
		AppState.play_sfx("S04")
		AppState.apply_player(res.player)
		modal.set_settings_notice("기존 Google 계정을 불러왔어요.")
	elif action == "delete_account":
		_unlock()
		_lock("delete_confirm", "계정을 삭제할까요?",
				"사원증·잔고·장비·근무 기록이 모두 영구 삭제되며\n삭제한 계정은 복구할 수 없어요.", "계정 삭제", "물류왕   /   계정 관리")


func _route(id: String) -> void:
	if modal.visible or not lobby.visible or not AppState.player.registered:
		return
	if page:
		if id == "rename" and page.name == "Badge":
			_lock("rename","이름 변경","한글·영문·숫자 2~8자","확인")
			modal.set_nickname(AppState.player.name)
			return
		if id == "play" and page.name == "Brief":
			var started_payload: Dictionary = page.get("started_shift") if page.get("started_shift") is Dictionary else {}
			_launch_gameplay(started_payload)
			return
		if page.name == "Result" and id in ["brief", "pantry", "ranking"]:
			if id == "brief" and not Rules.can_work_player(AppState.player):
				_lock("recover", "체력 충전 필요!", "체력이 30% 이상이어야 출격할 수 있어요.\n탕비실에서 체력을 회복해 주세요.", "탕비실로 가기")
				return
			if id == "pantry":
				# v2.11 #6: Returning from pantry resumes the same receipt without re-settling
				suspended = page
				suspended.hide()
				page = PAGES[id].instantiate()
				page.api = api
				page.catalog = catalog
				page.closed.connect(_return_to_parent)
				page.requested.connect(_route)
				$Stage.add_child(page)
				$Stage.move_child(modal, -1)
				return
			_swap_page(id)
			return
		if page.name != "Ranking" or id not in ["brief","pantry","growth"]:
			return
	if id == "settings":
		var hp := 29 if AppState.player.health_pct >= 30 else 30
		var dev_action := "" if api.is_remote() else ("[개발용] 체력 %d%%로 변경" % hp)
		_lock("settings", "설정", "", dev_action)
		return
	if api.has_pending_settlement() and id in ["brief", "locker", "pantry"]:
		_lock("pending_settle", "급여 입금 확인 중", "이전 근무의 정산이 완료되기 전까지\n새 근무와 구매·체력 회복이 잠시 제한됩니다.", "정산 다시 확인")
		return
	if id == "brief" and not Rules.can_work_player(AppState.player):
		_lock("recover", "체력 충전 필요!", "체력이 30% 이상이어야 출격할 수 있어요.\n탕비실에서 체력을 회복해 주세요.", "탕비실로 가기")
		return
	if page:
		if id in ["pantry", "growth"]:
			suspended = page
			suspended.hide()
		else:
			_dispose_page(page)
	lobby.suspend_poses()
	lobby.process_mode = Node.PROCESS_MODE_DISABLED
	lobby.set_focus_behavior_recursive(Control.FOCUS_BEHAVIOR_DISABLED)
	lobby.set_mouse_behavior_recursive(Control.MOUSE_BEHAVIOR_DISABLED)
	page = PAGES[id].instantiate()
	page.api = api
	page.catalog = catalog
	page.closed.connect(_return_to_parent)
	page.requested.connect(_route)
	$Stage.add_child(page)
	$Stage.move_child(modal,-1)


func _return_to_parent() -> void:
	if page.name == "Badge":
		catalog.release("badge.")
	elif page.name == "Locker":
		catalog.release("locker.")
		catalog.release("gear.")
	elif page.name == "Brief":
		catalog.release("brief.")
	elif page.name == "Pantry":
		catalog.release("pantry.")
		catalog.release("snack.")
	elif page.name == "Ranking":
		catalog.release("ranking.")
	elif page.name == "Growth":
		catalog.release("growth.")
	elif page.name == "Sorting":
		catalog.release("sorting.")
		catalog.release("pause.")
		AppState.play_bgm("B01")
	elif page.name == "Outbound":
		catalog.release("outbound.")
		catalog.release("pause.")
		AppState.stop_loop_sfx()
		AppState.play_bgm("B01")
	elif page.name == "Result":
		var celebrate_id := ""
		var promo: Dictionary = page.receipt.get("promotion", {}) if page.receipt.get("promotion") is Dictionary else {}
		if bool(page.receipt.get("settled", false)) and (
				bool(page.receipt.get("wage", {}).get("goal_reached", false))
				or bool(page.receipt.get("new_record", false))
				or bool(promo.get("promoted", false))):
			celebrate_id = str(page.receipt.get("shift_id", ""))
		catalog.release("result.")
		if not celebrate_id.is_empty():
			lobby.trigger_celebration(celebrate_id)
	_dispose_page(page)
	page = suspended
	suspended = null
	if page:
		page.show()
		if page.has_method("on_resume_from_child"):
			page.on_resume_from_child()
	else:
		_unlock()
		if api.is_remote():
			_refresh_lobby_remote()


func _swap_page(id: String) -> void:
	if page:
		_dispose_page(page)
		page = null
	page = PAGES[id].instantiate()
	page.api = api
	page.catalog = catalog
	page.closed.connect(_return_to_parent)
	page.requested.connect(_route)
	$Stage.add_child(page)
	$Stage.move_child(modal, -1)


func _launch_gameplay(started_shift: Dictionary = {}) -> void:
	var player := AppState.player
	if not started_shift.is_empty():
		var s_dto: Dictionary = started_shift.get("shift", {})
		var cfg: Dictionary = started_shift.get("config", {})
		var lim: Dictionary = s_dto.get("limits", {})
		var cp: Dictionary = started_shift.get("checkpoint", s_dto.get("checkpoint", {}))
		var srv_mode := str(s_dto.get("mode", cfg.get("mode", "integrated")))
		var mode_key := "sort_only" if srv_mode == "sorting_only" else ("outbound_only" if srv_mode == "outbound_only" else "integrated")
		var target := int(lim.get("goal", cfg.get("goal", 80)))
		var pt: Dictionary = s_dto.get("phase_targets", cfg.get("phase_targets", {}))
		var sort_goal := int(pt.get("sorting", target if mode_key == "sort_only" else maxi(20, target / 2)))
		var total_time_ms := int(lim.get("total_time_ms", cfg.get("total_time_ms", 120000)))
		var hp_u := int(s_dto.get("initial_hp_u", cp.get("health_u", player.get("health_u", 750000))))
		var hp_disc := int(lim.get("hp_discount_pct", cfg.get("hp_discount_pct", 0)))
		var b_lim := int(lim.get("bundle_limit", cfg.get("bundle_limit", 6)))
		var boards: Array = []
		if s_dto.get("sorting_boards") is Array and not s_dto.sorting_boards.is_empty():
			boards = s_dto.sorting_boards
		elif cp.get("board") is Array and not cp.board.is_empty():
			boards = [cp.board]
		var shift_cfg := {
			"shift_id": str(started_shift.get("shift_id", s_dto.get("shift_id", ""))),
			"mode": mode_key,
			"level": int(player.get("level", 1)),
			"target": target,
			"sort_goal": sort_goal,
			"duration": int(round(float(total_time_ms) / 1000.0)),
			"total_time_ms": total_time_ms,
			"health_u": hp_u,
			"health_pct": Rules.hp_display_pct(hp_u),
			"stamina_reduction": hp_disc,
			"capacity_bonus": maxi(0, b_lim - 6),
			"alcohol_risk": bool(s_dto.get("alcohol_active", cp.get("alcohol_active", false))),
			"first_shift": mode_key == "sort_only",
			"seed": int(s_dto.get("seed", cfg.get("seed", 0))),
			"sorting_boards": boards,
			"outbound_plan": s_dto.get("outbound_plan", []) if s_dto.get("outbound_plan") is Array else [],
			"belt_config": s_dto.get("belt", {}) if s_dto.get("belt") is Dictionary else {},
			"drop_timing": s_dto.get("drop_timing", {}) if s_dto.get("drop_timing") is Dictionary else {},
			"stamina_cost": s_dto.get("stamina_cost", {}) if s_dto.get("stamina_cost") is Dictionary else {},
			"accepted_seq": int(s_dto.get("accepted_seq", 0)),
		}
		if mode_key == "outbound_only":
			shift_cfg["from_brief"] = true
			_open_outbound(shift_cfg)
		else:
			_open_sorting(shift_cfg)
		return
	var sp := Data.shift_plan(player)
	var eq_ids: Array = player.get("equipped_ids", ["G00"])
	var stage := int(sp.get("stage", 3))
	var base_dur := int(sp.get("duration", 120))
	var total_dur := base_dur + Gear.time_bonus(eq_ids)
	var target := int(sp.get("target", 80))
	var mode_key := "sort_only" if stage == 1 else ("outbound_only" if stage == 2 else "integrated")
	var server_mode := "sorting_only" if stage == 1 else mode_key
	var shift_plan_data: Dictionary = api.prepare_shift_plan(server_mode, total_dur * 1000) if api.has_method("prepare_shift_plan") else {}
	var init_hp_u := int(player.get("health_u", int(player.get("health_pct", 75)) * 10000))
	var shift_cfg := {
		"shift_id": "shift_%d" % Time.get_ticks_msec(),
		"mode": mode_key,
		"level": int(player.get("level", 1)),
		"target": target,
		"sort_goal": target if stage == 1 else maxi(20, target / 2),
		"duration": total_dur,
		"total_time_ms": total_dur * 1000,
		"health_u": init_hp_u,
		"health_pct": Rules.hp_display_pct(init_hp_u),
		"stamina_reduction": Gear.stamina_bonus(eq_ids),
		"capacity_bonus": Gear.capacity_bonus(eq_ids),
		"alcohol_risk": bool(player.get("alcohol_risk", false)),
		"first_shift": stage == 1,
		"seed": int(shift_plan_data.get("seed", 0)),
		"sorting_boards": shift_plan_data.get("sorting_boards", []),
		"outbound_plan": shift_plan_data.get("outbound_plan", []),
		"belt_config": shift_plan_data.get("belt_config", {}),
		"drop_timing": shift_plan_data.get("drop_timing", {}),
	}
	if stage == 2:
		shift_cfg["from_brief"] = true
		_open_outbound(shift_cfg)
	else:
		_open_sorting(shift_cfg)


func _open_sorting(cfg: Dictionary) -> void:
	if page:
		_dispose_page(page)
	var sc := PAGES["sorting"].instantiate()
	sc.api = api
	sc.catalog = catalog
	sc.configure(cfg)
	sc.handoff_outbound.connect(_handoff_to_outbound)
	sc.shift_finished.connect(_on_shift_finished)
	sc.closed.connect(_return_to_parent)
	page = sc
	$Stage.add_child(page)
	$Stage.move_child(modal, -1)


func _open_outbound(cfg: Dictionary) -> void:
	if page:
		_dispose_page(page)
	var oc := PAGES["outbound"].instantiate()
	oc.api = api
	oc.catalog = catalog
	oc.configure(cfg)
	oc.shift_finished.connect(_on_shift_finished)
	oc.closed.connect(_return_to_parent)
	page = oc
	$Stage.add_child(page)
	$Stage.move_child(modal, -1)


func _handoff_to_outbound(cfg: Dictionary) -> void:
	# Fixed-page wipe: Sorting & Outbound stay rock-steady at (0,0); Kim's truck + safety hazard bar sweep left -> right
	if _handoff_active:
		return
	if page == null:
		_open_outbound(cfg)
		return
	_handoff_active = true
	var old_page := page
	var oc := PAGES["outbound"].instantiate()
	oc.api = api
	oc.catalog = catalog
	oc.configure(cfg)
	oc.shift_finished.connect(_on_shift_finished)
	oc.closed.connect(_return_to_parent)

	var factor: float = maxf(0.001, $Stage.scale.x)
	var canvas := Rect2(-$Stage.position / factor, size / factor)
	var pillar_w := 36.0

	# Clip mask reveals stationary Outbound from left -> right; lock TOP_LEFT anchors so clip resize never re-layouts oc
	var reveal_clip := Control.new()
	reveal_clip.name = "HandoffRevealClip"
	reveal_clip.clip_contents = true
	reveal_clip.mouse_filter = Control.MOUSE_FILTER_STOP
	reveal_clip.position = canvas.position
	reveal_clip.size = Vector2(0.0, canvas.size.y)
	oc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	oc.size = Vector2(720.0, 1280.0)
	oc.position = -canvas.position
	reveal_clip.add_child(oc)
	$Stage.add_child(reveal_clip)

	# Keep both top HUDs visible throughout (no fade-out/in blink); hazard bar (z=30) sweeps cleanly over the seam
	var pillar := Control.new()
	pillar.name = "HandoffPillar"
	pillar.z_index = 30
	pillar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pillar.position = Vector2(canvas.position.x - pillar_w - 40.0, canvas.position.y)
	pillar.size = Vector2(pillar_w, canvas.size.y)
	pillar.draw.connect(func():
		var w := pillar.size.x
		var h := pillar.size.y
		pillar.draw_rect(Rect2(-20.0, 0.0, 20.0, h), Color(0.05, 0.04, 0.03, 0.28))
		pillar.draw_rect(Rect2(-8.0, 0.0, 8.0, h), Color(0.05, 0.04, 0.03, 0.24))
		pillar.draw_rect(Rect2(w, 0.0, 20.0, h), Color(0.05, 0.04, 0.03, 0.28))
		pillar.draw_rect(Rect2(w, 0.0, 8.0, h), Color(0.05, 0.04, 0.03, 0.24))
		pillar.draw_rect(Rect2(0.0, 0.0, w, h), Color("1b1410"))
		var inner_x := 5.0
		var inner_w := w - 10.0
		pillar.draw_rect(Rect2(inner_x, 0.0, inner_w, h), Color("f5c332"))
		var step := 36.0
		var y := -step
		while y < h + step:
			var poly := PackedVector2Array([
				Vector2(inner_x, y),
				Vector2(inner_x + inner_w, y - 16.0),
				Vector2(inner_x + inner_w, y + 2.0),
				Vector2(inner_x, y + 18.0),
			])
			pillar.draw_colored_polygon(poly, Color("241e19"))
			y += step
		pillar.draw_rect(Rect2(inner_x, 0.0, 3.0, h), Color(1.0, 0.96, 0.82, 0.28))
		pillar.draw_rect(Rect2(inner_x + inner_w - 3.0, 0.0, 3.0, h), Color(0.0, 0.0, 0.0, 0.28)))
	$Stage.add_child(pillar)

	var wipe_layer := Control.new()
	wipe_layer.name = "HandoffWipeLayer"
	wipe_layer.z_index = 35
	wipe_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	wipe_layer.position = Vector2(-240, -240)
	wipe_layer.size = Vector2(1200, 1800)
	$Stage.add_child(wipe_layer)
	$Stage.move_child(modal, -1)

	var tw_w := 480.0
	var tw_h := 320.0
	var start_x := canvas.position.x - 16.0 - tw_w + 240.0
	var end_x := canvas.end.x + 24.0 + 240.0
	var truck := Control.new()
	truck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	truck.position = Vector2(start_x, 690.0)
	truck.size = Vector2(tw_w, tw_h)
	truck.pivot_offset_ratio = Vector2(0.5, 0.80)
	wipe_layer.add_child(truck)

	var sl_tex: Texture2D = catalog.texture("sorting.fx_handoff_speedlines")
	var sl: TextureRect = null
	if sl_tex:
		sl = TextureRect.new()
		sl.texture = sl_tex
		sl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sl.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sl.position = Vector2(-220, 24)
		sl.size = Vector2(260, 260)
		truck.add_child(sl)

	var puff_tex: Texture2D = catalog.texture("sorting.fx_truck_exhaust_puff")
	var puff: TextureRect = null
	if puff_tex:
		puff = TextureRect.new()
		puff.texture = puff_tex
		puff.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		puff.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
		puff.position = Vector2(-78, 198)
		puff.size = Vector2(96, 96)
		puff.pivot_offset_ratio = Vector2(0.5, 0.5)
		puff.modulate.a = 1.0
		truck.add_child(puff)

	var body := TextureRect.new()
	body.texture = catalog.texture("sorting.truck_handoff_kim")
	body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	body.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.size = Vector2(tw_w, tw_h)
	truck.add_child(body)

	var wtex: Texture2D = catalog.texture("sorting.truck_wheel_common")
	var wheels: Array[TextureRect] = []
	for anch: Vector2 in [Vector2(0.276, 0.795), Vector2(0.753, 0.795)]:
		var w := TextureRect.new()
		w.texture = wtex
		w.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		w.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wsz := 80.0
		w.position = Vector2(anch.x * tw_w - wsz * 0.5, anch.y * tw_h - wsz * 0.5)
		w.size = Vector2(wsz, wsz)
		w.pivot_offset_ratio = Vector2(0.5, 0.5)
		truck.add_child(w)
		wheels.append(w)

	# First connection shows Kim's speech bubble visible from frame 0 (no fade-in/out)
	if not _seen_handoff_line:
		_seen_handoff_line = true
		var sb := TextureRect.new()
		sb.texture = catalog.texture("sorting.ui_handoff_speech_bubble")
		sb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sb.position = Vector2(56, -182)
		sb.size = Vector2(444, 210)
		truck.add_child(sb)
		var lbl := Label.new()
		lbl.position = Vector2(36, 20)
		lbl.size = Vector2(372, 126)
		lbl.text = "형님! 이제\n출고하러 갑시다!"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 30)
		lbl.add_theme_constant_override("line_spacing", 4)
		lbl.add_theme_color_override("font_color", Color("2b1e17"))
		sb.add_child(lbl)

	# Let Outbound textures finish GPU upload & frame delta stabilize before starting motion (eliminates frame-0 hitch)
	await get_tree().process_frame
	if not is_inside_tree():
		_handoff_active = false
		return
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(truck):
		_handoff_active = false
		return

	# Single continuous C-infinity fast -> slow -> fast curve (zero dead stops, zero freezes, smooth time-based bob)
	if _handoff_tween and _handoff_tween.is_valid():
		_handoff_tween.kill()
	var dur := 1.32
	var curve_k := 0.80
	var apply_step := func(u: float):
		var d := u - 0.5
		var s := (1.0 - curve_k) * u + curve_k * (0.5 + 4.0 * d * d * d)
		var speed := (1.0 - curve_k) + 12.0 * curve_k * d * d
		var speed_norm := clampf((speed - (1.0 - curve_k)) / (3.0 * curve_k), 0.0, 1.0)
		var tx := lerpf(start_x, end_x, s)
		truck.position.x = tx
		var edge_x := (tx - 240.0) + tw_w * 0.44
		reveal_clip.size.x = clampf(edge_x - canvas.position.x, 0.0, canvas.size.x)
		pillar.position.x = edge_x - pillar_w * 0.5
		var wheel_rot := (tx - start_x) / 40.0
		for w: TextureRect in wheels:
			w.rotation = wheel_rot
		body.position.y = sin(u * dur * 22.0) * (1.1 + 0.7 * speed_norm)
		var pitch_env := sin(u * PI)
		truck.rotation_degrees = -d * 4.4 * pitch_env
		var stretch := speed_norm * 0.035
		truck.scale = Vector2(1.0 + stretch, 1.0 - stretch * 0.75)
		if puff:
			var ps := 0.90 + 0.14 * sin(u * dur * 18.0) + 0.12 * speed_norm
			puff.scale = Vector2(ps, ps)

	apply_step.call(0.0)
	_handoff_tween = truck.create_tween()
	_handoff_tween.tween_method(apply_step, 0.0, 1.0, dur).set_trans(Tween.TRANS_LINEAR)

	await _handoff_tween.finished
	_handoff_active = false
	if not is_inside_tree():
		return
	if _handoff_tween and _handoff_tween.is_valid():
		_handoff_tween.kill()
	_handoff_tween = null
	reveal_clip.remove_child(oc)
	$Stage.add_child(oc)
	oc.set_anchors_preset(Control.PRESET_FULL_RECT)
	oc.offset_left = 0.0
	oc.offset_top = 0.0
	oc.offset_right = 0.0
	oc.offset_bottom = 0.0
	oc.position = Vector2.ZERO
	page = oc
	pillar.queue_free()
	wipe_layer.queue_free()
	reveal_clip.queue_free()
	if is_instance_valid(old_page):
		_dispose_page(old_page)
	catalog.release("sorting.")
	$Stage.move_child(modal, -1)
	if oc.has_method("_on_viewport_resized"):
		oc._on_viewport_resized()
	oc.begin_after_handoff()


func _on_shift_finished(summary: Dictionary) -> void:
	if _settling:
		return
	_settling = true
	var res: Dictionary = await api.settle_shift_async(summary)
	_settling = false
	if not is_inside_tree():
		return
	if res.has("player") and res.player is Dictionary and not res.player.is_empty():
		AppState.apply_player(res.player)
	if bool(summary.get("gave_up", false)):
		if bool(res.get("settled", true)):
			_return_to_parent()
			return
	_open_result_page(res)


func _sound() -> void:
	if modal.visible:
		return
	if not AppState.toggle_sound():
		AppState.play_sfx("S18")
		_lock("sound_error", "설정 저장 실패", "소리 설정을 저장하지 못했어요.", "확인")
	elif not AppState.muted:
		AppState.play_sfx("S17")


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or (OS.has_feature("mobile") and what == NOTIFICATION_APPLICATION_FOCUS_OUT):
		if what == NOTIFICATION_APPLICATION_PAUSED:
			paused_at = Time.get_ticks_msec()
			AppState.set_audio_paused(true)
		if page and page.name in ["Sorting", "Outbound"]:
			if page.has_method("_open_pause"):
				page._open_pause()
			if page.get("_pause_overlay"):
				page._pause_overlay.interrupt_by_os()
	elif what == NOTIFICATION_APPLICATION_RESUMED and paused_at >= 0:
		paused_at = -1
		AppState.set_audio_paused(false)
		if title.visible and not modal.visible:
			if gate and gate.state in [Gate.State.LOADING, Gate.State.READY]:
				_tick()
			else:
				_boot()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


func _back() -> void:
	if modal.visible:
		if not modal.busy and modal.kind not in ["name", "retry", "update", "release"]:
			_unlock()
	elif page:
		page.back()
