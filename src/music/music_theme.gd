class_name MusicTheme
extends RefCounted
## A composition as data: tempo, scale, chords and layers. MusicRenderer turns it into
## sound, MusicPlayer plays it. A theme that does not loop is a sting.

const MAJOR: PackedInt32Array = [0, 2, 4, 5, 7, 9, 11]
const DORIAN: PackedInt32Array = [0, 2, 3, 5, 7, 9, 10]
const MINOR: PackedInt32Array = [0, 2, 3, 5, 7, 8, 10]
const MIXOLYDIAN: PackedInt32Array = [0, 2, 4, 5, 7, 9, 10]
const PENTATONIC: PackedInt32Array = [0, 2, 4, 7, 9]
const ACCENT: float = 1.3
const GHOST: float = 0.55

var id: StringName = &"theme"
## Seconds of one bar. Set it directly or with tempo().
var bar_seconds: float = 2.0
var steps_per_bar: int = 8
var bar_count: int = 8
## MIDI number of the root in octave 0.
var root: int = 48
var scale: PackedInt32Array = MAJOR
## Scale step of the chord root for each bar, repeats when shorter than the theme.
var chords: PackedInt32Array = [0]
var layers: Array[MusicLayer] = []
var loops: bool = true
## Loudness of the complete mix (RMS, 1.0 is full scale). The sounds of the games peak
## between 0.2 and 0.5.
var loudness: float = 0.075
## Length of the reverb tail in seconds.
var room: float = 1.6
## Seconds a layer needs from silent to full.
var layer_fade: float = 2.5
## Big themes that are not always needed: rendered only when somebody asks for them, and out of the
## memory again when another theme plays (the file in the cache stays).
var on_demand: bool = false


static func create(new_id: StringName, new_root: int, new_scale: PackedInt32Array) -> MusicTheme:
	var theme: MusicTheme = MusicTheme.new()
	theme.id = new_id
	theme.root = new_root
	theme.scale = new_scale
	return theme


## beats quarter notes per minute, with beats_per_bar of them in a bar.
func tempo(beats: float, beats_per_bar: float) -> void:
	bar_seconds = 60.0 / maxf(beats, 1.0) * beats_per_bar


func seconds() -> float:
	return bar_seconds * float(bar_count)


func step_seconds() -> float:
	return bar_seconds / float(maxi(steps_per_bar, 1))


func layer_index(layer: StringName) -> int:
	for index: int in layers.size():
		if layers[index].id == layer:
			return index
	return -1


## Semitones above the root of the theme for a step of the scale, also below and above one
## octave.
func semitones(step: int) -> int:
	var size: int = scale.size()
	return floori(float(step) / float(size)) * 12 + scale[posmod(step, size)]


## Scale step of a tone of the chord of a bar: 0 root, 1 third, 2 fifth, 3 root again.
func chord_step(bar: int, tone: int) -> int:
	var base: int = chords[bar % chords.size()] if not chords.is_empty() else 0
	return base + 2 * posmod(tone, 3) + scale.size() * floori(float(tone) / 3.0)


func is_in_scale(pitch: int) -> bool:
	return scale.has(posmod(pitch - root, 12))


## Reads the bars of a part. The loudness of the notes varies a little, always the same way.
func notes_of(part: MusicPart) -> Array[MusicNote]:
	var notes: Array[MusicNote] = []
	if part.bars.is_empty():
		return notes
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = part.describe().hash()
	var percussion: bool = MusicVoices.is_percussion(part.voice)
	var step: float = step_seconds()
	var held: Array[MusicNote] = []
	for bar: int in bar_count:
		var tokens: PackedStringArray = steps_of(part.bars[bar % part.bars.size()])
		for index: int in tokens.size():
			var token: String = tokens[index]
			if token == "-":
				for note: MusicNote in held:
					note.length += step
				continue
			held = []
			if token == ".":
				continue
			var start: float = float(bar) * bar_seconds + float(index) * step + part.late
			var loud: float = 1.0 - rng.randf() * part.human
			if token.ends_with("!"):
				loud *= ACCENT
			elif token.ends_with("?"):
				loud *= GHOST
			for number: String in token.rstrip("!?").split("+"):
				var degree: int = number.to_int()
				var pitch: int = 60 + degree
				if not percussion:
					if part.in_chord:
						degree = chord_step(bar, degree)
					pitch = root + 12 * part.octave + semitones(degree)
				held.append(MusicNote.of(start, step, pitch, loud))
			notes.append_array(held)
	return notes


## The steps of one bar with the "*" shorthand written out.
func steps_of(bar: String) -> PackedStringArray:
	var tokens: PackedStringArray = bar.split(" ", false)
	if tokens.is_empty():
		tokens.append(".*")
	var last: String = tokens[tokens.size() - 1]
	if last.ends_with("*"):
		tokens[tokens.size() - 1] = last.trim_suffix("*")
		while tokens.size() < steps_per_bar:
			tokens.append(last.trim_suffix("*"))
	return tokens


## What is wrong with the written music, one line per problem. Empty when it is fine.
func problems() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var token_form: RegEx = RegEx.create_from_string("^(\\.|-|-?\\d+(\\+-?\\d+)*[!?]?)$")
	if layers.is_empty():
		found.append("%s has no layers" % id)
	for layer: MusicLayer in layers:
		for part: MusicPart in layer.parts:
			if not MusicVoices.has_voice(part.voice):
				found.append("%s/%s: no voice %s" % [id, layer.id, part.voice])
			for bar: String in part.bars:
				var tokens: PackedStringArray = steps_of(bar)
				if tokens.size() != steps_per_bar:
					found.append("%s/%s: %d steps in '%s'" % [id, layer.id, tokens.size(), bar])
				for token: String in tokens:
					if token_form.search(token) == null:
						found.append("%s/%s: '%s' in '%s'" % [id, layer.id, token, bar])
	return found


## Text that changes whenever the sound would. Part of the cache key.
func describe() -> String:
	var text: String = str(
		[id, bar_seconds, steps_per_bar, bar_count, root, scale, chords, loops, loudness, room]
	)
	for layer: MusicLayer in layers:
		text += "\n" + layer.describe()
	return text
