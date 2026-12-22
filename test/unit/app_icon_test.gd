extends GdUnitTestSuite
## The logo of the engine must never stand for the game: not on the exe, not on the window or
## the taskbar, not on the first screen.

const PRESETS: String = "res://export_presets.cfg"


func test_the_window_and_the_first_screen_have_our_own_picture() -> void:
	var icon: String = ProjectSettings.get_setting("application/config/icon", "")
	assert_str(icon).is_not_empty()
	assert_bool(FileAccess.file_exists(icon)).is_true()
	if ProjectSettings.get_setting("application/boot_splash/show_image", true):
		var splash: String = ProjectSettings.get_setting("application/boot_splash/image", "")
		assert_str(splash).is_not_empty()
		assert_bool(FileAccess.file_exists(splash)).is_true()


func test_every_windows_build_carries_our_icon_and_name() -> void:
	var presets: ConfigFile = ConfigFile.new()
	assert_int(presets.load(PRESETS)).is_equal(OK)
	var checked: int = 0
	for section: String in presets.get_sections():
		if presets.get_value(section, "platform", "") != "Windows Desktop":
			continue
		var options: String = section + ".options"
		var icon: String = presets.get_value(options, "application/icon", "")
		assert_bool(presets.get_value(options, "application/modify_resources", false)).is_true()
		assert_str(icon).is_not_empty()
		assert_bool(FileAccess.file_exists(icon)).is_true()
		assert_str(presets.get_value(options, "application/product_name", "")).is_not_empty()
		checked += 1
	assert_int(checked).is_greater(0)
