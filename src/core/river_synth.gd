class_name RiverSynth
extends RefCounted
## The sounds of the river, made from noise, resonators and a few sine waves: the water
## bed, dipping blades, creaking wood, splashes in four sizes, ducks and the crew. Every
## sound is mixed in floating point and then scaled to a fixed peak, so nothing clips.

const RATE: int = 22050
const PEAK: float = 0.86
## Loops blend their end into their start over this many seconds.
const SEAM: float = 0.4


## Everything the game plays on the river, by name.
static func sounds() -> Dictionary[StringName, AudioStreamWAV]:
	var made: Dictionary[StringName, AudioStreamWAV] = {}
	var list: Dictionary[StringName, Callable] = makers()
	for sound: StringName in list:
		made[sound] = list[sound].call()
	return made


## The same, not made yet: any thread may call them.
static func makers() -> Dictionary[StringName, Callable]:
	return {
		&"dip": dip.bind(1.0, 0.5, 11),
		&"dip_back": dip.bind(0.72, 0.46, 12),
		&"bite": bite.bind(0.86),
		&"creak_a": creak.bind(1.0, 0.3, 21),
		&"creak_b": creak.bind(1.3, 0.26, 22),
		&"thunk": thunk.bind(1.0, 0.34, 0.7),
		&"thunk_big": thunk.bind(0.62, 0.6, 0.86),
		&"splash_small": splash.bind(0.3, 0.34, 4, 31),
		&"splash_mid": splash.bind(0.55, 0.55, 7, 32),
		&"splash_big": splash.bind(0.85, 0.72, 10, 33),
		&"splash_huge": splash.bind(1.5, PEAK, 18, 34),
		&"quack": quack.bind(1.0, 0.2, 2),
		&"quack_short": quack.bind(1.18, 0.13, 1),
		&"quack_sleepy": quack.bind(0.7, 0.42, 1),
		&"scream": crowd.bind(470.0, 300.0, 1.0, 0.5),
		&"hooray": crowd.bind(330.0, 520.0, 0.6, 0.46),
		&"gulp": gulp.bind(0.4),
		&"gasp": gasp.bind(0.62, 0.34),
		&"plunge": plunge.bind(0.78, 0.5),
		&"boom": boom.bind(1.3, PEAK),
		&"boing": boing.bind(1.0, 0.42),
		&"boing_low": boing.bind(0.62, 0.5),
		&"glug": glug.bind(0.55, 0.32, 61),
		&"plop": plop.bind(1.0, 0.46),
		&"moo": call_of.bind(Vector3(118.0, 158.0, 104.0), 1.05, 0.5, Vector2(330.0, 720.0)),
		&"growl": call_of.bind(Vector3(92.0, 118.0, 70.0), 0.6, 0.44, Vector2(420.0, 900.0)),
		&"goose": honks.bind(2, 0.46),
		&"croak": croak.bind(0.26, 0.34),
		&"peep": peep.bind(3, 0.34),
		&"gull": peep.bind(4, 0.4, 1500.0, 0.17),
	}


## The steady bed of the river. wild 0 is a lazy creek, 1 is white water.
static func river_bed(wild: float, seconds: float = 3.0) -> AudioStreamWAV:
	var frames: int = int(seconds * float(RATE))
	var seam: int = int(SEAM * float(RATE))
	var raw: PackedFloat32Array = PackedFloat32Array()
	raw.resize(frames + seam)
	var rng: RandomNumberGenerator = _rng(41 + roundi(wild * 10.0))
	var low: float = 0.0
	var mid: float = 0.0
	var slow: float = 0.0
	var open: float = lerpf(0.05, 0.3, wild)
	for frame: int in raw.size():
		var noise: float = rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.035
		mid += (noise - mid) * open
		slow += (noise - slow) * 0.0006
		# The band between two filters is the hiss, the slow one makes it surge.
		var swell: float = 1.0 + slow * 14.0
		raw[frame] = low * lerpf(1.4, 1.0, wild) + (mid - low) * lerpf(0.5, 1.1, wild) * swell
	if wild < 0.5:
		_add_gurgles(raw, rng, frames)
	var looped: PackedFloat32Array = raw.slice(0, frames)
	for frame: int in seam:
		var part: float = float(frame) / float(seam)
		looped[frame] = raw[frame] * sqrt(part) + raw[frames + frame] * sqrt(1.0 - part)
	return pack(looped, lerpf(0.4, 0.62, wild), true)


## A blade going into the water: a hollow bloop with a wash of noise after it.
static func dip(pitch: float, peak: float, seed_value: int) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(0.34)
	var rng: RandomNumberGenerator = _rng(seed_value)
	var phase: float = 0.0
	var wash: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var glide: float = 190.0 + 330.0 * exp(-time * 26.0) + 260.0 * time
		phase += TAU * glide * pitch / float(RATE)
		wash += (rng.randf_range(-1.0, 1.0) - wash) * lerpf(0.34, 0.06, minf(time * 4.0, 1.0))
		var bloop: float = sin(phase) * exp(-time * 15.0)
		out[frame] = bloop * 0.75 + wash * 1.7 * minf(time * 60.0, 1.0) * exp(-time * 11.0)
	return pack(out, peak)


## The first moment of a stroke: the shaft knocks into its lock and the blade slaps the water.
## All of it is over in a tenth of a second, and it starts at full strength. The two wooden tones on
## top (a claves of the boat) are where neither the river nor the music has much, and small speakers
## can play them: the player has to hear every own stroke in the loudest rapids.
static func bite(peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(0.13)
	var rng: RandomNumberGenerator = _rng(13)
	var slap: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		slap += (rng.randf_range(-1.0, 1.0) - slap) * 0.4
		var knock: float = sin(TAU * (96.0 + 130.0 * exp(-time * 60.0)) * time) * exp(-time * 34.0)
		knock += 0.4 * sin(TAU * 412.0 * time) * exp(-time * 70.0)
		var tock: float = sin(TAU * 1760.0 * time) + 0.6 * sin(TAU * 2640.0 * time)
		out[frame] = 0.72 * knock + slap * 0.8 * exp(-time * 42.0) + tock * 0.5 * exp(-time * 62.0)
	return pack(out, peak)


## Dry wood under load: a quick row of tiny clicks that rings in a narrow band.
static func creak(pitch: float, peak: float, seed_value: int) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(0.2)
	var rng: RandomNumberGenerator = _rng(seed_value)
	var clock: float = 0.0
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		clock += lerpf(70.0, 150.0, part * part) * pitch / float(RATE)
		if clock >= 1.0:
			clock -= 1.0 + rng.randf_range(-0.12, 0.12)
			out[frame] = 1.0 * sin(part * PI)
	var body: PackedFloat32Array = _ring(out, 820.0 * pitch, 0.985)
	var edge: PackedFloat32Array = _ring(out, 1730.0 * pitch, 0.975)
	for frame: int in out.size():
		out[frame] = body[frame] + edge[frame] * 0.6
	return pack(out, peak)


## The hull against a rock: uneven partials of a thick board plus the knock itself.
static func thunk(pitch: float, seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = _rng(51)
	var partials: PackedFloat32Array = [128.0, 297.0, 544.0, 861.0]
	var decays: PackedFloat32Array = [11.0, 19.0, 30.0, 46.0]
	var loud: PackedFloat32Array = [1.0, 0.62, 0.4, 0.22]
	var knock: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var value: float = 0.0
		for partial: int in partials.size():
			var ring: float = sin(TAU * partials[partial] * pitch * time)
			value += ring * loud[partial] * exp(-time * decays[partial] * pitch)
		knock += (rng.randf_range(-1.0, 1.0) - knock) * 0.45
		out[frame] = value + knock * 1.3 * exp(-time * 85.0)
	return pack(out, peak)


## A cartoon spring: a tone that wobbles fast around a falling pitch and dies away. Plays
## when the boat bounces off something, so a knock is funny instead of only loud.
static func boing(pitch: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(0.5)
	var phase: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var wobble: float = 1.0 + 0.22 * sin(TAU * 17.0 * time) * exp(-time * 3.0)
		var freq: float = (230.0 + 260.0 * exp(-time * 9.0)) * pitch * wobble
		phase += TAU * freq / float(RATE)
		var tone: float = sin(phase) + 0.3 * sin(phase * 2.0)
		out[frame] = tone * minf(time * 400.0, 1.0) * exp(-time * 6.0)
	return pack(out, peak)


## Somebody under water: a row of bubbles that rise in pitch, a little faster each time.
static func glug(seconds: float, peak: float, seed_value: int) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = _rng(seed_value)
	var start: float = 0.02
	var freq: float = 260.0
	while start < seconds - 0.08:
		_add_bubble(out, start, freq, rng.randf_range(0.5, 0.8))
		start += rng.randf_range(0.06, 0.11)
		freq *= rng.randf_range(1.08, 1.2)
	return pack(out, peak)


## A crate dropping into the water: a short, round bloop that falls in pitch.
static func plop(pitch: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(0.22)
	var phase: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		phase += TAU * (520.0 * exp(-time * 14.0) + 150.0) * pitch / float(RATE)
		out[frame] = sin(phase) * minf(time * 300.0, 1.0) * exp(-time * 16.0)
	return pack(out, peak)


## Water thrown up and falling back, with bubbles that rise in pitch at the end.
static func splash(seconds: float, peak: float, bubbles: int, seed_value: int) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = _rng(seed_value)
	var bright: float = 0.0
	var body: float = 0.0
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		var noise: float = rng.randf_range(-1.0, 1.0)
		bright += (noise - bright) * lerpf(0.62, 0.1, part)
		body += (noise - body) * 0.05
		var slap: float = exp(-part * 11.0)
		var rain: float = 0.45 * pow(1.0 - part, 2.0) * minf(part * 9.0, 1.0)
		out[frame] = bright * (slap + rain) + body * 3.0 * slap * seconds
	for bubble: int in bubbles:
		var start: float = rng.randf_range(0.12, 0.72) * seconds
		_add_bubble(out, start, rng.randf_range(380.0, 1300.0), rng.randf_range(0.08, 0.2))
	return pack(out, peak)


## A duck: a buzzing reed through two throat resonances.
static func quack(pitch: float, seconds: float, times: int) -> AudioStreamWAV:
	var gap: float = 0.05
	var out: PackedFloat32Array = _silence((seconds + gap) * float(times))
	var phase: float = 0.0
	for frame: int in out.size():
		var time: float = fmod(float(frame) / float(RATE), seconds + gap)
		if time > seconds:
			continue
		var part: float = time / seconds
		phase += lerpf(255.0, 165.0, part) * pitch / float(RATE)
		var reed: float = 1.0 - 2.0 * fposmod(phase, 1.0)
		out[frame] = reed * minf(part * 14.0, 1.0) * pow(1.0 - part, 0.7) * 0.1
	var throat: PackedFloat32Array = _ring(out, 1080.0 * sqrt(pitch), 0.965)
	var nose: PackedFloat32Array = _ring(out, 2250.0 * sqrt(pitch), 0.955)
	for frame: int in out.size():
		out[frame] = throat[frame] + nose[frame] * 0.8
	return pack(out, 0.42)


## A big animal: a buzz that rises, holds and falls (pitch at the start, middle and end) through
## the two resonances of a wide throat.
static func call_of(pitch: Vector3, seconds: float, peak: float, throat: Vector2) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var phase: float = 0.0
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		var freq: float = lerpf(pitch.x, pitch.y, smoothstep(0.0, 0.4, part))
		freq = lerpf(freq, pitch.z, smoothstep(0.55, 1.0, part))
		phase += freq * (1.0 + 0.012 * sin(part * seconds * TAU * 9.0)) / float(RATE)
		var buzz: float = 1.0 - 2.0 * fposmod(phase, 1.0)
		out[frame] = buzz * minf(part * 9.0, 1.0) * minf((1.0 - part) * 4.0, 1.0) * 0.1
	var low: PackedFloat32Array = _ring(out, throat.x, 0.975)
	var high: PackedFloat32Array = _ring(out, throat.y, 0.96)
	for frame: int in out.size():
		out[frame] = low[frame] + high[frame] * 0.5
	return pack(out, peak)


## An angry goose: a honk that cracks upward in the middle.
static func honks(times: int, peak: float) -> AudioStreamWAV:
	var each: float = 0.24
	var out: PackedFloat32Array = _silence(each * float(times))
	var phase: float = 0.0
	for frame: int in out.size():
		var part: float = fmod(float(frame) / float(RATE), each) / each
		var freq: float = 330.0 if part < 0.4 else 520.0
		phase += freq * (1.0 - 0.12 * part) / float(RATE)
		var reed: float = 1.0 - 2.0 * fposmod(phase, 1.0)
		out[frame] = reed * minf(part * 16.0, 1.0) * clampf((0.86 - part) * 6.0, 0.0, 1.0) * 0.1
	var throat: PackedFloat32Array = _ring(out, 960.0, 0.96)
	var beak: PackedFloat32Array = _ring(out, 1900.0, 0.95)
	for frame: int in out.size():
		out[frame] = throat[frame] + beak[frame]
	return pack(out, peak)


## A frog: a row of quick clicks that ring low.
static func croak(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var clock: float = 0.0
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		clock += lerpf(52.0, 78.0, part) / float(RATE)
		if clock >= 1.0:
			clock -= 1.0
			out[frame] = sin(part * PI)
	var body: PackedFloat32Array = _ring(out, 540.0, 0.97)
	var edge: PackedFloat32Array = _ring(out, 1180.0, 0.96)
	for frame: int in out.size():
		out[frame] = body[frame] + edge[frame] * 0.7
	return pack(out, peak)


## Small birds: short whistles that jump up and fall, high for a duckling, lower for a gull.
static func peep(
	times: int, peak: float, pitch: float = 2350.0, each: float = 0.12
) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(each * float(times))
	var phase: float = 0.0
	for frame: int in out.size():
		var part: float = fmod(float(frame) / float(RATE), each) / each
		var freq: float = pitch * (0.8 + 0.5 * sin(minf(part * 1.4, 1.0) * PI))
		phase += TAU * freq / float(RATE)
		var tone: float = sin(phase) + 0.25 * sin(phase * 2.0)
		out[frame] = tone * minf(part * 14.0, 1.0) * clampf((0.8 - part) * 5.0, 0.0, 1.0)
	return pack(out, peak)


## The whole crew shouting one vowel on a glide: down for a fall, up for a cheer.
static func crowd(
	pitch_start: float, pitch_end: float, seconds: float, peak: float
) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var phases: PackedFloat32Array = [0.0, 0.3, 0.6, 0.1]
	var detune: PackedFloat32Array = [1.0, 1.26, 0.84, 1.5]
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		var wobble: float = 1.0 + 0.025 * sin(part * seconds * TAU * 7.0)
		var value: float = 0.0
		for voice: int in phases.size():
			var pitch: float = lerpf(pitch_start, pitch_end, sqrt(part)) * detune[voice]
			phases[voice] = fposmod(phases[voice] + pitch * wobble / float(RATE), 1.0)
			value += 1.0 - 2.0 * phases[voice]
		out[frame] = value * minf(part * 12.0, 1.0) * pow(1.0 - part, 0.8) * 0.05
	var open: PackedFloat32Array = _ring(out, 820.0, 0.97)
	var bright: PackedFloat32Array = _ring(out, 1250.0, 0.965)
	for frame: int in out.size():
		out[frame] = open[frame] + bright[frame] * 0.7
	return pack(out, peak)


## Somebody swallows hard: two short bubbles deep in a throat, the second one lower.
static func gulp(peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(0.3)
	var phase: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		var own: float = time if time < 0.12 else time - 0.12
		var freq: float = (210.0 if time < 0.12 else 150.0) + 900.0 * own
		phase += TAU * freq / float(RATE)
		out[frame] = sin(phase) * minf(own * 90.0, 1.0) * exp(-own * 24.0)
	return pack(out, peak)


## The whole crew draws in air and keeps it: noise through an open mouth that rises and stops.
static func gasp(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = _rng(71)
	var air: float = 0.0
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		air += (rng.randf_range(-1.0, 1.0) - air) * lerpf(0.25, 0.7, part)
		out[frame] = air * pow(sin(minf(part * 1.12, 1.0) * PI), 0.8) * (0.4 + part) * 0.1
	var mouth: PackedFloat32Array = _ring(out, 1150.0, 0.93)
	var teeth: PackedFloat32Array = _ring(out, 2600.0, 0.9)
	for frame: int in out.size():
		out[frame] = mouth[frame] + teeth[frame] * 0.7 + out[frame]
	return pack(out, peak)


## Air rushing past on the way down: starts from nothing, gets louder and brighter to the end.
static func plunge(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = _rng(72)
	var low: float = 0.0
	var high: float = 0.0
	for frame: int in out.size():
		var part: float = float(frame) / float(out.size())
		var noise: float = rng.randf_range(-1.0, 1.0)
		high += (noise - high) * lerpf(0.08, 0.6, part * part)
		low += (noise - low) * 0.03
		out[frame] = (high - low) * part * part * minf((1.0 - part) * 24.0, 1.0)
	return pack(out, peak)


## A boat and all aboard drop into a deep pool: a blow that is felt more than heard, the water
## that closes over it, and the rain that comes down after.
static func boom(seconds: float, peak: float) -> AudioStreamWAV:
	var out: PackedFloat32Array = _silence(seconds)
	var rng: RandomNumberGenerator = _rng(73)
	var phase: float = 0.0
	var body: float = 0.0
	var rain: float = 0.0
	for frame: int in out.size():
		var time: float = float(frame) / float(RATE)
		phase += TAU * (44.0 + 90.0 * exp(-time * 17.0)) / float(RATE)
		var noise: float = rng.randf_range(-1.0, 1.0)
		body += (noise - body) * 0.09
		rain += (noise - rain) * 0.5
		var value: float = sin(phase) * exp(-time * 4.6) * 1.3
		value += body * 2.4 * exp(-time * 6.0)
		value += (rain - body) * 0.34 * minf(time * 3.0, 1.0) * exp(-time * 2.6)
		out[frame] = value * minf(time * 500.0, 1.0)
	return pack(out, peak)


## Scales to the peak, removes any offset, fades the edges and converts to 16 bit.
static func pack(samples: PackedFloat32Array, peak: float, loop: bool = false) -> AudioStreamWAV:
	var sum: float = 0.0
	for value: float in samples:
		sum += value
	var middle: float = sum / maxf(float(samples.size()), 1.0)
	var loudest: float = 0.0001
	for value: float in samples:
		loudest = maxf(loudest, absf(value - middle))
	var gain: float = clampf(peak, 0.0, PEAK) / loudest * 32767.0
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	var edge: int = mini(100, samples.size() / 4)
	for frame: int in samples.size():
		var level: float = (samples[frame] - middle) * gain
		if not loop:
			level *= minf(float(mini(frame, samples.size() - 1 - frame)) / float(edge), 1.0)
		bytes.encode_s16(frame * 2, int(level))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size() - 1
	return stream


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


static func _silence(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(maxi(int(seconds * float(RATE)), 8))
	return out


## Two pole resonator: lets a narrow band around freq ring. hold below 1 sets how long.
static func _ring(samples: PackedFloat32Array, freq: float, hold: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(samples.size())
	var turn: float = 2.0 * hold * cos(TAU * freq / float(RATE))
	var back: float = hold * hold
	var last: float = 0.0
	var older: float = 0.0
	for frame: int in samples.size():
		var value: float = samples[frame] + turn * last - back * older
		older = last
		last = value
		out[frame] = value
	return out


static func _add_bubble(out: PackedFloat32Array, start: float, freq: float, loud: float) -> void:
	var first: int = int(start * float(RATE))
	var length: int = int(0.07 * float(RATE))
	var phase: float = 0.0
	for frame: int in mini(length, out.size() - first):
		var part: float = float(frame) / float(length)
		phase += TAU * freq * (1.0 + part * 0.8) / float(RATE)
		out[first + frame] += sin(phase) * loud * minf(part * 12.0, 1.0) * pow(1.0 - part, 2.0)


static func _add_gurgles(out: PackedFloat32Array, rng: RandomNumberGenerator, frames: int) -> void:
	for bubble: int in 16:
		var start: float = rng.randf_range(SEAM, float(frames) / float(RATE) - 0.1)
		_add_bubble(out, start, rng.randf_range(300.0, 760.0), rng.randf_range(0.02, 0.07))
