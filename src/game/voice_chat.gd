class_name VoiceChat
extends Node
## Voice of the crew from where they sit in the boat. Off until the player turns it on in
## the settings; then the microphone is open only while the talk button is held, unless
## the player chose the open microphone. Pieces of voice are sent on and played at once,
## never written anywhere. Automated runs never open the microphone.

## The platform hands out the end of a sentence a little after the button is let go.
const TAIL_MSEC: int = 600
const BUFFER_SECONDS: float = 0.6
const SPEAKING_MSEC: int = 250
## Somebody in the water sounds far away and dull.
const DRY_CUTOFF: float = 20500.0
const WET_CUTOFF: float = 900.0

var _net: NetSession
var _platform: PlatformVoice
var _speakers: Dictionary[int, AudioStreamPlayer3D] = {}
var _heard: Dictionary[int, int] = {}
var _read_until: int = 0


## Whether the microphone may be open right now.
static func may_record(
	mode: SettingsData.VoiceMode, available: bool, automated: bool, talking: bool
) -> bool:
	if not available or automated:
		return false
	match mode:
		SettingsData.VoiceMode.PUSH_TO_TALK:
			return talking
		SettingsData.VoiceMode.OPEN:
			return true
	return false


func setup(net: NetSession, platform: PlatformVoice) -> void:
	_net = net
	_platform = platform
	_net.voice_received.connect(_on_voice)


func is_recording() -> bool:
	return _platform != null and _platform.is_recording()


func is_speaking(slot: int) -> bool:
	return Time.get_ticks_msec() - _heard.get(slot, -SPEAKING_MSEC) < SPEAKING_MSEC


func _process(_delta: float) -> void:
	if _platform == null:
		return
	var wanted: bool = may_record(
		Settings.data.voice_mode,
		_platform.is_available() and _net.player_count() > 1,
		DevTools.is_automated(),
		Input.is_action_pressed(&"talk")
	)
	var now: int = Time.get_ticks_msec()
	if wanted:
		_platform.start()
		_read_until = now + TAIL_MSEC
	else:
		_platform.stop()
	if now < _read_until:
		_net.send_voice(_platform.read())


func _exit_tree() -> void:
	if _platform != null:
		_platform.stop()


## Puts the speakers where the crew members are.
func place(world: WorldView, snapshot: LegSnapshot) -> void:
	for slot: int in _speakers:
		if slot >= snapshot.player_state.size():
			continue
		var swims: bool = snapshot.player_state[slot] == CrewMember.State.SWIMMING
		var speaker: AudioStreamPlayer3D = _speakers[slot]
		speaker.position = world.sim_to_world(snapshot.player_world(slot), 1.4)
		speaker.attenuation_filter_cutoff_hz = WET_CUTOFF if swims else DRY_CUTOFF
		speaker.attenuation_filter_db = -30.0 if swims else 0.0


func _on_voice(slot: int, data: PackedByteArray) -> void:
	if Settings.data.voice_mode == SettingsData.VoiceMode.OFF or GameSession.is_muted(slot):
		return
	if slot == _net.my_slot:
		return
	var samples: PackedFloat32Array = _platform.decode(data)
	if samples.is_empty():
		return
	_heard[slot] = Time.get_ticks_msec()
	var playback: AudioStreamGeneratorPlayback = _playback(slot)
	if playback == null:
		return
	var frames: PackedVector2Array = PackedVector2Array()
	frames.resize(mini(samples.size(), playback.get_frames_available()))
	for index: int in frames.size():
		frames[index] = Vector2.ONE * samples[index]
	playback.push_buffer(frames)


func _playback(slot: int) -> AudioStreamGeneratorPlayback:
	if not _speakers.has(slot):
		var speaker: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		var stream: AudioStreamGenerator = AudioStreamGenerator.new()
		stream.mix_rate = float(_platform.sample_rate())
		stream.buffer_length = BUFFER_SECONDS
		speaker.stream = stream
		speaker.bus = &"Voice"
		speaker.unit_size = 16.0
		speaker.max_db = 3.0
		add_child(speaker)
		_speakers[slot] = speaker
	if not _speakers[slot].playing:
		_speakers[slot].play()
	return _speakers[slot].get_stream_playback() as AudioStreamGeneratorPlayback
