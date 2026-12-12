extends SceneTree
## Compiles every script in src/, test/ and tools/ and fails on any error. Because the
## project turns the unsafe_* and untyped warnings into errors, this is the type check.
## Run: tools\lint.cmd (which also runs gdformat and gdlint)

const ROOTS: PackedStringArray = ["res://src", "res://test", "res://tools"]


func _process(_delta: float) -> bool:
	var failed: int = 0
	var total: int = 0
	for root_path: String in ROOTS:
		for path: String in _scripts(root_path):
			if path == "res://tools/check_scripts.gd":
				continue
			total += 1
			var script: GDScript = load(path)
			if script == null or not script.can_instantiate():
				failed += 1
				printerr("FAILED: %s" % path)
	print("Checked %d scripts, %d failed" % [total, failed])
	quit(1 if failed > 0 else 0)
	return true


func _scripts(dir_path: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(dir_path):
		if file.ends_with(".gd"):
			result.append(dir_path.path_join(file))
	for dir: String in DirAccess.get_directories_at(dir_path):
		result.append_array(_scripts(dir_path.path_join(dir)))
	return result
