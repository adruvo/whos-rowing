class_name PrankSynth
extends RefCounted
## Who does what to whom, for the ears (Pranks): the yelp of the one, the giggle of the other,
## each in the voice of its rower (Audio.play_pitched), the big horn and the click of the camera.
## Made like RiverSynth: in floating point, then scaled.

const RATE: int = RiverSynth.RATE
## The voice of a rower by slot: how much higher than the first note.
const VOICES: PackedFloat32Array = [0.86, 1.0, 1.17, 1.36]


static func makers() -> Dictionary[StringName, Callable]:
	return {
		&"yelp": yelp.bind(0.42, 0.56),
		&"giggle": giggle.bind(5, 0.46),
		&"airhorn": airhorn.bind(0.62, 0.6),
		&"shutter": shutter.bind(0.26, 0.5),
	}


static func voice_of(slot: int) -> float:
	return VOICES[posmod(slot, VOICES.size())]


## "Ow!": the pitch jumps up and falls, the mouth opens and closes.
static func yelp(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var opening: PackedFloat32Array = _silence(seconds)
	var phase: float = 0.0
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		var rise: float = smoothstep(0.0, 0.18, part)
		var freq: float = lerpf(lerpf(270.0, 540.0, rise), 235.0, smoothstep(0.2, 1.0, part))
		phase = fposmod(phase + freq / float(RATE), 1.0)
		out[frame] = (1.0 - 2.0 * phase) * minf(part * 30.0, 1.0) * pow(1.0 - part, 1.1)
		opening[frame] = sin(PI * pow(part, 0.6))
	return RiverSynth.pack(_mouth(out, opening), peak)


## Somebody who tries not to laugh: short breaths, each a little lower.
static func giggle(times: int, peak: float) -> AudioStreamWAV:
	var each: float = 0.115
	var out: PackedFloat32Array = _silence(each * float(times) + 0.08)
	var opening: PackedFloat32Array = _silence(each * float(times) + 0.08)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 95
	var phase: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var turn: int = mini(int(time / each), times - 1)
		var part: float = (time - each * float(turn)) / each
		var freq: float = (470.0 - 26.0 * float(turn)) * (1.0 - 0.16 * minf(part, 1.0))
		phase = fposmod(phase + freq / float(RATE), 1.0)
		var breath: float = rng.randf_range(-0.35, 0.35)
		var loud: float = minf(part * 14.0, 1.0) * clampf((0.72 - part) * 4.0, 0.0, 1.0)
		out[frame] = (1.0 - 2.0 * phase + breath) * loud
		opening[frame] = 0.35
	return RiverSynth.pack(_mouth(out, opening), peak)


## A horn out of all proportion: three reeds that are not quite in tune.
static func airhorn(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var reeds: PackedFloat32Array = [311.0, 392.0, 466.0]
	var phases: PackedFloat32Array = [0.0, 0.4, 0.7]
	var low: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var part: float = time / seconds
		var value: float = 0.0
		for reed: int in reeds.size():
			var scoop: float = 1.0 - 0.12 * exp(-time * 26.0)
			phases[reed] = fposmod(phases[reed] + reeds[reed] * scoop / float(RATE), 1.0)
			value += tanh((1.0 - 2.0 * phases[reed]) * 2.2)
		low += (value - low) * 0.42
		out[frame] = low * minf(time * 60.0, 1.0) * minf((1.0 - part) * 7.0, 1.0)
	return RiverSynth.pack(out, peak)


## Open and shut, and the little motor that takes the film on.
static func shutter(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 96
	var held: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		held += (rng.randf_range(-1.0, 1.0) - held) * 0.62
		var clicks: float = exp(-time * 240.0)
		if time > 0.055:
			clicks += 0.8 * exp(-(time - 0.055) * 190.0)
		var motor: float = 0.0
		if time > 0.09:
			motor = 0.16 * (0.5 + 0.5 * signf(sin(TAU * 58.0 * time)))
			motor *= minf((seconds - time) * 14.0, 1.0)
		out[frame] = held * (clicks + motor)
	return RiverSynth.pack(out, peak)


static func _silence(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(maxi(int(seconds * float(RATE)), 1))
	return out


## Two resonances of a throat that move with the mouth: 0 is "oo", 1 is "ah".
static func _mouth(source: PackedFloat32Array, opening: PackedFloat32Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(source.size())
	for formant: int in 2:
		var shut: float = 420.0 if formant == 0 else 1050.0
		var open: float = 880.0 if formant == 0 else 1500.0
		var last: float = 0.0
		var before: float = 0.0
		var narrow: float = 0.965
		for frame: int in source.size():
			var turn: float = TAU * lerpf(shut, open, opening[frame]) / float(RATE)
			var value: float = source[frame] + 2.0 * narrow * cos(turn) * last
			value -= narrow * narrow * before
			before = last
			last = value
			out[frame] += value * (1.0 if formant == 0 else 0.6)
	return out
