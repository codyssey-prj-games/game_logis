extends Node

# --check-only 단일 파일 모드에는 AppState가 없어 프로젝트를 통해 파싱한다.
func _ready() -> void:
	var count := 0
	var failures := 0
	for folder in ["autoload", "scripts", "ui", "scenes", "data", "tests"]:
		var base: String = "res://" + folder
		for file in DirAccess.get_files_at(base):
			if file.get_extension() not in ["gd", "tscn", "tres"]:
				continue
			var path := base.path_join(file)
			var resource := ResourceLoader.load(path)
			count += 1
			if resource == null or (resource is Script and not resource.can_instantiate()):
				failures += 1
				push_error(path)
	print("PARSE: %d/%d passed" % [count - failures, count])
	get_tree().quit(1 if failures > 0 or count == 0 else 0)
