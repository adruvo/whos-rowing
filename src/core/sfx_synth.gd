class_name SfxSynth
extends RefCounted
## Tiny procedural sounds so the template has audio feedback with zero asset files.
## Replace the entries in Audio with real streams per game.

const MIX_RATE: int = 44100


## One enveloped tone that can glide from freq_start to freq_end. 16 bit mono.
static func tone(
	freq_start: float,
	freq_end: float,
	duration: float,
	volume: float = 0.4,
	noise_mix: float = 0.0,
	seed_value: int = 7
) -> AudioStreamWAV:
	var frames: int = maxi(int(duration * float(MIX_RATE)), 1)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(frames * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase: float = 0.0
	var attack: float = minf(0.004 * float(MIX_RATE), float(frames) * 0.2)
	for frame: int in frames:
		var progress: float = float(frame) / float(frames)
		var freq: float = lerpf(freq_start, freq_end, progress)
		phase += TAU * freq / float(MIX_RATE)
		var envelope: float = minf(float(frame) / maxf(attack, 1.0), 1.0) * pow(1.0 - progress, 2.2)
		var value: float = sin(phase) * (1.0 - noise_mix) + rng.randf_range(-1.0, 1.0) * noise_mix
		var sample: int = int(clampf(value * envelope * volume, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(frame * 2, sample)
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	return stream


static func hover() -> AudioStreamWAV:
	return tone(880.0, 990.0, 0.035, 0.16)


static func click() -> AudioStreamWAV:
	return tone(660.0, 440.0, 0.07, 0.32)


static func confirm() -> AudioStreamWAV:
	return tone(520.0, 1040.0, 0.14, 0.3)


static func back() -> AudioStreamWAV:
	return tone(440.0, 260.0, 0.11, 0.3)


static func pickup() -> AudioStreamWAV:
	return tone(780.0, 1560.0, 0.16, 0.34)


static func error() -> AudioStreamWAV:
	return tone(180.0, 120.0, 0.18, 0.34, 0.25)


## Filtered noise that fades out: splashes, strokes, whooshes. tone 0..1 is the brightness
## at the start and at the end.
static func noise_burst(
	duration: float, volume: float, tone_start: float, tone_end: float, seed_value: int = 3
) -> AudioStreamWAV:
	var frames: int = maxi(int(duration * float(MIX_RATE)), 1)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(frames * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var held: float = 0.0
	for frame: int in frames:
		var progress: float = float(frame) / float(frames)
		var open: float = lerpf(tone_start, tone_end, progress)
		held += (rng.randf_range(-1.0, 1.0) - held) * open
		var envelope: float = minf(progress * 40.0, 1.0) * pow(1.0 - progress, 1.8)
		bytes.encode_s16(
			frame * 2, int(clampf(held * envelope * volume * 2.2, -1.0, 1.0) * 32767.0)
		)
	return _stream(bytes, MIX_RATE, false)


## Plucked notes in a row. notes are MIDI numbers, 0 is a rest. buzz adds a brassy edge.
static func melody(
	notes: PackedInt32Array,
	step: float,
	volume: float,
	buzz: float = 0.0,
	rate: int = 22050,
	loop: bool = false
) -> AudioStreamWAV:
	var per_note: int = int(step * float(rate))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(per_note * notes.size() * 2)
	for index: int in notes.size():
		if notes[index] <= 0:
			continue
		var freq: float = 440.0 * pow(2.0, float(notes[index] - 69) / 12.0)
		var turn: float = TAU * freq / float(rate)
		for frame: int in per_note:
			var progress: float = float(frame) / float(per_note)
			var envelope: float = minf(progress * 30.0, 1.0) * pow(1.0 - progress, 1.6)
			var phase: float = turn * float(frame)
			var value: float = sin(phase) + buzz * signf(sin(phase)) * 0.5 + sin(phase * 2.0) * 0.25
			bytes.encode_s16(
				(index * per_note + frame) * 2,
				int(clampf(value * envelope * volume, -1.0, 1.0) * 32767.0)
			)
	return _stream(bytes, rate, loop)


## Tones and tunes of the game by name. Water, wood and ducks are in RiverSynth.
static func game_sounds() -> Dictionary[StringName, AudioStream]:
	var made: Dictionary[StringName, AudioStream] = {}
	var makers: Dictionary[StringName, Callable] = game_makers()
	for sound: StringName in makers:
		made[sound] = makers[sound].call()
	return made


## The same, not made yet: a few milliseconds each, any thread may call them.
static func game_makers() -> Dictionary[StringName, Callable]:
	return {
		&"crack": noise_burst.bind(0.12, 0.5, 0.9, 0.4, 9),
		&"crab": tone.bind(300.0, 140.0, 0.22, 0.3, 0.35),
		&"honk": melody.bind([63, 63, 0, 63], 0.11, 0.42, 1.2),
		&"shout": melody.bind([72, 76], 0.06, 0.22, 0.4),
		&"sync": melody.bind([79, 84], 0.06, 0.22),
		# Whistles of the quick calls: left falls, right rises, stop is one long note.
		&"call_left": melody.bind([84, 79], 0.09, 0.26, 0.1),
		&"call_right": melody.bind([79, 84], 0.09, 0.26, 0.1),
		&"call_row": melody.bind([76, 0, 76], 0.07, 0.28, 0.2),
		&"call_stop": melody.bind([72], 0.3, 0.32, 0.35),
		&"call_bail": melody.bind([81, 77, 81, 77], 0.055, 0.24, 0.15),
		&"call_look": melody.bind([76, 81, 88], 0.07, 0.24),
		&"call_nice": melody.bind([79, 83, 86, 91], 0.06, 0.24),
		&"call_oops": melody.bind([74, 70, 65], 0.1, 0.24, 0.1),
		&"scoop": noise_burst.bind(0.26, 0.4, 0.25, 0.5, 21),
		&"bleat": melody.bind([65, 64, 65, 64, 63], 0.05, 0.3, 1.1),
		&"fizz": noise_burst.bind(0.9, 0.4, 0.95, 0.5, 22),
		&"wisp": melody.bind([83, 90, 95, 102], 0.13, 0.14),
		# A floe door ahead starts to open.
		&"bell": melody.bind([96, 103], 0.16, 0.16),
		&"relief": melody.bind([72, 79], 0.1, 0.24),
		&"coin": melody.bind([88, 93], 0.06, 0.26),
		&"grab": tone.bind(420.0, 640.0, 0.07, 0.25),
		&"place": tone.bind(220.0, 110.0, 0.1, 0.45, 0.2),
		&"deny": tone.bind(190.0, 150.0, 0.12, 0.25, 0.2),
		&"whoosh": noise_burst.bind(1.0, 0.5, 0.05, 0.5, 10),
		# Water that shoots through a gap: a rock was missed by a hand.
		&"swish": noise_burst.bind(0.38, 0.42, 0.3, 0.7, 31),
		&"fanfare": melody.bind([72, 76, 79, 84, 0, 79, 84], 0.11, 0.3, 0.3),
		&"sad": melody.bind([67, 63, 60, 55], 0.2, 0.3, 0.5),
	}


static func _stream(bytes: PackedByteArray, rate: int, loop: bool) -> AudioStreamWAV:
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = bytes.size() / 2 - 1
	return stream
