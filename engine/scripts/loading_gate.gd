extends RefCounted

enum State { LOADING, READY, FAILED, UPDATE, ENTERED }
const TAP_MS := 4000
const AUTO_MS := 5000
const STALL_MS := 5000
const TIMEOUT_MS := 15000

var state := State.LOADING
var percent := 0
var shown := 0
var started: int
var last_progress: int


func _init(now: int) -> void:
	started = now
	last_progress = now


func report(now: int, settings: float, assets: float, player: float) -> void:
	if state != State.LOADING:
		return
	if now - started >= TIMEOUT_MS:
		state = State.FAILED
		return
	var value := 20 * clampf(settings, 0, 1) + 50 * clampf(assets, 0, 1) + 30 * clampf(player, 0, 1)
	if floori(value) > percent:
		percent = floori(value)
		last_progress = now
	if percent == 100:
		state = State.READY


func shown_percent(now: int) -> int:
	if state == State.ENTERED:
		shown = 100
		return 100
	var paced := floori(clampf(float(now - started) / float(TAP_MS), 0.0, 1.0) * 100.0)
	shown = maxi(shown, mini(percent, paced))
	return shown


func stalled(now: int) -> bool:
	return state == State.LOADING and now - last_progress >= STALL_MS


func advance(now: int, tapped := false) -> bool:
	if state == State.LOADING and now - started >= TIMEOUT_MS:
		state = State.FAILED
	if state == State.READY and now - started >= (TAP_MS if tapped else AUTO_MS):
		state = State.ENTERED
		shown = 100
		return true
	return false
