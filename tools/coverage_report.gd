extends SceneTree
## Poor man's coverage: lists every script in src/ and whether a test references it.
## GDScript has no working line coverage tool, so the rule is: every class that is not a
## view must be named in at least one test file. Views are checked by the integration
## tests and the autoplay screenshots, and are listed here for information.
##
## Run: tools\coverage_report.cmd      Exit code 1 when a non-view class has no test.

const SRC: String = "res://src"
const TESTS: String = "res://test"
## Folders that only hold views (scenes and their scripts).
const VIEW_FOLDERS: PackedStringArray = [
	"res://src/game/",
	"res://src/ui/main_menu/",
	"res://src/ui/lobby/",
	"res://src/ui/settings/",
	"res://src/ui/pause/",
	"res://src/ui/dialogs/",
	"res://src/ui/widgets/",
]


func _init() -> void:
	var tests: String = _read_all(TESTS)
	var autoloads: Dictionary[String, String] = _autoload_names()
	var missing: PackedStringArray = PackedStringArray()
	var covered: int = 0
	var required: int = 0
	print("%-52s %-8s %s" % ["script", "kind", "tested"])
	for path: String in _scripts(SRC):
		var identifier: String = _identifier(path, autoloads)
		var is_view: bool = _is_view(path)
		var referenced: bool = _mentions(tests, identifier)
		print(
			(
				"%-52s %-8s %s"
				% [
					path.trim_prefix("res://"),
					"view" if is_view else "logic",
					"yes" if referenced else "NO"
				]
			)
		)
		if is_view:
			continue
		required += 1
		if referenced:
			covered += 1
		else:
			missing.append("%s (%s)" % [path, identifier])
	var percent: float = 100.0 * float(covered) / float(maxi(required, 1))
	print("")
	print("Non-view classes referenced by tests: %d/%d (%.0f%%)" % [covered, required, percent])
	for item: String in missing:
		printerr("NOT TESTED: %s" % item)
	quit(0 if missing.is_empty() else 1)


## class_name of the script, or the autoload name for autoload scripts.
func _identifier(path: String, autoloads: Dictionary[String, String]) -> String:
	if autoloads.has(path):
		return autoloads[path]
	var regex: RegEx = RegEx.create_from_string("(?m)^class_name\\s+(\\w+)")
	var found: RegExMatch = regex.search(FileAccess.get_file_as_string(path))
	return found.get_string(1) if found != null else path


func _mentions(text: String, identifier: String) -> bool:
	if identifier.begins_with("res://"):
		# Scripts without a class name count when a test loads them or their scene.
		return text.contains(identifier) or text.contains(identifier.get_basename() + ".tscn")
	var regex: RegEx = RegEx.create_from_string("\\b%s\\b" % identifier)
	return regex.search(text) != null


func _is_view(path: String) -> bool:
	for folder: String in VIEW_FOLDERS:
		if path.begins_with(folder):
			return true
	return false


func _autoload_names() -> Dictionary[String, String]:
	var result: Dictionary[String, String] = {}
	for property: Dictionary in ProjectSettings.get_property_list():
		var name: String = property["name"]
		if not name.begins_with("autoload/"):
			continue
		var script_path: String = str(ProjectSettings.get_setting(name)).trim_prefix("*")
		result[script_path] = name.trim_prefix("autoload/")
	return result


func _scripts(dir_path: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(dir_path):
		if file.ends_with(".gd"):
			result.append(dir_path.path_join(file))
	for dir: String in DirAccess.get_directories_at(dir_path):
		result.append_array(_scripts(dir_path.path_join(dir)))
	return result


func _read_all(dir_path: String) -> String:
	var text: String = ""
	for path: String in _scripts(dir_path):
		text += FileAccess.get_file_as_string(path) + "\n"
	return text
