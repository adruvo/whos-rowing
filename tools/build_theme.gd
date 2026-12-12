extends SceneTree
## Regenerates src/ui/theme/main_theme.tres from ThemeBuilder.
## Run: tools\build_theme.cmd


func _init() -> void:
	var theme: Theme = ThemeBuilder.build()
	var error: Error = ResourceSaver.save(theme, "res://src/ui/theme/main_theme.tres")
	print("Theme saved: %s" % error_string(error))
	quit(0 if error == OK else 1)
