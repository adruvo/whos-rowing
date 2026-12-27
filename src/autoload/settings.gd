extends Node
## Loads, applies and saves player settings. Values live in SettingsData; this node only
## pushes them into the engine. Applied once at boot, then on every change.

const DEFAULT_PATH: String = "user://settings.cfg"
const BUS_MASTER: StringName = &"Master"
const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"
const BUS_UI: StringName = &"UI"
const BUS_VOICE: StringName = &"Voice"
## Actions the player may rebind. ui_* actions stay fixed so menus always work.
const REMAPPABLE_ACTIONS: Array[StringName] = [
	&"move_up",
	&"move_down",
	&"move_left",
	&"move_right",
	&"action_primary",
	&"action_secondary",
	&"interact",
	&"grab",
	&"honk",
	&"call_wheel",
	&"call_point",
	&"talk",
	&"letter",
	&"pause",
]

var data: SettingsData = SettingsData.new()

var _path: String = DEFAULT_PATH
var _default_bindings: Dictionary[StringName, Array] = {}


func _ready() -> void:
	BootClock.mark("engine started")
	for action: StringName in REMAPPABLE_ACTIONS:
		if InputMap.has_action(action):
			_default_bindings[action] = InputMap.action_get_events(action)
	data.load_from(_path)
	apply_all()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save()


## Switches the settings file (tests use a throwaway path) and reloads from it.
func use_path(file_path: String) -> void:
	_path = file_path
	data.reset()
	data.load_from(_path)
	apply_all()


func save() -> Error:
	return data.save_to(_path)


func reset_to_defaults() -> void:
	data.reset()
	apply_all()
	save()


func apply_all() -> void:
	_apply_audio()
	_apply_window()
	_apply_graphics()
	_apply_ui_scale()
	_apply_language()
	_apply_bindings()
	Juice.reduced_motion = data.reduced_motion
	Juice.calm_flashes = not data.flashes
	Palette.color_safe = data.color_safe_palette
	Events.setting_changed.emit(&"")


func set_master_volume(value: float) -> void:
	data.master_volume = clampf(value, 0.0, 1.0)
	_apply_audio()
	_changed(&"master_volume")


func set_music_volume(value: float) -> void:
	data.music_volume = clampf(value, 0.0, 1.0)
	_apply_audio()
	_changed(&"music_volume")


func set_sfx_volume(value: float) -> void:
	data.sfx_volume = clampf(value, 0.0, 1.0)
	_apply_audio()
	_changed(&"sfx_volume")


## Voice never starts by itself: the default is off.
func set_voice_mode(mode: SettingsData.VoiceMode) -> void:
	data.voice_mode = mode
	_changed(&"voice_mode")


func set_voice_volume(value: float) -> void:
	data.voice_volume = clampf(value, 0.0, 1.0)
	_apply_audio()
	_changed(&"voice_volume")


func set_window_mode(mode: SettingsData.WindowMode) -> void:
	data.window_mode = mode
	_apply_window()
	_changed(&"window_mode")


func set_vsync(enabled: bool) -> void:
	data.vsync = enabled
	_apply_window()
	_changed(&"vsync")


func set_graphics(graphics: SettingsData.Graphics) -> void:
	data.graphics = graphics
	_apply_graphics()
	_changed(&"graphics")


func set_ui_scale(value: float) -> void:
	data.ui_scale = clampf(value, SettingsData.UI_SCALE_MIN, SettingsData.UI_SCALE_MAX)
	_apply_ui_scale()
	_changed(&"ui_scale")


func set_language(locale: String) -> void:
	data.language = locale
	_apply_language()
	_changed(&"language")


func set_reduced_motion(enabled: bool) -> void:
	data.reduced_motion = enabled
	Juice.reduced_motion = enabled
	_changed(&"reduced_motion")


func set_flashes(enabled: bool) -> void:
	data.flashes = enabled
	Juice.calm_flashes = not enabled
	_changed(&"flashes")


## For the crew of this captain: secret errands and the river court (docs/whose-fault.md).
func set_whose_fault(enabled: bool) -> void:
	data.whose_fault = enabled
	_changed(&"whose_fault")


## The first-launch questions are done; they are not asked again, even after a reset.
func set_welcomed() -> void:
	data.welcomed = true
	_changed(&"welcomed")


## Nobody is asked twice about the microphone.
func set_voice_asked() -> void:
	data.voice_asked = true
	_changed(&"voice_asked")


func set_color_safe_palette(enabled: bool) -> void:
	data.color_safe_palette = enabled
	Palette.color_safe = enabled
	_changed(&"color_safe_palette")


func set_hold_to_row(enabled: bool) -> void:
	data.hold_to_row = enabled
	_changed(&"hold_to_row")


## Language in use right now ("en", "sk").
func current_language() -> String:
	return data.resolve_language(OS.get_locale(), GameConfig.SUPPORTED_LOCALES)


## Replaces the binding of one device kind (keyboard or gamepad) for an action and keeps
## the bindings of the other kind. A key or button that another rebindable action used
## moves over: that action gets this one's old binding, so no key does two things. Returns
## the action that was swapped, empty when none was.
func rebind(action: StringName, event: InputEvent) -> StringName:
	if not InputMap.has_action(action):
		return &""
	var replace_pad: bool = _is_pad(event)
	var events: Array[InputEvent] = []
	var old: Array[InputEvent] = []
	var sticks: Array[InputEvent] = []
	for existing: InputEvent in InputMap.action_get_events(action):
		if _is_stick(existing):
			sticks.append(existing)
		elif _is_pad(existing) != replace_pad:
			events.append(existing)
		else:
			old.append(existing)
	events.append(event)
	# Behind the button, which is the one that the screens name.
	events.append_array(sticks)
	var swapped: StringName = &""
	for other: StringName in REMAPPABLE_ACTIONS:
		if other == action or not InputMap.has_action(other):
			continue
		var kept: Array[InputEvent] = []
		var clash: bool = false
		for existing: InputEvent in InputMap.action_get_events(other):
			if InputGlyphs.same_input(existing, event):
				clash = true
			else:
				kept.append(existing)
		if not clash:
			continue
		swapped = other
		if not old.is_empty() and not InputGlyphs.same_input(old[0], event):
			kept.append(old[0])
		data.set_binding(other, kept)
	data.set_binding(action, events)
	_apply_bindings()
	_changed(&"input_bindings")
	return swapped


func reset_bindings() -> void:
	data.clear_bindings()
	_apply_bindings()
	_changed(&"input_bindings")


func _changed(key: StringName) -> void:
	Events.setting_changed.emit(key)


func _apply_audio() -> void:
	_set_bus(BUS_MASTER, data.master_volume)
	_set_bus(BUS_MUSIC, data.music_volume)
	_set_bus(BUS_SFX, data.sfx_volume)
	_set_bus(BUS_UI, data.sfx_volume)
	_set_bus(BUS_VOICE, data.voice_volume)


func _set_bus(bus: StringName, linear: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, linear <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.001)))


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return
	if _window_is_embedded():
		return
	var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_WINDOWED
	match data.window_mode:
		SettingsData.WindowMode.BORDERLESS_FULLSCREEN:
			mode = DisplayServer.WINDOW_MODE_FULLSCREEN
		SettingsData.WindowMode.EXCLUSIVE_FULLSCREEN:
			mode = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	var current: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	var is_full: bool = (
		current == DisplayServer.WINDOW_MODE_FULLSCREEN
		or current == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)
	# Leave maximized / user sized windows alone when the setting says windowed.
	if mode != current and (mode != DisplayServer.WINDOW_MODE_WINDOWED or is_full):
		DisplayServer.window_set_mode(mode)
	var vsync: DisplayServer.VSyncMode = (
		DisplayServer.VSYNC_ENABLED if data.vsync else DisplayServer.VSYNC_DISABLED
	)
	if DisplayServer.window_get_vsync_mode() != vsync:
		DisplayServer.window_set_vsync_mode(vsync)


## The low level also draws the 3D picture smaller than the window; text stays sharp.
func _apply_graphics() -> void:
	Look.set_level(Look.level_for(data.graphics, RenderingServer.get_video_adapter_type()))
	var root: Window = get_tree().root
	root.msaa_3d = Viewport.MSAA_DISABLED if Look.is_low() else Viewport.MSAA_4X
	var plain: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	# Compatibility has nothing else against jagged edges, and there it is cheap.
	if Look.level == Look.Level.MEDIUM or (plain and Look.is_low()):
		root.msaa_3d = Viewport.MSAA_2X
	var deck: bool = Look.is_deck(
		OS.get_environment("SteamDeck"), RenderingServer.get_video_adapter_name()
	)
	root.scaling_3d_scale = Look.scale_for(Look.level, deck)


func _window_is_embedded() -> bool:
	return Engine.is_embedded_in_editor()


func _apply_ui_scale() -> void:
	var root: Window = get_tree().root
	if not root.size_changed.is_connected(_apply_ui_scale):
		root.size_changed.connect(_apply_ui_scale)
	var wanted: float = SettingsData.scale_in(data.ui_scale, Vector2(root.size))
	if not is_equal_approx(root.content_scale_factor, wanted):
		root.content_scale_factor = wanted


func _apply_language() -> void:
	TranslationServer.set_locale(current_language())


func _apply_bindings() -> void:
	for action: StringName in _default_bindings:
		var events: Array = _default_bindings[action]
		var key: String = String(action)
		if data.input_bindings.has(key):
			events = data.input_bindings[key]
		InputMap.action_erase_events(action)
		for item: Variant in events:
			if item is InputEvent:
				var event: InputEvent = item
				InputMap.action_add_event(action, event)


## The left stick always walks, whatever button does it too.
static func _is_stick(event: InputEvent) -> bool:
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	return motion != null and motion.axis <= JOY_AXIS_LEFT_Y


static func _is_pad(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion
