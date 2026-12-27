class_name VoiceAsk
extends VBoxContainer
## The question whether a player wants to talk with the crew, in plain words: no, while a key is
## held, or an open microphone. With a tone to hear the others by and a bar that shows the own
## voice. The microphone stays shut until the answer is a yes, and it closes with this screen.

const MODES: PackedStringArray = ["VOICE_ASK_NO", "SETTINGS_VOICE_PUSH", "SETTINGS_VOICE_OPEN"]
const TEXTS: PackedStringArray = ["VOICE_ASK_NO_TEXT", "VOICE_ASK_PUSH_TEXT", "VOICE_ASK_OPEN_TEXT"]
const FALL: float = 1.6
## A voice at the microphone fills the bar.
const LOUD: float = 3.0
const TONE_NOTES: PackedFloat32Array = [392.0, 494.0, 587.0]
const NOTE_SECONDS: float = 0.24

## Put here by a test or a tool that has no platform.
static var stand_in: PlatformVoice

var cycle: OptionCycle = OptionCycle.new()
var _voice: PlatformVoice
var _bar: ProgressBar = ProgressBar.new()
var _text: Label = Label.new()
var _hear: HBoxContainer = HBoxContainer.new()
var _tone: AudioStreamPlayer = AudioStreamPlayer.new()
var _level: float = 0.0


static func platform() -> PlatformVoice:
	return stand_in if stand_in != null else Platform.backend.voice()


## True when there is something to ask and nobody has asked yet.
static func is_due() -> bool:
	return platform().is_available() and not Settings.data.voice_asked


func _ready() -> void:
	name = "VoiceAsk"
	_voice = platform()
	add_theme_constant_override("separation", 10)
	var row: HBoxContainer = HBoxContainer.new()
	add_child(row)
	var title: Label = Label.new()
	title.text = "VOICE_ASK"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	cycle.name = "VoiceMode"
	cycle.set_options(MODES, int(Settings.data.voice_mode))
	cycle.selected.connect(_on_mode)
	row.add_child(cycle)
	_text.theme_type_variation = &"DimLabel"
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_text)
	_hear.name = "Hear"
	_hear.add_theme_constant_override("separation", 18)
	add_child(_hear)
	var test: Button = Button.new()
	test.name = "Tone"
	test.text = "VOICE_ASK_TONE"
	test.pressed.connect(_on_tone)
	_hear.add_child(test)
	var mine: Label = Label.new()
	mine.text = "VOICE_ASK_LEVEL"
	mine.theme_type_variation = &"DimLabel"
	_hear.add_child(mine)
	_bar.name = "Level"
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(0.0, 18.0)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hear.add_child(_bar)
	_tone.bus = &"Voice"
	add_child(_tone)
	_show()


func _process(delta: float) -> void:
	_level = maxf(_level - FALL * delta, 0.0)
	if is_open():
		_voice.start()
		for sample: float in _voice.decode(_voice.read()):
			_level = maxf(_level, minf(absf(sample) * LOUD, 1.0))
	else:
		_voice.stop()
	_bar.value = _level


func _exit_tree() -> void:
	if _voice != null:
		_voice.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show()


## True while the microphone listens for the bar: only after a yes.
func is_open() -> bool:
	if DevTools.is_automated() and stand_in == null:
		return false
	return _voice.is_available() and Settings.data.voice_mode != SettingsData.VoiceMode.OFF


func level() -> float:
	return _level


func _on_mode(index: int) -> void:
	Settings.set_voice_mode(index as SettingsData.VoiceMode)
	_show()


func _show() -> void:
	var mode: int = Settings.data.voice_mode
	var key: String = InputHints.glyph(&"talk")
	_text.text = tr(TEXTS[mode]).format({"key": key})
	_hear.visible = mode != SettingsData.VoiceMode.OFF


func _on_tone() -> void:
	if _tone.stream == null:
		_tone.stream = VoiceAsk.tone()
	_tone.play()


## Three soft notes, as loud as somebody of the crew.
static func tone() -> AudioStreamWAV:
	var samples: PackedFloat32Array = PackedFloat32Array()
	var each: int = roundi(NOTE_SECONDS * float(RiverSynth.RATE))
	for note: float in TONE_NOTES:
		for index: int in each:
			var part: float = float(index) / float(each)
			var time: float = float(index) / float(RiverSynth.RATE)
			samples.append(sin(TAU * note * time) * sin(PI * part))
	return RiverSynth.pack(samples, 0.5)
