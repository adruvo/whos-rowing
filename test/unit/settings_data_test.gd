extends GdUnitTestSuite

var _path: String


func before_test() -> void:
	_path = create_temp_dir("settings_data").path_join("settings.cfg")
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	return event


func test_defaults() -> void:
	var data: SettingsData = SettingsData.new()
	assert_float(data.master_volume).is_equal(1.0)
	assert_bool(data.vsync).is_true()
	assert_float(data.ui_scale).is_equal(1.0)
	assert_int(data.graphics).is_equal(SettingsData.Graphics.AUTO)
	assert_str(data.language).is_equal("")
	assert_bool(data.reduced_motion).is_false()
	assert_float(data.screen_shake).is_equal(1.0)
	assert_bool(data.color_safe_palette).is_false()
	assert_bool(data.flashes).is_true()
	assert_bool(data.hold_to_row).is_false()
	assert_bool(data.welcomed).is_false()
	assert_int(data.window_mode).is_equal(SettingsData.WindowMode.WINDOWED)
	assert_int(data.voice_mode).is_equal(SettingsData.VoiceMode.OFF)
	assert_float(data.voice_volume).is_equal(1.0)


func test_missing_file_keeps_defaults() -> void:
	var data: SettingsData = SettingsData.new()
	assert_int(data.load_from(_path)).is_not_equal(OK)
	assert_float(data.music_volume).is_equal(0.8)


func test_round_trip_of_every_value() -> void:
	var data: SettingsData = SettingsData.new()
	data.master_volume = 0.35
	data.music_volume = 0.1
	data.sfx_volume = 0.55
	data.window_mode = SettingsData.WindowMode.BORDERLESS_FULLSCREEN
	data.vsync = false
	data.ui_scale = 1.25
	data.graphics = SettingsData.Graphics.MEDIUM
	data.language = "sk"
	data.reduced_motion = true
	data.screen_shake = 0.25
	data.color_safe_palette = true
	data.flashes = false
	data.hold_to_row = true
	data.welcomed = true
	data.voice_mode = SettingsData.VoiceMode.PUSH_TO_TALK
	data.voice_volume = 0.45
	assert_int(data.save_to(_path)).is_equal(OK)
	var loaded: SettingsData = SettingsData.new()
	assert_int(loaded.load_from(_path)).is_equal(OK)
	assert_float(loaded.master_volume).is_equal_approx(0.35, 0.0001)
	assert_float(loaded.music_volume).is_equal_approx(0.1, 0.0001)
	assert_float(loaded.sfx_volume).is_equal_approx(0.55, 0.0001)
	assert_int(loaded.window_mode).is_equal(SettingsData.WindowMode.BORDERLESS_FULLSCREEN)
	assert_bool(loaded.vsync).is_false()
	assert_float(loaded.ui_scale).is_equal_approx(1.25, 0.0001)
	assert_int(loaded.graphics).is_equal(SettingsData.Graphics.MEDIUM)
	assert_str(loaded.language).is_equal("sk")
	assert_bool(loaded.reduced_motion).is_true()
	assert_float(loaded.screen_shake).is_equal_approx(0.25, 0.0001)
	assert_bool(loaded.color_safe_palette).is_true()
	assert_bool(loaded.flashes).is_false()
	assert_bool(loaded.hold_to_row).is_true()
	assert_bool(loaded.welcomed).is_true()
	assert_int(loaded.voice_mode).is_equal(SettingsData.VoiceMode.PUSH_TO_TALK)
	assert_float(loaded.voice_volume).is_equal_approx(0.45, 0.0001)
	loaded.reset()
	assert_int(loaded.graphics).is_equal(SettingsData.Graphics.AUTO)
	assert_bool(loaded.flashes).is_true()
	# The first-launch questions are not asked again after a reset.
	assert_bool(loaded.welcomed).is_true()
	assert_int(loaded.voice_mode).is_equal(SettingsData.VoiceMode.OFF)
	assert_float(loaded.voice_volume).is_equal(1.0)


func test_input_bindings_are_saved_as_events() -> void:
	var data: SettingsData = SettingsData.new()
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	data.set_binding("action_primary", [_key(KEY_K), pad])
	data.save_to(_path)
	var loaded: SettingsData = SettingsData.new()
	loaded.load_from(_path)
	assert_bool(loaded.input_bindings.has("action_primary")).is_true()
	var events: Array = loaded.input_bindings["action_primary"]
	assert_int(events.size()).is_equal(2)
	var key: InputEventKey = events[0]
	var button: InputEventJoypadButton = events[1]
	assert_int(key.physical_keycode).is_equal(KEY_K)
	assert_int(button.button_index).is_equal(JOY_BUTTON_Y)
	loaded.clear_bindings()
	assert_dict(loaded.input_bindings).is_empty()


func test_bad_values_are_clamped_or_replaced() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("audio", "master", 7.0)
	config.set_value("audio", "music", -3)
	config.set_value("audio", "sfx", "loud")
	config.set_value("audio", "voice_mode", 42)
	config.set_value("audio", "voice", "loud")
	config.set_value("video", "window_mode", 42)
	config.set_value("video", "vsync", "yes")
	config.set_value("video", "ui_scale", 99.0)
	config.set_value("video", "graphics", 12)
	config.set_value("game", "language", 5)
	config.set_value("game", "screen_shake", NAN)
	config.set_value("input", "move_up", "not events")
	config.set_value("input", "move_down", [1, 2])
	var data: SettingsData = SettingsData.new()
	data.read_config(config)
	assert_float(data.master_volume).is_equal(1.0)
	assert_float(data.music_volume).is_equal(0.0)
	assert_float(data.sfx_volume).is_equal(1.0)
	assert_int(data.window_mode).is_equal(SettingsData.WindowMode.EXCLUSIVE_FULLSCREEN)
	# A broken value never turns the microphone on.
	assert_int(data.voice_mode).is_equal(SettingsData.VoiceMode.OFF)
	assert_float(data.voice_volume).is_equal(1.0)
	assert_bool(data.vsync).is_true()
	assert_float(data.ui_scale).is_equal(SettingsData.UI_SCALE_MAX)
	assert_int(data.graphics).is_equal(SettingsData.Graphics.AUTO)
	assert_str(data.language).is_equal("")
	assert_float(data.screen_shake).is_equal(1.0)
	assert_dict(data.input_bindings).is_empty()


func test_garbage_file_keeps_defaults() -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string("this is [not a config = = file")
	file.close()
	var data: SettingsData = SettingsData.new()
	data.load_from(_path)
	assert_float(data.master_volume).is_equal(1.0)


func test_reset_restores_defaults() -> void:
	var data: SettingsData = SettingsData.new()
	data.master_volume = 0.2
	data.language = "sk"
	data.set_binding("pause", [_key(KEY_P)])
	data.reset()
	assert_float(data.master_volume).is_equal(1.0)
	assert_str(data.language).is_equal("")
	assert_dict(data.input_bindings).is_empty()


func test_resolve_language() -> void:
	var supported: PackedStringArray = PackedStringArray(["en", "sk"])
	var data: SettingsData = SettingsData.new()
	assert_str(data.resolve_language("sk_SK", supported)).is_equal("sk")
	assert_str(data.resolve_language("de_DE", supported)).is_equal("en")
	data.language = "sk"
	assert_str(data.resolve_language("en_US", supported)).is_equal("sk")
	data.language = "xx"
	assert_str(data.resolve_language("en_US", supported)).is_equal("en")
	assert_str(data.resolve_language("en_US", PackedStringArray())).is_equal("en")


func test_a_small_window_gets_a_bigger_interface() -> void:
	for size: Vector2 in [Vector2(1920, 1080), Vector2(1280, 800), Vector2(2560, 1440)]:
		assert_float(SettingsData.scale_in(1.0, size)).is_equal(1.0)
	var small: float = SettingsData.scale_in(1.0, Vector2(1024, 600))
	# The smallest text (26 in the design) stays at 16 pixels.
	assert_float(26.0 * small * 1024.0 / 1920.0).is_greater_equal(16.0)
	assert_float(SettingsData.scale_in(1.5, Vector2(1024, 600))).is_equal(1.5)
	assert_float(SettingsData.scale_in(1.25, Vector2.ZERO)).is_equal(1.25)
