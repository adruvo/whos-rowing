class_name WonderSynth
extends RefCounted
## The voices of the wonders of the legs (LegWonder): a bell, a horn, a duck as big as a house,
## snoring, singing, thunder of fireworks. Made like RiverSynth: in floating point, then scaled.

const RATE: int = RiverSynth.RATE


static func makers() -> Dictionary[StringName, Callable]:
	return {
		&"church": bell.bind(3.2, 0.5),
		&"horn": horn.bind(1.9, 0.5),
		&"quack_giant": RiverSynth.quack.bind(0.42, 0.62, 1),
		&"laugh": laugh.bind(5, 0.5),
		&"chain": rattle.bind(0.75, 34.0, 1900.0, 0.4, 81),
		&"wail": glide.bind(Vector3(420.0, 640.0, 330.0), 1.6, 5.5, 0.26),
		&"stone": rattle.bind(1.1, 26.0, 210.0, 0.5, 82),
		&"cart": rattle.bind(2.8, 15.0, 760.0, 0.5, 83),
		&"snore": snore.bind(2.0, 0.46),
		&"clack": rattle.bind(0.16, 30.0, 980.0, 0.42, 84),
		&"choir": choir.bind(3.8, 0.36),
		&"whale": glide.bind(Vector3(110.0, 300.0, 150.0), 2.6, 3.0, 0.46),
		&"burner": gust.bind(1.3, 0.34),
		&"firework": firework.bind(1.5, 0.6),
		&"monster": glide.bind(Vector3(62.0, 96.0, 44.0), 2.4, 11.0, 0.6),
	}


## A church bell: partials that are not in tune, the low ones ring on.
static func bell(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var partials: PackedFloat32Array = [0.5, 1.0, 1.19, 1.5, 2.0, 2.74, 3.76]
	var loud: PackedFloat32Array = [0.5, 1.0, 0.6, 0.35, 0.5, 0.3, 0.2]
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var value: float = 0.0
		for partial: int in partials.size():
			var ring: float = sin(TAU * 294.0 * partials[partial] * time)
			value += ring * loud[partial] * exp(-time * (0.8 + 1.1 * partials[partial]))
		out[frame] = value * minf(time * 900.0, 1.0)
	return RiverSynth.pack(out, peak)


## A steam whistle or a fog horn: a chord with breath in it.
static func horn(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 91
	var tones: PackedFloat32Array = [233.0, 294.0, 349.0]
	var air: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var part: float = time / seconds
		var value: float = 0.0
		for tone: float in tones:
			var wave: float = sin(TAU * tone * time * (1.0 - 0.04 * exp(-time * 14.0)))
			value += wave + 0.3 * wave * wave * wave
		air += (rng.randf_range(-1.0, 1.0) - air) * 0.3
		out[frame] = (value + air * 0.7) * minf(time * 14.0, 1.0) * minf((1.0 - part) * 5.0, 1.0)
	return RiverSynth.pack(out, peak)


## Ho, ho, ho out of something hollow.
static func laugh(times: int, peak: float) -> AudioStreamWAV:
	var each: float = 0.3
	var out: PackedFloat32Array = _silence(each * float(times) + 0.2)
	var phase: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var turn: int = mini(int(time / each), times - 1)
		var part: float = (time - each * float(turn)) / each
		var freq: float = (150.0 - 9.0 * float(turn)) * (1.0 - 0.22 * minf(part, 1.0))
		phase += freq / float(RATE)
		var buzz: float = 1.0 - 2.0 * fposmod(phase, 1.0)
		out[frame] = buzz * minf(part * 18.0, 1.0) * clampf((0.8 - part) * 3.0, 0.0, 1.0) * 0.1
	return RiverSynth.pack(_throat(out, 460.0, 880.0), peak)


## Many knocks in a row that ring at one pitch: a chain, wheels on a rail, stone on stone.
static func rattle(
	seconds: float, speed: float, freq: float, peak: float, seed_value: int
) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var clock: float = 0.9
	var noise: float = 0.0
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		clock += speed / float(RATE)
		noise *= 0.993
		if clock >= 1.0:
			clock -= rng.randf_range(0.8, 1.2)
			noise = rng.randf_range(0.5, 1.0)
			out[frame] += noise
		out[frame] += rng.randf_range(-1.0, 1.0) * noise * 0.16
		out[frame] *= minf(part * 9.0 + 0.3, 1.0) * minf((1.0 - part) * 3.0, 1.0)
	return RiverSynth.pack(_throat(out, freq, freq * 2.3), peak)


## One voice that slides from the first pitch over the second to the third and trembles.
static func glide(pitch: Vector3, seconds: float, tremble: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var phase: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var part: float = time / seconds
		var freq: float = lerpf(pitch.x, pitch.y, smoothstep(0.0, 0.5, part))
		freq = lerpf(freq, pitch.z, smoothstep(0.5, 1.0, part))
		phase += TAU * freq * (1.0 + 0.025 * sin(TAU * tremble * time)) / float(RATE)
		var tone: float = sin(phase) + 0.45 * sin(phase * 2.0) + 0.22 * sin(phase * 3.0)
		out[frame] = tone * sin(minf(part * 1.02, 1.0) * PI)
	return RiverSynth.pack(out, peak)


## In through the nose, out with a whistle.
static func snore(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var phase: float = 0.0
	var tone: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var part: float = time / seconds
		if part < 0.55:
			phase += (34.0 + 22.0 * part) / float(RATE)
			var buzz: float = 1.0 - 2.0 * fposmod(phase, 1.0)
			out[frame] = buzz * sin(part / 0.55 * PI) * 0.16
		else:
			var rest: float = (part - 0.55) / 0.45
			tone += TAU * lerpf(900.0, 420.0, rest) / float(RATE)
			out[frame] = sin(tone) * sin(rest * PI) * 0.03
	return RiverSynth.pack(_throat(out, 240.0, 610.0), peak)


## Little voices, four parts, one short tune.
static func choir(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var tune: PackedFloat32Array = [0.0, 4.0, 7.0, 12.0, 11.0, 7.0, 9.0, 7.0]
	var parts: PackedFloat32Array = [0.0, -5.0, -12.0, 7.0]
	var beat: float = seconds / float(tune.size())
	var phases: PackedFloat32Array = [0.0, 0.2, 0.5, 0.7]
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var note: int = mini(int(time / beat), tune.size() - 1)
		var part: float = time / beat - float(note)
		var value: float = 0.0
		for voice: int in parts.size():
			var freq: float = 392.0 * pow(2.0, (tune[note] + parts[voice]) / 12.0)
			freq *= 1.0 + 0.012 * sin(TAU * 5.6 * time + float(voice))
			phases[voice] = fposmod(phases[voice] + freq / float(RATE), 1.0)
			value += absf(phases[voice] * 4.0 - 2.0) - 1.0
		out[frame] = value * minf(part * 14.0, 1.0) * clampf((0.96 - part) * 5.0, 0.0, 1.0)
	return RiverSynth.pack(out, peak)


## The burner of a balloon.
static func gust(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 92
	var low: float = 0.0
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.16
		out[frame] = low * minf(part * 7.0, 1.0) * pow(1.0 - part, 0.7)
	return RiverSynth.pack(out, peak)


## A thump high up and the crackle after it.
static func firework(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 93
	var phase: float = 0.0
	var body: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		phase += TAU * (62.0 + 80.0 * exp(-time * 20.0)) / float(RATE)
		var noise: float = rng.randf_range(-1.0, 1.0)
		body += (noise - body) * 0.12
		var value: float = (sin(phase) + body * 2.2) * exp(-time * 7.0)
		if time > 0.25 and rng.randf() < 0.006:
			value += noise * 1.2 * exp(-(time - 0.25) * 2.6)
		out[frame] = value * minf(time * 700.0, 1.0)
	return RiverSynth.pack(out, peak)


static func _silence(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * float(RATE)))
	return out


## Lets two bands ring, like a mouth or a hollow thing.
static func _throat(samples: PackedFloat32Array, low: float, high: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = samples.duplicate()
	for band: int in 2:
		var freq: float = low if band == 0 else high
		var hold: float = 0.972 if band == 0 else 0.955
		var turn: float = 2.0 * hold * cos(TAU * freq / float(RATE))
		var last: float = 0.0
		var older: float = 0.0
		for frame: int in samples.size():
			var value: float = samples[frame] + turn * last - hold * hold * older
			older = last
			last = value
			out[frame] += value * (1.0 if band == 0 else 0.6)
	return out
