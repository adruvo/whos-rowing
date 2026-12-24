extends GdUnitTestSuite


func after_test() -> void:
	InputGlyphs.pad_style = InputGlyphs.PadStyle.XBOX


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


func test_same_input_compares_keys_and_buttons() -> void:
	assert_bool(InputGlyphs.same_input(_key(KEY_E), _key(KEY_E))).is_true()
	assert_bool(InputGlyphs.same_input(_key(KEY_E), _key(KEY_F))).is_false()
	var by_label: InputEventKey = InputEventKey.new()
	by_label.keycode = KEY_E
	assert_bool(InputGlyphs.same_input(by_label, _key(KEY_E))).is_true()
	assert_bool(InputGlyphs.same_input(_button(JOY_BUTTON_A), _button(JOY_BUTTON_A))).is_true()
	assert_bool(InputGlyphs.same_input(_button(JOY_BUTTON_A), _button(JOY_BUTTON_B))).is_false()
	assert_bool(InputGlyphs.same_input(_key(KEY_A), _button(JOY_BUTTON_A))).is_false()
	assert_bool(InputGlyphs.same_input(InputEventKey.new(), InputEventKey.new())).is_false()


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
	assert_str(InputGlyphs.event_text(_button(JOY_BUTTON_START))).is_equal("Menu")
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
	assert_str(InputGlyphs.action_text(&"pause", InputGlyphs.Device.GAMEPAD)).is_equal("Menu")
	assert_str(InputGlyphs.action_text(&"ui_accept", InputGlyphs.Device.TOUCH)).is_equal("")
	assert_str(InputGlyphs.action_text(&"no_such_action", InputGlyphs.Device.KEYBOARD)).is_equal("")


func test_every_gameplay_action_has_keyboard_and_gamepad_binding() -> void:
	for action: StringName in Settings.REMAPPABLE_ACTIONS:
		assert_str(InputGlyphs.action_text(action, InputGlyphs.Device.KEYBOARD)).is_not_empty()
		assert_str(InputGlyphs.action_text(action, InputGlyphs.Device.GAMEPAD)).is_not_empty()


func test_pad_style_from_the_pad_name() -> void:
	var style: Callable = InputGlyphs.style_for
	assert_int(style.call("Xbox Series Controller")).is_equal(InputGlyphs.PadStyle.XBOX)
	assert_int(style.call("PS5 Controller")).is_equal(InputGlyphs.PadStyle.PLAYSTATION)
	assert_int(style.call("Sony DualSense")).is_equal(InputGlyphs.PadStyle.PLAYSTATION)
	assert_int(style.call("Nintendo Switch Pro Controller")).is_equal(InputGlyphs.PadStyle.NINTENDO)
	assert_int(style.call("Steam Deck")).is_equal(InputGlyphs.PadStyle.DECK)
	assert_int(style.call("Steam Virtual Gamepad", true)).is_equal(InputGlyphs.PadStyle.DECK)
	assert_int(style.call("Steam Virtual Gamepad", false)).is_equal(InputGlyphs.PadStyle.XBOX)
	assert_int(style.call("")).is_equal(InputGlyphs.PadStyle.XBOX)


func test_button_names_follow_the_pad_style() -> void:
	var bottom: int = JOY_BUTTON_A
	assert_str(InputGlyphs.button_text(bottom, InputGlyphs.PadStyle.XBOX)).is_equal("A")
	assert_str(InputGlyphs.button_text(bottom, InputGlyphs.PadStyle.PLAYSTATION)).is_equal("Cross")
	# Godot names buttons by place: the bottom button of a Switch pad is labelled B.
	assert_str(InputGlyphs.button_text(bottom, InputGlyphs.PadStyle.NINTENDO)).is_equal("B")
	assert_str(InputGlyphs.button_text(JOY_BUTTON_START, InputGlyphs.PadStyle.NINTENDO)).is_equal(
		"+"
	)
	(
		assert_str(InputGlyphs.button_text(JOY_BUTTON_LEFT_SHOULDER, InputGlyphs.PadStyle.DECK))
		. is_equal("L1")
	)
	InputGlyphs.pad_style = InputGlyphs.PadStyle.PLAYSTATION
	assert_str(InputGlyphs.action_text(&"ui_cancel", InputGlyphs.Device.GAMEPAD)).is_equal("Circle")
	assert_str(InputGlyphs.event_text(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))).is_equal("R2")
	# Walking is moving the stick, not pressing it: never "L3".
	assert_str(InputGlyphs.move_text(InputGlyphs.Device.GAMEPAD)).is_equal("LS")
	InputGlyphs.pad_style = InputGlyphs.PadStyle.DECK
	assert_str(InputGlyphs.event_text(_axis(JOY_AXIS_LEFT_X, -1.0))).is_equal("LS Left")
	assert_str(InputGlyphs.move_text(InputGlyphs.Device.GAMEPAD)).is_equal("LS")


func test_every_style_names_every_button() -> void:
	assert_int(InputGlyphs.PAD_NAMES.size()).is_equal(
		InputGlyphs.PAD_NAMES_PER * InputGlyphs.PadStyle.size()
	)


## Rebinding check: no two gameplay actions share a key or a pad button in the defaults,
## so a player who rebinds starts from a clean map.
func test_default_bindings_do_not_clash() -> void:
	var seen: Dictionary = {}
	for action: StringName in Settings.REMAPPABLE_ACTIONS:
		for event: InputEvent in InputMap.action_get_events(action):
			var text: String = InputGlyphs.event_text(event)
			if text.is_empty():
				continue
			var key: String = "%s:%s" % [event.get_class(), text]
			(
				assert_str(str(seen.get(key, action)))
				. override_failure_message(
					"%s is bound to %s and %s" % [text, seen.get(key, ""), action]
				)
				. is_equal(str(action))
			)
			seen[key] = action


func test_a_second_pad_is_explained_once() -> void:
	assert_bool(InputGlyphs.tells_one_rower(1, false)).is_false()
	assert_bool(InputGlyphs.tells_one_rower(2, false)).is_true()
	assert_bool(InputGlyphs.tells_one_rower(3, true)).is_false()


func test_sideways_is_one_glyph() -> void:
	assert_str(InputGlyphs.sideways_text(InputGlyphs.Device.GAMEPAD)).is_equal("D-pad")
	assert_str(InputGlyphs.sideways_text(InputGlyphs.Device.KEYBOARD)).is_equal("Left Right")
	assert_str(InputGlyphs.sideways_text(InputGlyphs.Device.TOUCH)).is_empty()


func test_prompts_are_drawn_as_what_they_are() -> void:
	assert_int(GlyphCap.shape_of("Space", false)).is_equal(GlyphCap.Shape.KEYS)
	assert_int(GlyphCap.shape_of("A", false)).is_equal(GlyphCap.Shape.KEYS)
	assert_int(GlyphCap.shape_of("A", true)).is_equal(GlyphCap.Shape.FACE)
	assert_int(GlyphCap.shape_of("Triangle", true)).is_equal(GlyphCap.Shape.FACE)
	assert_int(GlyphCap.shape_of("LB", true)).is_equal(GlyphCap.Shape.SHOULDER)
	assert_int(GlyphCap.shape_of("R2", true)).is_equal(GlyphCap.Shape.TRIGGER)
	assert_int(GlyphCap.shape_of("LS", true)).is_equal(GlyphCap.Shape.STICK)
	assert_int(GlyphCap.shape_of("D-Left", true)).is_equal(GlyphCap.Shape.DPAD)
	assert_int(GlyphCap.shape_of("Start", true)).is_equal(GlyphCap.Shape.SMALL)
	assert_array(GlyphCap.keys_of("WASD")).has_size(4)
	assert_array(GlyphCap.keys_of("Left Right")).has_size(2)
	assert_array(GlyphCap.keys_of("Page Up")).has_size(1)


func test_a_cap_makes_room_for_its_word() -> void:
	var short: GlyphCap = auto_free(GlyphCap.new("E"))
	var long: GlyphCap = auto_free(GlyphCap.new("Space"))
	assert_float(short.custom_minimum_size.x).is_equal(short.tall)
	assert_float(long.custom_minimum_size.x).is_greater(short.custom_minimum_size.x)


func test_everything_a_hand_can_press_can_be_bound() -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	assert_object(InputGlyphs.binding_of(click)).is_null()
	click.pressed = true
	assert_bool(InputGlyphs.same_input(InputGlyphs.binding_of(click), click)).is_true()
	click.button_index = MOUSE_BUTTON_WHEEL_UP
	assert_object(InputGlyphs.binding_of(click)).is_null()
	var trigger: InputEventJoypadMotion = InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 0.3
	assert_object(InputGlyphs.binding_of(trigger)).is_null()
	trigger.axis_value = 0.8
	var bound: InputEventJoypadMotion = InputGlyphs.binding_of(trigger)
	assert_float(bound.axis_value).is_equal(1.0)
	assert_bool(InputGlyphs.same_input(bound, trigger)).is_true()
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	assert_bool(InputGlyphs.same_input(bound, trigger)).is_false()
	assert_object(InputGlyphs.binding_of(InputEventMouseMotion.new())).is_null()
