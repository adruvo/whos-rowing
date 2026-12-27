extends GdUnitTestSuite
## Voice: the microphone may open only when the player asked for it, and the Steam codec
## adapter survives every answer Steam can give. No real microphone is ever used here.

const OFF: SettingsData.VoiceMode = SettingsData.VoiceMode.OFF
const PUSH: SettingsData.VoiceMode = SettingsData.VoiceMode.PUSH_TO_TALK
const OPEN: SettingsData.VoiceMode = SettingsData.VoiceMode.OPEN


func test_the_microphone_needs_a_setting_and_a_button() -> void:
	assert_bool(VoiceChat.may_record(OFF, true, false, true)).is_false()
	assert_bool(VoiceChat.may_record(PUSH, true, false, false)).is_false()
	assert_bool(VoiceChat.may_record(PUSH, true, false, true)).is_true()
	assert_bool(VoiceChat.may_record(OPEN, true, false, false)).is_true()


func test_automated_runs_never_record() -> void:
	for mode: SettingsData.VoiceMode in [OFF, PUSH, OPEN]:
		assert_bool(VoiceChat.may_record(mode, true, true, true)).is_false()
		assert_bool(VoiceChat.may_record(mode, false, false, true)).is_false()


func test_voice_is_off_by_default() -> void:
	assert_int(SettingsData.new().voice_mode).is_equal(OFF)


func test_no_platform_no_voice() -> void:
	var voice: PlatformVoice = PlatformVoice.new()
	voice.start()
	assert_bool(voice.is_available()).is_false()
	assert_bool(voice.is_recording()).is_false()
	assert_int(voice.read().size()).is_equal(0)
	assert_int(voice.decode(PackedByteArray([1, 2])).size()).is_equal(0)
	voice.stop()


func test_steam_voice_records_between_start_and_stop() -> void:
	var steam: FakeSteam = FakeSteam.new()
	var voice: SteamVoice = SteamVoice.new(steam)
	assert_bool(voice.is_available()).is_true()
	assert_bool(steam.voice_recording).is_false()
	voice.start()
	assert_bool(steam.voice_recording).is_true()
	assert_int(voice.read().size()).is_equal(0)
	steam.voice_ready = PackedByteArray([10, 20, 30])
	assert_array(voice.read()).is_equal(PackedByteArray([10, 20, 30]))
	assert_int(voice.read().size()).is_equal(0)
	voice.stop()
	assert_bool(steam.voice_recording).is_false()
	assert_bool(voice.is_recording()).is_false()


func test_steam_voice_decodes_to_samples() -> void:
	var voice: SteamVoice = SteamVoice.new(FakeSteam.new())
	var samples: PackedFloat32Array = voice.decode(PackedByteArray([1, 2, 3, 4]))
	assert_int(samples.size()).is_equal(4)
	for sample: float in samples:
		assert_float(absf(sample)).is_less_equal(1.0)
	assert_int(voice.decode(PackedByteArray()).size()).is_equal(0)
	assert_int(voice.sample_rate()).is_between(11025, 48000)


func test_broken_answers_give_silence() -> void:
	for answer: Variant in [null, 7, {}, {"result": 1}, {"result": 0}, {"result": 0, "size": 9}]:
		assert_int(SteamVoice._bytes(answer, "buffer").size()).is_equal(0)
	var voice: SteamVoice = SteamVoice.new(null)
	voice.start()
	assert_bool(voice.is_recording()).is_false()
	assert_int(voice.read().size()).is_equal(0)


## A microphone that hears the same thing all the time.
class Parrot:
	extends PlatformVoice
	var opened: int = 0
	var recording: bool = false

	func is_available() -> bool:
		return true

	func start() -> void:
		opened += 0 if recording else 1
		recording = true

	func stop() -> void:
		recording = false

	func is_recording() -> bool:
		return recording

	func read() -> PackedByteArray:
		return PackedByteArray([1])

	func decode(_data: PackedByteArray) -> PackedFloat32Array:
		return PackedFloat32Array([0.1, -0.2])


func test_the_question_opens_the_microphone_only_after_a_yes() -> void:
	var before: SettingsData.VoiceMode = Settings.data.voice_mode
	var asked: bool = Settings.data.voice_asked
	var parrot: Parrot = Parrot.new()
	Settings.data.voice_mode = OFF
	Settings.data.voice_asked = false
	assert_bool(VoiceAsk.is_due()).is_false()
	VoiceAsk.stand_in = parrot
	assert_bool(VoiceAsk.is_due()).is_true()
	var screen: VoiceScreen = VoiceScreen.new()
	add_child(screen)
	var ask: VoiceAsk = screen.find_child("VoiceAsk", true, false)
	for frame: int in 3:
		await get_tree().process_frame
	assert_int(parrot.opened).is_equal(0)
	assert_float(ask.level()).is_equal(0.0)
	var hear: Control = ask.find_child("Hear", true, false)
	assert_bool(hear.visible).is_false()
	ask.cycle.selected.emit(int(PUSH))
	for frame: int in 3:
		await get_tree().process_frame
	assert_int(parrot.opened).is_equal(1)
	assert_float(ask.level()).is_greater(0.3)
	assert_bool(hear.visible).is_true()
	screen.close()
	for frame: int in 3:
		await get_tree().process_frame
	assert_bool(parrot.recording).is_false()
	assert_bool(VoiceAsk.is_due()).is_false()
	assert_int(Settings.data.voice_mode).is_equal(PUSH)
	assert_int(VoiceAsk.tone().data.size()).is_greater(1000)
	VoiceAsk.stand_in = null
	Settings.data.voice_mode = before
	Settings.data.voice_asked = asked
	Settings.save()
