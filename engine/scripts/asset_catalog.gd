extends RefCounted

const MANIFEST := "res://data/asset_catalog.json"
var paths := {}
var colors := {}
var textures := {}
var missing: Array[String] = []


func prepare() -> void:
	paths.clear()
	colors.clear()
	textures.clear()
	missing.clear()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(MANIFEST)) != OK or not json.data is Dictionary:
		missing.append(MANIFEST)
		return
	if not json.data.get("assets") is Array:
		missing.append(MANIFEST)
		return
	for entry in json.data.assets:
		if entry is Dictionary and entry.get("asset_id") is String:
			if entry.get("rgba") is String and Color.html_is_valid(entry.rgba):
				colors[entry.asset_id] = Color.html(entry.rgba)
			add_texture(entry.asset_id, entry.get("local_path"))


func add_texture(id: String, path: Variant) -> void:
	paths.erase(id)
	textures.erase(id)
	missing.erase(id)
	if path is String and path.begins_with("res://assets/") and path == path.simplify_path() \
			and not "\\" in path and ResourceLoader.exists(path, "Texture2D"):
		paths[id] = path
		return
	missing.append(id)


func texture(id: String) -> Texture2D:
	if not paths.has(id):
		return null
	if not textures.has(id):
		var loaded := ResourceLoader.load(paths[id], "Texture2D") as Texture2D
		if not loaded:
			paths.erase(id)
			missing.append(id)
			return null
		textures[id] = loaded
	return textures[id]


func release(prefix: String) -> void:
	for id: String in textures.keys():
		if id.begins_with(prefix):
			textures.erase(id)


func dim(id: String) -> Color:
	# Uniform RGBA is extracted at build time. Avoid a full-screen texture allocation.
	return colors.get(id, Color(0, 0, 0, 0.65))
