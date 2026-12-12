extends GdUnitTestSuite


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	return event


func _button(index: JoyButton) -> InputEventJoypadButton:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = index
	return event


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event


func test_device_for_event() -> void:
	assert_int(InputGlyphs.device_for_event(_key(KEY_A))).is_equal(InputGlyphs.Device.KEYBOARD)
	assert_int(InputGlyphs.device_for_event(_button(JOY_BUTTON_A))).is_equal(
		InputGlyphs.Device.GAMEPAD
	)
	assert_int(InputGlyphs.device_for_event(_axis(JOY_AXIS_LEFT_X, 0.9))).is_equal(
		InputGlyphs.Device.GAMEPAD
	)
	assert_int(InputGlyphs.device_for_event(InputEventScreenTouch.new())).is_equal(
		InputGlyphs.Device.TOUCH
	)
	assert_int(InputGlyphs.device_for_event(InputEventMouseButton.new())).is_equal(
		InputGlyphs.Device.KEYBOARD
	)


func test_noise_does_not_switch_device() -> void:
	assert_int(InputGlyphs.device_for_event(_axis(JOY_AXIS_LEFT_X, 0.1))).is_equal(-1)
	assert_int(InputGlyphs.device_for_event(InputEventMouseMotion.new())).is_equal(-1)


func test_event_text() -> void:
	assert_str(InputGlyphs.event_text(_key(KEY_SPACE))).is_equal("Space")
	assert_str(InputGlyphs.event_text(_key(KEY_W))).is_equal("W")
	assert_str(InputGlyphs.event_text(_button(JOY_BUTTON_A))).is_equal("A")
	assert_str(InputGlyphs.event_text(_button(JOY_BUTTON_START))).is_equal("Start")
	assert_str(InputGlyphs.event_text(_button(JOY_BUTTON_PADDLE1))).is_equal(
		"Btn %d" % JOY_BUTTON_PADDLE1
	)
	assert_str(InputGlyphs.event_text(_axis(JOY_AXIS_LEFT_X, -1.0))).is_equal("LS Left")
	assert_str(InputGlyphs.event_text(_axis(JOY_AXIS_RIGHT_Y, 1.0))).is_equal("RS Down")
	assert_str(InputGlyphs.event_text(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))).is_equal("RT")
	assert_str(InputGlyphs.event_text(InputEventMouseMotion.new())).is_equal("")


func test_keycode_fallback_when_no_physical_key() -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_ENTER
	assert_str(InputGlyphs.event_text(event)).is_equal("Enter")


func test_action_text_by_device() -> void:
	assert_str(InputGlyphs.action_text(&"ui_accept", InputGlyphs.Device.KEYBOARD)).is_equal("Enter")
	assert_str(InputGlyphs.action_text(&"ui_accept", InputGlyphs.Device.GAMEPAD)).is_equal("A")
	assert_str(InputGlyphs.action_text(&"ui_cancel", InputGlyphs.Device.GAMEPAD)).is_equal("B")
	assert_str(InputGlyphs.action_text(&"pause", InputGlyphs.Device.GAMEPAD)).is_equal("Start")
	assert_str(InputGlyphs.action_text(&"ui_accept", InputGlyphs.Device.TOUCH)).is_equal("")
	assert_str(InputGlyphs.action_text(&"no_such_action", InputGlyphs.Device.KEYBOARD)).is_equal("")


func test_every_gameplay_action_has_keyboard_and_gamepad_binding() -> void:
	for action: StringName in Settings.REMAPPABLE_ACTIONS:
		assert_str(InputGlyphs.action_text(action, InputGlyphs.Device.KEYBOARD)).is_not_empty()
		assert_str(InputGlyphs.action_text(action, InputGlyphs.Device.GAMEPAD)).is_not_empty()
