class_name MusicRenderer
extends RefCounted
## Turns a MusicTheme into stems. Slow (seconds), so it runs on a worker thread and the
## result is kept by MusicCache. Uses nothing of the engine that is tied to a thread.
## Layers do not depend on each other, so several are rendered at once on own threads and
## the WorkerThreadPool stays free for the game.
##
## A loop is rendered as a circle: a note or a reverb tail that runs over the end continues
## at the beginning. That is why there is no seam and nothing is faded at the loop point.

const RATE: int = MusicVoices.RATE
## The reverb works on every fourth frame: four times cheaper, and dark like a real room.
const ROOM_STEP: int = 4
## Comb lengths in thinned out frames, four for the left and four for the right side.
const ROOM_COMBS: PackedInt32Array = [241, 293, 337, 389, 257, 283, 353, 401]
const ROOM_PASSES: PackedInt32Array = [89, 37]
const ROOM_DAMP: float = 0.42
const ROOM_LOUD: float = 0.34
## The loudest sample if every layer had its peak at the same moment.
const CEILING: float = 0.9
## Free time after the last bar of a theme that does not loop.
const STING_TAIL: float = 1.6

## Set from another thread to stop early. render() then returns an empty list.
var cancelled: bool = false
## Layers rendered at the same time. A quarter of the processor at most.
@warning_ignore("integer_division") var workers: int = clampi(OS.get_processor_count() / 4, 1, 4)


func render(theme: MusicTheme) -> Array[MusicStem]:
	var frames: int = frames_of(theme)
	var stems: Array[MusicStem] = []
	for first: int in range(0, theme.layers.size(), workers):
		var threads: Array[Thread] = []
		for layer: MusicLayer in theme.layers.slice(first, first + workers):
			var thread: Thread = Thread.new()
			thread.start(_render_layer.bind(theme, layer, frames), Thread.PRIORITY_LOW)
			threads.append(thread)
		for thread: Thread in threads:
			var stem: MusicStem = thread.wait_to_finish()
			stems.append(stem)
		if cancelled:
			return []
	_balance(stems, theme.loudness)
	return stems


## Length of every stem of a theme. A whole number of reverb steps, otherwise the last frames
## of a loop would have no reverb and click.
static func frames_of(theme: MusicTheme) -> int:
	var seconds: float = theme.seconds() + (0.0 if theme.loops else STING_TAIL)
	return roundi(seconds * float(RATE) / float(ROOM_STEP)) * ROOM_STEP


func _render_layer(theme: MusicTheme, layer: MusicLayer, frames: int) -> MusicStem:
	var stem: MusicStem = MusicStem.new()
	stem.id = layer.id
	var dry: Array[PackedFloat32Array] = _silence(frames)
	@warning_ignore("integer_division")
	var send: PackedFloat32Array = _silence(frames / ROOM_STEP)[0]
	var voices: MusicVoices = MusicVoices.new()
	var known: Dictionary[String, PackedFloat32Array] = {}
	for part: MusicPart in layer.parts:
		var side: float = (clampf(part.pan, -1.0, 1.0) + 1.0) * PI * 0.25
		var loud: Vector2 = Vector2(cos(side), sin(side)) * part.gain
		if not layer.stereo:
			loud = Vector2(part.gain * 0.7, 0.0)
		for note: MusicNote in theme.notes_of(part):
			if cancelled:
				return stem
			var at: int = roundi(note.start * float(RATE))
			var first: PackedFloat32Array = _take(voices, known, part.voice, note, 0)
			_add(dry[0], first, at, loud.x * note.loud, theme.loops)
			_add_send(send, first, at, part.gain * part.send * note.loud, theme.loops)
			if not layer.stereo:
				continue
			if part.width > 0.0:
				first = _take(voices, known, part.voice, note, 1)
			_add(dry[1], first, at, loud.y * note.loud, theme.loops)
	stem.left = dry[0]
	if layer.stereo:
		stem.right = dry[1]
	_add_room(stem.left, send, 0, theme)
	if layer.stereo:
		_add_room(stem.right, send, 1, theme)
	if theme.loops:
		_center(stem.left)
		_center(stem.right)
	return stem


## The sound of a note. Equal notes are computed once per layer.
func _take(
	voices: MusicVoices,
	known: Dictionary[String, PackedFloat32Array],
	voice: StringName,
	note: MusicNote,
	take: int
) -> PackedFloat32Array:
	var key: String = "%s %d %d %d" % [voice, note.pitch, roundi(note.length * 1000.0), take]
	if not known.has(key):
		known[key] = voices.render(voice, note, take)
	return known[key]


func _silence(frames: int) -> Array[PackedFloat32Array]:
	var sides: Array[PackedFloat32Array] = []
	for side: int in 2:
		var buffer: PackedFloat32Array = PackedFloat32Array()
		buffer.resize(frames)
		sides.append(buffer)
	return sides


## Mixes a note into the buffer. What does not fit continues at the start of a loop.
func _add(
	into: PackedFloat32Array, note: PackedFloat32Array, start: int, gain: float, loops: bool
) -> void:
	var size: int = into.size()
	var at: int = posmod(start, size) if loops else start
	var done: int = 0
	while done < note.size():
		var part: int = mini(note.size() - done, size - at)
		var shift: int = at - done
		for frame: int in range(done, done + part):
			into[frame + shift] += note[frame] * gain
		done += part
		at = 0
		if not loops:
			return


## The same into the thinned out buffer of the reverb.
func _add_send(
	into: PackedFloat32Array, note: PackedFloat32Array, start: int, gain: float, loops: bool
) -> void:
	if gain <= 0.0:
		return
	var size: int = into.size()
	@warning_ignore("integer_division")
	var at: int = start / ROOM_STEP
	@warning_ignore("integer_division")
	for index: int in note.size() / ROOM_STEP - 1:
		var from: int = index * ROOM_STEP
		var to: int = at + index
		if to >= size:
			if not loops:
				return
			to %= size
		var sum: float = note[from] + note[from + 1] + note[from + 2] + note[from + 3]
		into[to] += sum * 0.25 * gain


## A small room: four combs that swallow high tones, two all-passes, then added to the dry
## sound. side 0 and 1 have different lengths, which makes the room wide.
func _add_room(
	into: PackedFloat32Array, send: PackedFloat32Array, side: int, theme: MusicTheme
) -> void:
	var size: int = send.size()
	var rate: float = float(RATE) / float(ROOM_STEP)
	# A loop starts with the tail of its own end, long enough to be gone (-96 dB).
	var lead: int = mini(int(theme.room * 1.6 * rate), size) if theme.loops else 0
	var wet: PackedFloat32Array = PackedFloat32Array()
	wet.resize(size + lead)
	var line: PackedFloat32Array = send.slice(size - lead)
	line.append_array(send)
	for delay: int in ROOM_COMBS.slice(side * 4, side * 4 + 4):
		var feed: float = pow(0.001, float(delay) / rate / theme.room)
		var comb: PackedFloat32Array = line.duplicate()
		var low: float = 0.0
		for frame: int in range(delay, comb.size()):
			low += (comb[frame - delay] - low) * (1.0 - ROOM_DAMP)
			comb[frame] += low * feed
			wet[frame] += comb[frame]
		if cancelled:
			return
	for delay: int in ROOM_PASSES:
		var before: PackedFloat32Array = wet.duplicate()
		for frame: int in range(delay, wet.size()):
			wet[frame] = before[frame - delay] + 0.5 * (wet[frame - delay] - before[frame])
	# The high tones of the send were folded by the thinning, a last low pass hides it.
	var dark: float = wet[maxi(lead - 1, 0)]
	for frame: int in range(maxi(lead - 64, 0), wet.size()):
		dark += (wet[frame] - dark) * 0.6
		wet[frame] = dark
	for index: int in size:
		var here: float = wet[index + lead] * ROOM_LOUD
		var next: int = index + 1
		if next == size and theme.loops:
			next = 0
		var there: float = wet[next + lead] * ROOM_LOUD if next < size else 0.0
		var slope: float = (there - here) / float(ROOM_STEP)
		var at: int = index * ROOM_STEP
		into[at] += here
		into[at + 1] += here + slope
		into[at + 2] += here + slope * 2.0
		into[at + 3] += here + slope * 3.0


## Removes the constant part (DC) of a buffer.
func _center(buffer: PackedFloat32Array) -> void:
	var sum: float = 0.0
	for value: float in buffer:
		sum += value
	var middle: float = sum / float(maxi(buffer.size(), 1))
	for frame: int in buffer.size():
		buffer[frame] -= middle


## Scales all stems by one factor: the full mix gets the loudness the theme asks for, and
## no combination of layer levels from 0 to 1 can reach full scale.
func _balance(stems: Array[MusicStem], loudness: float) -> void:
	var power: float = 0.0
	var worst: float = 0.000001
	for side: int in 2:
		var sum: PackedFloat32Array = PackedFloat32Array()
		var tops: float = 0.0
		for stem: MusicStem in stems:
			var buffer: PackedFloat32Array = stem.right if side == 1 else stem.left
			if buffer.is_empty():
				buffer = stem.left
			if sum.is_empty():
				sum.resize(buffer.size())
			var top: float = 0.0
			for frame: int in buffer.size():
				var value: float = buffer[frame]
				sum[frame] += value
				top = maxf(top, absf(value))
			tops += top
		for value: float in sum:
			power += value * value * 0.5 / float(sum.size())
		worst = maxf(worst, tops)
	var gain: float = minf(loudness / maxf(sqrt(power), 0.000001), CEILING / worst)
	for stem: MusicStem in stems:
		for buffer: PackedFloat32Array in [stem.left, stem.right]:
			for frame: int in buffer.size():
				buffer[frame] *= gain
