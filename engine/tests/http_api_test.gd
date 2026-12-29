extends Node
## End-to-end HTTP integration test for HttpApi + ShiftJournal + ApiDto against a local mock Worker (and optional live remote probe).

const HttpApi := preload("res://scripts/http_api.gd")
const Dto := preload("res://scripts/api_dto.gd")
const Rules := preload("res://scripts/rules.gd")

var total := 0
var errors := 0


func check(cond: bool, label: String) -> void:
	total += 1
	if not cond:
		errors += 1
		push_error("HTTP_TEST FAIL: " + label)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var api_url := "http://127.0.0.1:18787"
	var probe_remote := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--api-url="):
			api_url = arg.trim_prefix("--api-url=")
		elif arg == "--probe-remote":
			probe_remote = true

	var env_tag := "httptest_%d" % Time.get_ticks_usec()
	var api := HttpApi.new()
	add_child(api)
	api.configure("local", api_url, "secret-invite-xyz", "android", 1)
	# Isolate journal files to unique test env tag
	api.journal = preload("res://scripts/shift_journal.gd").new(env_tag)

	# 1. /health
	var h := await api.health_async()
	check(bool(h.get("ok", false)) and str(h.get("service", "")) == "logis-api", "GET /health ok")

	# 2. /v1/bootstrap -> auto guest auth with invite -> re-bootstrap
	var boot := await api.bootstrap_async()
	check(not boot.has("error") and boot.has("player"), "bootstrap + auto guest session")
	check(Dto.ad_rest_enabled(AppState.features) and Dto.ad_bonus_enabled(AppState.features), "bootstrap features.ads dict")
	var auth_disk: Dictionary = api.journal.read_auth()
	check(not auth_disk.has("invite") and str(auth_disk.get("credential", "")).length() == 43, "invite never persisted; 43-char credential persisted")
	var saved_cred := str(auth_disk.credential)

	# 3. Register + rename + photo
	var reg := await api.register_async("물류테스터", false)
	check(not reg.has("error") and bool(reg.player.registered) and str(reg.player.employee_no) == "C-000001", "POST /v1/players/register")
	AppState.apply_player(reg.player, true)
	var ren := await api.register_async("새사원", true)
	check(not ren.has("error") and str(ren.player.name) == "새사원" and int(ren.player.revision) == 2, "POST /v1/players/profile rename")
	AppState.apply_player(ren.player)
	# Revision rollback guard
	AppState.apply_player({"id": ren.player.id, "revision": 1, "name": "구이름", "health_u": 100000})
	check(str(AppState.player.name) == "새사원" and int(AppState.player.revision) == 2, "AppState rejects stale revision rollback")
	var ph := await api.select_photo_async("1B")
	check(not ph.has("error") and str(ph.player.photo_id) == "1B", "POST /v1/players/profile photo")

	# 4. 401 AUTH_REQUIRED auto re-auth on GET /v1/lobby
	var lob := await api.fetch_lobby_async()
	check(not lob.has("error") and lob.has("player"), "GET /v1/lobby recovers transparently from 401 AUTH_REQUIRED")
	check(str(api.journal.read_auth().credential) == saved_cred, "re-auth reused exact persisted credential")

	# 5. All screen GET endpoints
	var bdg := await api.fetch_badge_async()
	check(not bdg.has("error") and bdg.has("promotion"), "GET /v1/badge")
	var lck := await api.fetch_locker_async()
	check(not lck.has("error") and lck.items.has("G06"), "GET /v1/locker normalized")
	var pnt := await api.fetch_pantry_async()
	check(not pnt.has("error") and pnt.products.has("snack-2") and str(pnt.products["snack-2"].group) == "기본", "GET /v1/pantry normalized")
	var rnk := await api.fetch_rankings_async("delivery", true)
	check(not rnk.has("error") and rnk.rows.size() == 2 and bool(rnk.rows[0].is_me), "GET /v1/rankings normalized")
	var grw := await api.fetch_growth_async()
	check(not grw.has("error") and grw.branches.size() == 4 and is_equal_approx(float(grw.branches[0].best), 5.5), "GET /v1/growth normalized")

	# 6. 503 backoff retry keeping IDENTICAL Idempotency-Key (G06)
	var buy_ok := await api.buy_gear_async("G06")
	check(not buy_ok.has("error") and buy_ok.player.owned_ids.has("G06") and int(buy_ok.player.balance_krw) == 11000, "POST /v1/gear/purchases retries 503 and commits once")

	# 7. Permanent 422 clears pending outbox
	var buy_422 := await api.buy_gear_async("T18")
	check(str(buy_422.get("error", "")) == "INSUFFICIENT_FUNDS" and api.journal.read_pending_op("buy_gear_T18").is_empty(), "422 INSUFFICIENT_FUNDS clears outbox")

	# 8. Durable outbox + GET /v1/operations/{key} recovery after 3x 503 (snack-2)
	var snk := await api.purchase_snack_async("snack-2", "")
	check(not snk.has("error") and int(snk.after_hp_u) == 800000 and int(snk.player.balance_krw) == 8500, "POST /v1/pantry/purchases recovers succeeded op via /v1/operations/{key}")
	check(api.journal.read_pending_op("pantry_snack-2").is_empty(), "outbox cleared after operation recovery")

	# 9. Full Shift Lifecycle: briefing -> prepare -> start -> 52-event batched checkpoint + SEQ_CONFLICT rebase -> finish
	var brf := await api.fetch_briefing_async()
	check(not brf.has("error") and bool(brf.get("can_start", false)), "GET /v1/briefing")
	var prep := await api.shift_prepare_async(str(brf.offer.offer_id))
	check(not prep.has("error") and not str(prep.shift_id).is_empty(), "POST /v1/shifts/prepare")
	var sid := str(prep.shift_id)
	var st := await api.shift_start_async(sid, str(prep.prepare_token))
	check(not st.has("error") and str(st.status) == "active", "POST /v1/shifts/{id}/start")
	for i: int in range(1, 53):
		api.record_shift_event(sid, {"seq": i, "type": "switch_toggle", "elapsed_ms": i * 200, "route": "dock_01"})
	var ck_res := await api._flush_checkpoints_async(sid)
	check(bool(ck_res.get("ok", false)) and int(api.journal.read_shift().accepted_seq) == 52, "52 events flushed in 48+4 batches")
	# Simulate stale accepted_seq -> SEQ_CONFLICT -> automatic GET rebase
	var sj: Dictionary = api.journal.read_shift()
	sj["accepted_seq"] = 40
	api.journal._shift_store.write_data(sj)
	api.record_shift_event(sid, {"seq": 53, "type": "switch_toggle", "elapsed_ms": 11000, "route": "dock_02"})
	var ck_rebase := await api._flush_checkpoints_async(sid)
	check(bool(ck_rebase.get("ok", false)) and int(api.journal.read_shift().accepted_seq) == 53, "SEQ_CONFLICT auto-rebased from server snapshot")
	var fin := await api.settle_shift_async({"shift_id": sid, "mode": "integrated", "reason": "time_up", "total_time_ms": 120000, "gave_up": false})
	check(bool(fin.get("settled", false)) and int(fin.end_health_u) == 684500 and int(fin.end_health_pct) == 68 and int(fin.wage.total) == 25000, "POST /v1/shifts/{id}/finish returns exact health_u & settled receipt")

	# 10. FINISH_REQUIRED abandon -> finish fallback
	await api._call_api(HTTPClient.METHOD_POST, "/__test/seed_shift", {"shift_id": "11111111-1111-4111-8111-111111111111", "status": "active", "terminal_reason": "exhausted"})
	var fin_fb := await api.settle_shift_async({"shift_id": "11111111-1111-4111-8111-111111111111", "mode": "integrated", "gave_up": true, "reason": "give_up", "elapsed_ms": 10000})
	check(bool(fin_fb.get("settled", false)) and not bool(fin_fb.get("gave_up", false)), "FINISH_REQUIRED on abandon falls through to /finish")

	# 11. Cold restart recovery (prepared -> cancel, active -> abandon interrupted, persisted terminal_request -> finish replay)
	await api._call_api(HTTPClient.METHOD_POST, "/__test/seed_shift", {"shift_id": "22222222-2222-4222-8222-222222222222", "status": "prepared"})
	await api.recover_startup_async({"shift_id": "22222222-2222-4222-8222-222222222222", "status": "prepared", "mode": "integrated"})
	await api._call_api(HTTPClient.METHOD_POST, "/__test/seed_shift", {"shift_id": "33333333-3333-4333-8333-333333333333", "status": "active"})
	await api.recover_startup_async({"shift_id": "33333333-3333-4333-8333-333333333333", "status": "active", "mode": "integrated"})
	await api._call_api(HTTPClient.METHOD_POST, "/__test/seed_shift", {"shift_id": "44444444-4444-4444-8444-444444444444", "status": "active"})
	api.journal.begin_shift("44444444-4444-4444-8444-444444444444", "tok", "integrated", {}, {})
	api.journal.save_terminal_request("44444444-4444-4444-8444-444444444444", "finish", Dto.uuid_v4(), {"from_seq": 0, "events": [], "end_reason": "time_limit", "client_metrics": {"elapsed_ms": 120000}})
	var rec := await api.recover_startup_async(null)
	check(rec.has("recovered_receipt") and bool(rec.recovered_receipt.settled), "cold restart replays persisted terminal_request")

	# Verify server-side call invariants (identical Idempotency-Key across 503 retries, 1 re-auth, cancel & interrupted abandon)
	var stats_resp := await api._call_api(HTTPClient.METHOD_GET, "/__test/stats")
	var st_data: Dictionary = stats_resp.get("data", {})
	var keys: Array = st_data.get("gear_buy_keys", [])
	check(keys.size() == 3 and keys[0] == keys[1] and keys[1] == keys[2], "503 retries reused exact identical Idempotency-Key across all 3 attempts")
	check(int(st_data.get("reauth_count", 0)) == 1, "401 triggered exactly 1 re-auth")
	check(st_data.get("cancelled_shifts", []).has("22222222-2222-4222-8222-222222222222"), "prepared active_shift cancelled on cold restart")
	check(st_data.get("abandoned_reasons", []).has("interrupted"), "active shift abandoned as interrupted on cold restart")

	# 12. Account delete wipes local journal
	var del_r := await api.delete_account_async("DELETE")
	check(bool(del_r.get("deleted", false)) and api.journal.read_auth().is_empty(), "POST /v1/players/delete wipes local auth & journal")

	# 13. Optional live remote read-only TLS probe (/health & /v1/bootstrap without auth/mutation)
	if probe_remote:
		var remote := HttpApi.new()
		add_child(remote)
		remote.configure("remote", HttpApi.REMOTE_BASE_URL, "", "android", 1)
		remote.journal = preload("res://scripts/shift_journal.gd").new("remoteprobe_%d" % Time.get_ticks_usec())
		var rh := await remote.health_async()
		check(bool(rh.get("ok", false)) and str(rh.get("service", "")) == "logis-api", "REMOTE TLS GET /health ok (" + str(rh.get("rule_version", "")) + ")")
		var rb := await remote._call_api(HTTPClient.METHOD_GET, "/v1/bootstrap?platform=android&build=1", null, {"auth": false, "no_reauth": true})
		check(bool(rb.get("ok", false)) and rb.data is Dictionary and rb.data.has("features"), "REMOTE TLS GET /v1/bootstrap ok")
		remote.journal.clear_all_for_delete()

	print("HTTP_API_TEST: %d/%d passed" % [total - errors, total])
	get_tree().quit(1 if errors > 0 else 0)
