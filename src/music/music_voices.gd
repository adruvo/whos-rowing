class_name MusicVoices
extends RefCounted
## The instruments. Every function renders one note into a mono buffer at MusicRenderer.RATE.
## Nothing here knows about notes, bars or layers.
##
## Plucked strings are a delay line that feeds itself through a filter (Karplus-Strong), plucked
## from its own overtones, not from noise. Mallets and wood are decaying resonators. Pads, reeds
## and basses read a short table that holds one period built from a few harmonics, twice and
## slightly out of tune, through a low pass. Drums are a falling sine and filtered noise.

const RATE: int = 32000
const TABLE: int = 2048
const MASK: int = TABLE - 1
const END_FADE: int = 160
## Seconds a stroke needs from nothing to its full loudness. Anything shorter is heard as a tick.
const PLUCK_EDGE: float = 0.005
const MALLET_EDGE: float = 0.003
const DRUM_EDGE: float = 0.0025
## Loudness of the second, detuned wave. Equal ones would cancel each other now and then.
const SECOND: float = 0.45

const PERCUSSION: Array[StringName] = [&"thump", &"tom", &"wood", &"tick", &"shaker", &"brush"]
const MALLETS: Array[StringName] = [&"kalimba", &"marimba", &"xylophone", &"bell"]
const SUSTAINED: Array[StringName] = [&"pad", &"reed", &"bass", &"tuba", &"drone"]

var _tables: Dictionary[StringName, PackedFloat32Array] = {}


static func is_percussion(voice: StringName) -> bool:
	return PERCUSSION.has(voice)


static func has_voice(voice: StringName) -> bool:
	return (
		voice == &"pluck"
		or voice == &"banjo"
		or PERCUSSION.has(voice)
		or MALLETS.has(voice)
		or SUSTAINED.has(voice)
	)


## [ratio, loudness, seconds to silence] for three partials at middle C, then the loudness of
## the noise of the stroke. These are functions because a constant dictionary of packed
## arrays comes out broken in Godot 4.7.2.
static func _mallet_shape(voice: StringName) -> PackedFloat32Array:
	match voice:
		&"kalimba":
			return [1.0, 1.0, 2.4, 2.0, 0.12, 1.1, 5.42, 0.16, 0.22, 0.1]
		&"marimba":
			return [1.0, 1.0, 1.1, 3.93, 0.2, 0.3, 9.2, 0.05, 0.08, 0.12]
		&"xylophone":
			return [1.0, 1.0, 0.7, 3.0, 0.34, 0.28, 6.1, 0.14, 0.1, 0.2]
	return [1.0, 1.0, 2.8, 2.76, 0.3, 1.3, 5.4, 0.12, 0.6, 0.02]


## Attack s, decay s to -60 dB (0 holds), release s, low pass at the start Hz, low pass at
## the end Hz, detune cents, pitch scoop.
static func _sustained_shape(voice: StringName) -> PackedFloat32Array:
	match voice:
		&"pad":
			return [0.9, 0.0, 1.5, 500.0, 1500.0, 7.0, 0.0]
		&"reed":
			return [0.045, 0.0, 0.12, 2600.0, 2000.0, 9.0, 0.0]
		&"bass":
			return [0.012, 2.6, 0.2, 1100.0, 260.0, 3.0, 0.0]
		&"tuba":
			return [0.03, 1.6, 0.09, 900.0, 420.0, 4.0, 0.05]
	return [1.4, 0.0, 1.6, 240.0, 620.0, 11.0, 0.0]


static func _harmonics(voice: StringName) -> PackedFloat32Array:
	match voice:
		&"pad":
			return [1.0, 0.42, 0.3, 0.16, 0.12, 0.07, 0.05, 0.03]
		&"reed":
			return [0.8, 0.5, 0.75, 0.3, 0.42, 0.16, 0.2, 0.08, 0.1, 0.04]
		&"bass":
			return [1.0, 0.5, 0.2, 0.08, 0.03]
		&"tuba":
			return [1.0, 0.8, 0.55, 0.3, 0.16, 0.08, 0.04]
	return [1.0, 0.1, 0.5, 0.06, 0.28, 0.04, 0.14]


## Renders a note. length is how long it is held, the buffer is longer by the tail.
## take 0 and 1 are two slightly different performances, for the left and the right side.
func render(voice: StringName, note: MusicNote, take: int = 0) -> PackedFloat32Array:
	var freq: float = note.frequency()
	var seed_value: int = note.pitch * 31 + take * 1009 + 5
	var out: PackedFloat32Array
	if is_percussion(voice):
		out = _drum(voice, pow(2.0, float(note.pitch - 60) / 8.0), seed_value)
	elif MALLETS.has(voice):
		out = _mallet(_mallet_shape(voice), freq * (1.0 + 0.0008 * float(take)), seed_value)
	elif SUSTAINED.has(voice):
		out = _sustained(voice, freq, note.length, take)
	elif voice == &"banjo":
		out = _pluck(freq, minf(note.length, 0.3) + 0.12, 0.8, 3600.0, seed_value)
	else:
		out = _pluck(freq, note.length + 0.5, 2.6, 2600.0, seed_value)
	_fade_end(out)
	return out


## Karplus-Strong string. ring: seconds to -60 dB, edge Hz: how hard it is plucked.
func _pluck(
	freq: float, seconds: float, ring: float, edge: float, seed_value: int
) -> PackedFloat32Array:
	var frames: int = int(seconds * float(RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(frames)
	# The filter of the loop delays by half a frame, the all-pass by the rest (0.1 to 1.1).
	var period: float = float(RATE) / freq - 0.5
	var size: int = maxi(int(period - 0.1), 2)
	var rest: float = period - float(size)
	var pass_gain: float = (1.0 - rest) / (1.0 + rest)
	var line: PackedFloat32Array = _excitation(size, edge, seed_value)
	var damp: float = pow(0.001, 1.0 / (freq * ring))
	var at: int = 0
	var last: float = 0.0
	var pass_in: float = 0.0
	var pass_out: float = 0.0
	# The filters swing already when the note begins. Empty ones put one wrong sample, a click,
	# at the start of the second period.
	for value: float in line:
		var warm: float = (value + last) * 0.5 * damp
		last = value
		pass_out = pass_gain * (warm - pass_out) + pass_in
		pass_in = warm
	for frame: int in frames:
		var value: float = line[at]
		var low: float = (value + last) * 0.5 * damp
		last = value
		pass_out = pass_gain * (low - pass_out) + pass_in
		pass_in = low
		line[at] = pass_out
		at += 1
		if at == size:
			at = 0
		out[frame] = value
	_soften(out, PLUCK_EDGE)
	# The finger leaves the string.
	var release: int = mini(int(0.12 * float(RATE)), frames)
	var keep: float = pow(0.01, 1.0 / float(maxi(release, 1)))
	var level: float = 1.0
	for frame: int in range(frames - release, frames):
		level *= keep
		out[frame] *= level
	return out


## One period of a plucked string without an offset: its overtones, each a little out of step with
## the others. The finger sits at a fifth of the string, so every fifth is missing, and what is
## above edge Hz dies away. It used to be one period of noise, which began every note with a tick.
func _excitation(size: int, edge: float, seed_value: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var line: PackedFloat32Array = PackedFloat32Array()
	line.resize(size)
	var base: float = float(RATE) / float(size)
	var power: float = 0.000001
	for order: int in range(1, int(float(size) * 0.4)):
		var pitch: float = base * float(order)
		var loud: float = absf(sin(PI * 0.21 * float(order))) / float(order)
		loud *= exp(-pitch / edge) * rng.randf_range(0.8, 1.2)
		if loud < 0.0004:
			continue
		power += loud * loud * 0.5
		var turn: float = TAU * float(order) / float(size)
		var shift: float = float(order * order) * 0.7 + rng.randf_range(-0.4, 0.4)
		for frame: int in size:
			line[frame] += sin(float(frame) * turn + shift) * loud
	# The same loudness for every pitch and every random seed.
	var gain: float = 0.35 / sqrt(power)
	for frame: int in size:
		line[frame] *= gain
	return line


## Three decaying resonators and the noise of the stroke. High notes ring shorter.
func _mallet(shape: PackedFloat32Array, freq: float, seed_value: int) -> PackedFloat32Array:
	var short: float = clampf(pow(262.0 / freq, 0.45), 0.35, 1.7)
	var frames: int = int(shape[2] * short * float(RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(frames)
	for partial: int in 3:
		var pitch: float = freq * shape[partial * 3]
		if pitch > float(RATE) * 0.45:
			continue
		var life: int = mini(int(shape[partial * 3 + 2] * short * float(RATE)), frames)
		_add_ring(out, pitch, shape[partial * 3 + 1], life)
	_add_noise(out, shape[9], 0.006, 0.6, seed_value)
	# A stroke has no infinitely sharp edge.
	_soften(out, MALLET_EDGE)
	return out


## Adds a sine that falls by 60 dB in life frames.
func _add_ring(out: PackedFloat32Array, freq: float, loud: float, life: int) -> void:
	var turn: float = TAU * freq / float(RATE)
	var keep: float = pow(0.001, 1.0 / float(maxi(life, 1)))
	var first: float = 2.0 * cos(turn) * keep
	var second: float = keep * keep
	var before: float = 0.0
	var now: float = loud * sin(turn)
	for frame: int in life:
		out[frame] += now
		var next: float = first * now - second * before
		before = now
		now = next


func _sustained(voice: StringName, freq: float, held: float, take: int) -> PackedFloat32Array:
	var shape: PackedFloat32Array = _sustained_shape(voice)
	var table: PackedFloat32Array = _table(voice)
	var attack: int = maxi(int(minf(shape[0], held * 0.6) * float(RATE)), 1)
	var hold: int = maxi(int(held * float(RATE)), attack)
	var frames: int = hold + int(shape[2] * float(RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(frames)
	var spread: float = pow(2.0, shape[5] * (1.0 if take == 0 else 1.35) / 1200.0)
	var turn: float = freq * float(TABLE) / float(RATE)
	var step_a: float = turn * (spread if take == 0 else 1.0)
	var step_b: float = turn / (1.0 if take == 0 else spread)
	var phase_a: float = float(take) * 700.0
	var phase_b: float = 1024.0 * 0.37
	var up: float = 1.0 / float(attack)
	var fall: float = 1.0 if shape[1] <= 0.0 else pow(0.001, 1.0 / (shape[1] * float(RATE)))
	var leave: float = pow(0.001, 1.0 / float(maxi(frames - hold, 1)))
	var level: float = 0.0
	var open: float = 1.0 - exp(-TAU * shape[3] / float(RATE))
	var open_step: float = (1.0 - exp(-TAU * shape[4] / float(RATE)) - open) / float(hold)
	var scoop: float = shape[6] * turn
	var low: float = 0.0
	var lower: float = 0.0
	for frame: int in frames:
		phase_a += step_a
		phase_b += step_b
		if frame < attack:
			level += up
			phase_a -= scoop * (1.0 - level)
			phase_b -= scoop * (1.0 - level)
		elif frame < hold:
			level *= fall
		else:
			level *= leave
		if frame < hold:
			open += open_step
		var wave: float = table[int(phase_a) & MASK] + table[int(phase_b) & MASK] * SECOND
		low += (wave - low) * open
		lower += (low - lower) * open
		out[frame] = lower * level * 0.65
	return out


## One period of a voice made of its harmonics, scaled to the same loudness.
func _table(voice: StringName) -> PackedFloat32Array:
	if _tables.has(voice):
		return _tables[voice]
	var table: PackedFloat32Array = PackedFloat32Array()
	table.resize(TABLE)
	var harmonics: PackedFloat32Array = _harmonics(voice)
	var power: float = 0.0
	for index: int in harmonics.size():
		var turn: float = TAU * float(index + 1) / float(TABLE)
		# Shifted phases keep the peaks of the wave low.
		var shift: float = float(index * index) * 0.9
		power += harmonics[index] * harmonics[index] * 0.5
		for frame: int in TABLE:
			table[frame] += sin(float(frame) * turn + shift) * harmonics[index]
	for frame: int in TABLE:
		table[frame] *= 0.5 / sqrt(power)
	_tables[voice] = table
	return table


func _drum(voice: StringName, higher: float, seed_value: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	match voice:
		&"thump":
			out.resize(int(0.32 * float(RATE)))
			_add_drop(out, 112.0 * higher, 52.0 * higher, 1.0)
			_add_noise(out, 0.25, 0.012, 0.18, seed_value)
		&"tom":
			out.resize(int(0.4 * float(RATE)))
			_add_drop(out, 170.0 * higher, 118.0 * higher, 0.9)
			_add_noise(out, 0.3, 0.03, 0.3, seed_value)
		&"wood":
			out.resize(int(0.14 * float(RATE)))
			_add_ring(out, 780.0 * higher, 0.8, out.size())
			_add_ring(out, 1930.0 * higher, 0.4, int(0.05 * float(RATE)))
			_add_noise(out, 0.3, 0.004, 0.7, seed_value)
		&"tick":
			out.resize(int(0.06 * float(RATE)))
			_add_ring(out, 2350.0 * higher, 0.5, out.size())
			_add_ring(out, 5100.0 * higher, 0.25, int(0.02 * float(RATE)))
			_add_noise(out, 0.25, 0.003, 0.9, seed_value)
		&"brush":
			out.resize(int(0.2 * float(RATE)))
			_add_hiss(out, 0.03, 0.17, 0.5, seed_value)
		_:
			out.resize(int(0.09 * float(RATE)))
			_add_hiss(out, 0.018, 0.07, 0.22, seed_value)
	_soften(out, DRUM_EDGE)
	return out


## A sine that falls in pitch and loudness: the skin of a drum.
func _add_drop(out: PackedFloat32Array, from: float, to: float, loud: float) -> void:
	var phase: float = 0.0
	var pitch: float = from
	for frame: int in out.size():
		pitch += (to - pitch) * 0.0011
		phase += TAU * pitch / float(RATE)
		var fade: float = 1.0 - float(frame) / float(out.size())
		out[frame] += sin(phase) * loud * fade * fade * fade


## A short burst of noise at the start. bright 0..1 is the low pass.
func _add_noise(
	out: PackedFloat32Array, loud: float, seconds: float, bright: float, seed_value: int
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var keep: float = pow(0.05, 1.0 / (seconds * float(RATE)))
	var level: float = loud
	var low: float = 0.0
	for frame: int in mini(int(seconds * 3.0 * float(RATE)), out.size()):
		low += (rng.randf_range(-1.0, 1.0) - low) * bright
		level *= keep
		out[frame] += low * level


## Noise without its deep part that swells and fades: shaker and brush.
func _add_hiss(
	out: PackedFloat32Array, attack: float, fall: float, floor_cut: float, seed_value: int
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var low: float = 0.0
	var top: float = 0.0
	var rise: float = attack * float(RATE)
	var down: float = fall * float(RATE)
	for frame: int in out.size():
		var value: float = rng.randf_range(-1.0, 1.0)
		low += (value - low) * floor_cut
		top += (value - low - top) * 0.55
		var level: float = float(frame) / rise
		if level > 1.0:
			level = maxf(1.0 - (float(frame) - rise) / down, 0.0)
		out[frame] += top * level * level * 0.8


func _fade_end(out: PackedFloat32Array) -> void:
	var fade: int = mini(END_FADE, out.size())
	for index: int in fade:
		out[out.size() - 1 - index] *= float(index) / float(fade)


## No stroke has an infinitely sharp edge: the start rises along half a cosine.
func _soften(out: PackedFloat32Array, seconds: float) -> void:
	var edge: int = mini(int(seconds * float(RATE)), out.size())
	for frame: int in edge:
		out[frame] *= 0.5 - 0.5 * cos(PI * float(frame) / float(edge))
