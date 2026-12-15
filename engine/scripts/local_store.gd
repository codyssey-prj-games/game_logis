extends RefCounted

const VERSION := 1
var path: String


func _init(file: String) -> void:
	path = file


func read_data() -> Dictionary:
	var data := {}
	if FileAccess.file_exists(path):
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(path)) == OK and parser.data is Dictionary:
			data = parser.data
	if data.get("version") == 0:
		data = {"version": VERSION, "muted": data.get("mute", false), "name": data.get("name", "")}
	if data.get("version") != VERSION:
		return {}
	return data


func write_data(data: Dictionary) -> bool:
	var next := data.duplicate()
	next.version = VERSION
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(next))
	file.flush()
	var saved := file.get_error() == OK
	file.close()
	return saved and DirAccess.rename_absolute(temp, path) == OK
