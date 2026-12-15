extends Node

signal player_changed
signal sound_changed

const Store := preload("res://scripts/local_store.gd")
var settings := Store.new("user://settings.json")
var player: Dictionary = {}
var muted := false


func load_settings() -> void:
	var value: Variant = settings.read_data().get("muted", false)
	_set_sound(value if value is bool else false)


func toggle_sound() -> bool:
	if not settings.write_data({"muted": not muted}):
		return false
	_set_sound(not muted)
	return true


func _set_sound(off: bool) -> void:
	muted = off
	for bus in ["BGM", "SFX"]:
		var index := AudioServer.get_bus_index(bus)
		if index == -1:
			AudioServer.add_bus()
			index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_mute(index, off)
	AudioServer.set_bus_mute(0, off)
	sound_changed.emit()


func apply_player(snapshot: Dictionary) -> void:
	player = snapshot.duplicate(true)
	player_changed.emit()
