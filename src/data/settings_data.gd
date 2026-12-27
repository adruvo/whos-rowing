class_name SettingsData
extends RefCounted
## Player settings as plain values, stored in a ConfigFile. No engine side effects here:
## the Settings autoload applies them.

enum WindowMode { WINDOWED, BORDERLESS_FULLSCREEN, EXCLUSIVE_FULLSCREEN }

## How rich the world is drawn. AUTO looks at the graphics card.
enum Graphics { AUTO, LOW, MEDIUM, HIGH }

## Voice chat: off (nothing is recorded or played), only while a button is held, or
## always while somebody speaks.
enum VoiceMode { OFF, PUSH_TO_TALK, OPEN }

const SECTION_AUDIO: String = "audio"
const SECTION_VIDEO: String = "video"
const SECTION_GAME: String = "game"
const SECTION_INPUT: String = "input"
const UI_SCALE_MIN: float = 0.8
const UI_SCALE_MAX: float = 1.5
## The interface is drawn for this size. In a window smaller than SMALL_WINDOW of it the text would
## fall below 16 pixels, so everything grows with what is missing.
const DESIGN: Vector2 = Vector2(1920.0, 1080.0)
const SMALL_WINDOW: float = 0.625

var master_volume: float = 1.0
var music_volume: float = 0.8
var sfx_volume: float = 1.0
var voice_mode: VoiceMode = VoiceMode.OFF
var voice_volume: float = 1.0
var window_mode: WindowMode = WindowMode.WINDOWED
var vsync: bool = true
var graphics: Graphics = Graphics.AUTO
var ui_scale: float = 1.0
## Empty means follow the system language.
var language: String = ""
var reduced_motion: bool = false
var color_safe_palette: bool = false
## Off: no blinking lamps, no bright bursts.
var flashes: bool = true
## Holding the key rows stroke after stroke, for hands that cannot tap for an evening.
var hold_to_row: bool = false
## As a captain: errands, the river court and the bucket.
var whose_fault: bool = true
## The first-launch questions were answered.
var welcomed: bool = false
## Somebody was asked whether they want to talk with the crew.
var voice_asked: bool = false
## Action name to Array[InputEvent]. Only actions the player changed are stored.
var input_bindings: Dictionary[String, Array] = {}


## How big a window is, measured on what the interface is drawn for.
static func share_of(window: Vector2) -> float:
	return minf(window.x / DESIGN.x, window.y / DESIGN.y)


## A window where every line counts.
static func is_small(window: Vector2) -> bool:
	return share_of(window) < SMALL_WINDOW


## The scale of the interface in a window of this size, for a chosen one.
static func scale_in(chosen: float, window: Vector2) -> float:
	var share: float = share_of(window)
	if share <= 0.0:
		return chosen
	return clampf(maxf(chosen, chosen * SMALL_WINDOW / share), UI_SCALE_MIN, UI_SCALE_MAX)


func reset() -> void:
	var fresh: SettingsData = SettingsData.new()
	master_volume = fresh.master_volume
	music_volume = fresh.music_volume
	sfx_volume = fresh.sfx_volume
	voice_mode = fresh.voice_mode
	voice_volume = fresh.voice_volume
	window_mode = fresh.window_mode
	vsync = fresh.vsync
	graphics = fresh.graphics
	ui_scale = fresh.ui_scale
	language = fresh.language
	reduced_motion = fresh.reduced_motion
	color_safe_palette = fresh.color_safe_palette
	flashes = fresh.flashes
	hold_to_row = fresh.hold_to_row
	whose_fault = fresh.whose_fault
	input_bindings = {}


## Loads from a file. Missing file or missing keys keep defaults; bad values are clamped.
func load_from(file_path: String) -> Error:
	var config: ConfigFile = ConfigFile.new()
	var error: Error = config.load(file_path)
	if error != OK:
		return error
	read_config(config)
	return OK


func save_to(file_path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(file_path.get_base_dir())
	return to_config().save(file_path)


func read_config(config: ConfigFile) -> void:
	master_volume = _unit(config.get_value(SECTION_AUDIO, "master", master_volume), master_volume)
	music_volume = _unit(config.get_value(SECTION_AUDIO, "music", music_volume), music_volume)
	sfx_volume = _unit(config.get_value(SECTION_AUDIO, "sfx", sfx_volume), sfx_volume)
	var voice: int = _int(config.get_value(SECTION_AUDIO, "voice_mode", voice_mode), 0)
	voice_mode = voice as VoiceMode if voice > 0 and voice < VoiceMode.size() else VoiceMode.OFF
	voice_volume = _unit(config.get_value(SECTION_AUDIO, "voice", voice_volume), voice_volume)
	var mode: int = _int(config.get_value(SECTION_VIDEO, "window_mode", window_mode), 0)
	window_mode = clampi(mode, 0, WindowMode.size() - 1) as WindowMode
	vsync = _bool(config.get_value(SECTION_VIDEO, "vsync", vsync), vsync)
	var drawn: int = _int(config.get_value(SECTION_VIDEO, "graphics", graphics), 0)
	graphics = drawn as Graphics if drawn > 0 and drawn < Graphics.size() else Graphics.AUTO
	var scale: float = _float(config.get_value(SECTION_VIDEO, "ui_scale", ui_scale), ui_scale)
	ui_scale = clampf(scale, UI_SCALE_MIN, UI_SCALE_MAX)
	var stored_language: Variant = config.get_value(SECTION_GAME, "language", language)
	language = str(stored_language) if stored_language is String else ""
	reduced_motion = _bool(config.get_value(SECTION_GAME, "reduced_motion", false), false)
	color_safe_palette = _bool(config.get_value(SECTION_GAME, "color_safe_palette", false), false)
	flashes = _bool(config.get_value(SECTION_GAME, "flashes", true), true)
	hold_to_row = _bool(config.get_value(SECTION_GAME, "hold_to_row", false), false)
	whose_fault = _bool(config.get_value(SECTION_GAME, "whose_fault", true), true)
	welcomed = _bool(config.get_value(SECTION_GAME, "welcomed", false), false)
	voice_asked = _bool(config.get_value(SECTION_AUDIO, "voice_asked", false), false)
	# Whoever has turned it on in the settings has answered.
	voice_asked = voice_asked or voice_mode != VoiceMode.OFF
	input_bindings = {}
	if config.has_section(SECTION_INPUT):
		for action: String in config.get_section_keys(SECTION_INPUT):
			var events: Array = _events(config.get_value(SECTION_INPUT, action, []))
			if not events.is_empty():
				input_bindings[action] = events


func to_config() -> ConfigFile:
	var config: ConfigFile = ConfigFile.new()
	config.set_value(SECTION_AUDIO, "master", master_volume)
	config.set_value(SECTION_AUDIO, "music", music_volume)
	config.set_value(SECTION_AUDIO, "sfx", sfx_volume)
	config.set_value(SECTION_AUDIO, "voice_mode", int(voice_mode))
	config.set_value(SECTION_AUDIO, "voice", voice_volume)
	config.set_value(SECTION_VIDEO, "window_mode", int(window_mode))
	config.set_value(SECTION_VIDEO, "vsync", vsync)
	config.set_value(SECTION_VIDEO, "graphics", int(graphics))
	config.set_value(SECTION_VIDEO, "ui_scale", ui_scale)
	config.set_value(SECTION_GAME, "language", language)
	config.set_value(SECTION_GAME, "reduced_motion", reduced_motion)
	config.set_value(SECTION_GAME, "color_safe_palette", color_safe_palette)
	config.set_value(SECTION_GAME, "flashes", flashes)
	config.set_value(SECTION_GAME, "hold_to_row", hold_to_row)
	config.set_value(SECTION_GAME, "whose_fault", whose_fault)
	config.set_value(SECTION_GAME, "welcomed", welcomed)
	config.set_value(SECTION_AUDIO, "voice_asked", voice_asked)
	for action: String in input_bindings:
		config.set_value(SECTION_INPUT, action, input_bindings[action])
	return config


func set_binding(action: String, events: Array[InputEvent]) -> void:
	var stored: Array = []
	for event: InputEvent in events:
		stored.append(event)
	input_bindings[action] = stored


func clear_bindings() -> void:
	input_bindings = {}


## Language to use: the stored one when supported, else the system one, else the first.
func resolve_language(system_locale: String, supported: PackedStringArray) -> String:
	if supported.has(language):
		return language
	var short: String = system_locale.substr(0, 2).to_lower()
	if supported.has(short):
		return short
	return supported[0] if not supported.is_empty() else "en"


static func _events(value: Variant) -> Array:
	var result: Array = []
	if value is Array:
		var items: Array = value
		for item: Variant in items:
			if item is InputEvent:
				result.append(item)
	return result


static func _unit(value: Variant, fallback: float) -> float:
	return clampf(_float(value, fallback), 0.0, 1.0)


static func _float(value: Variant, fallback: float) -> float:
	if value is float or value is int:
		var number: float = value
		return number if is_finite(number) else fallback
	return fallback


static func _int(value: Variant, fallback: int) -> int:
	if value is int or value is float:
		var number: float = value
		return int(number)
	return fallback


static func _bool(value: Variant, fallback: bool) -> bool:
	if value is bool:
		var flag: bool = value
		return flag
	return fallback
