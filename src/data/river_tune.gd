class_name RiverTune
extends RefCounted
## What the six tunes of the rivers have in common (TuneMellow, TuneMurmur ...). One bar is one
## stroke of a steady crew, whatever the metre: a bar may have six, eight, nine or ten steps.
## Every tune has a first and a second half with a melody of its own each, and the same layers:
##   bed     bass and chords, always on the river
##   tune    the melody, first player      second  the same melody, another player
##   bells   a crew in rhythm              drums   the better the rhythm the louder
##   rapids  white water                   quiet   the tune half asleep, for the dock and the yard
## RiverMood decides their levels. All keys share the tones C, E and G with the small sounds of the
## game (sync, coin, fanfare).

const STROKE_TICKS: int = 32
const LAYERS: Array[StringName] = [
	&"bed", &"tune", &"second", &"bells", &"drums", &"rapids", &"quiet"
]
## Bright like ice: the fourth step is a half tone higher than in major.
const LYDIAN: PackedInt32Array = [0, 2, 4, 6, 7, 9, 11]


static func begin(
	id: StringName, root: int, scale: PackedInt32Array, steps: int, chords: PackedInt32Array
) -> MusicTheme:
	var theme: MusicTheme = MusicTheme.create(id, root, scale)
	theme.bar_seconds = float(STROKE_TICKS) / 30.0
	theme.steps_per_bar = steps
	theme.bar_count = chords.size()
	theme.chords = chords
	theme.loudness = 0.095
	theme.room = 1.0
	theme.layer_fade = 1.4
	theme.on_demand = true
	return theme


## The faders of the desk, in the order of LAYERS. Measured, so that every leg is about equally loud
## whoever has the melody, and the own stroke stands above the band (river_tunes_test).
static func mix(theme: MusicTheme, faders: PackedFloat32Array) -> void:
	for index: int in theme.layers.size():
		for part: MusicPart in theme.layers[index].parts:
			part.gain *= faders[index]


## Phrases one after the other.
static func lines(phrases: Array[PackedStringArray]) -> PackedStringArray:
	var all: PackedStringArray = PackedStringArray()
	for phrase: PackedStringArray in phrases:
		all.append_array(phrase)
	return all


static func roots(phrases: Array[PackedInt32Array]) -> PackedInt32Array:
	var all: PackedInt32Array = PackedInt32Array()
	for phrase: PackedInt32Array in phrases:
		all.append_array(phrase)
	return all


## The same phrase with another way out.
static func ending(phrase: PackedStringArray, last: PackedStringArray) -> PackedStringArray:
	var all: PackedStringArray = phrase.slice(0, phrase.size() - last.size())
	all.append_array(last)
	return all


static func ending_roots(phrase: PackedInt32Array, last: PackedInt32Array) -> PackedInt32Array:
	var all: PackedInt32Array = phrase.slice(0, phrase.size() - last.size())
	all.append_array(last)
	return all


## A tune half asleep: the first tone of every bar, held, and a bar that begins with a rest rests.
static func asleep(melody: PackedStringArray, steps: int) -> PackedStringArray:
	var all: PackedStringArray = PackedStringArray()
	for bar: String in melody:
		var first: String = bar.get_slice(" ", 0).rstrip("!?")
		if first.is_empty() or first == "." or first == "-":
			all.append("")
		else:
			all.append(" ".join([first, "- ".repeat(steps - 2).strip_edges(), "."]))
	return all


## The version for the dock and the yard: long chords far away and the tune half asleep.
static func quiet(
	voice: StringName, octave: int, gain: float, melody: PackedStringArray, steps: int
) -> MusicLayer:
	var pad: MusicPart = MusicPart.of(&"pad", 0, 0.2, ["0+1+2 -*"])
	pad.chordal().placed(0.0, 1.0).wet(0.4)
	var low: MusicPart = MusicPart.of(&"bass", 0, 0.4, ["0 - -*", ""])
	low.chordal().wet(0.15)
	var line: MusicPart = MusicPart.of(voice, octave, gain, asleep(melody, steps))
	line.placed(0.2).wet(0.6)
	return MusicLayer.of(&"quiet", [pad, low, line], true, 0.0)
