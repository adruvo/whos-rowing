class_name TuneMellow
extends RefCounted
## "crooked", Mellow Creek: a band that has rowed before and was not good at it. C major, two
## groups of three. First half: the old tune. Second half: the squeezebox takes a walk uphill.

const E: PackedStringArray = [
	"7 - 5 7 - 10",
	"9 - 7 5 - .",
	"7 - 9 7 - 4",
	"2 - - 4 - .",
	"5 - 3 5 - 8",
	"10 - 8 5 - .",
	"6 - 4 6 8 6",
	"4 - - . . .",
]
const E_ROOTS: PackedInt32Array = [3, 3, 0, 0, 1, 1, 4, 4]
const F: PackedStringArray = [
	"9 7 5 9 - .",
	"7 5 4 5 - .",
	"6 4 2 6 - .",
	"9 8 6 4 - .",
	"5 7 10 9 7 5",
	"3 - 5 7 - .",
	"8 - 6 8 - 11",
	"8 - - . 4? 6?",
]
const F_ROOTS: PackedInt32Array = [5, 5, 2, 2, 3, 3, 4, 4]
## The tuba is left alone for eight bars and the others only clear their throats.
const G: PackedStringArray = [
	"", ". . . . 4? 7?", "", ". . . 5? - .", "", ". . 6? 4? - .", "", ". . . 4? - 2?"
]
const G_ROOTS: PackedInt32Array = [0, 0, 3, 3, 1, 4, 0, 0]
const H: PackedStringArray = [
	"2 - 4 7 - 4",
	"5 - 7 10 - 7",
	"3 5 8 10 - 8",
	"6 8 11 - 8 6",
	"9 - 7 5 - 7",
	"8 - 5 3 - 5",
	"4 - 6 8 - 6",
	"11 - - . 4? 4?",
]
const H_ROOTS: PackedInt32Array = [0, 3, 1, 4, 5, 1, 4, 4]
## Four lines of eight bars; in the fifth the squeezebox rests and only coughs, then the
## first line comes back with another ending.
const FIRST: PackedStringArray = [
	"4 - 2 4 - 7",
	"6 - 4 2 - .",
	"5 - 3 5 7 5",
	"4 - - . 2 3",
	"4 - 2 4 - 7",
	"9 - 7 5 - .",
	"8 7 5 3 - 5",
	"4 - - . 4? 4?",
	"4 - 2 4 - 7",
	"6 - 4 2 - .",
	"5 - 3 5 7 5",
	"4 - - 7 - .",
	"8 - 5 8 9 8",
	"6 - 4 1 - 3",
	"2 4 2 0 - -",
	". . . 4? - 4",
	"9 - 7 9 - 10",
	"9 7 5 4 - .",
	"8 - 5 8 - 9",
	"8 5 3 1 - .",
	"6 - 8 6 4 1",
	"3 - - . 1 3",
	"4 - 2 0 2 4",
	"6 - - . . .",
	"9 - 7 9 - 10",
	"11 9 7 5 - .",
	"10 - 8 5 - 8",
	"7 5 3 1 - .",
	"3 5 7 10 - 9",
	"8 - 6 4 - 6",
	"7 - - . 4? 2?",
	"0 - - . . .",
	"",
	". . . 5? - 7?",
	"",
	". . . 4? - 2?",
	"",
	". . 3? 5? - .",
	"4? - - 6? - -",
	"8 - - . 4? 4?",
	"4 - 2 4 - 7",
	"6 - 4 2 - .",
	"5 - 3 5 7 9",
	"7 - - 4 - .",
	"5 - 8 7 - 5",
	"4 - 6 8 - 6",
	"7 - 4 2 4 2",
	"1 - - . 4? 4?",
]


static func _first_roots() -> PackedInt32Array:
	return (
		RiverTune
		. roots(
			[
				[0, 0, 3, 0, 0, 5, 1, 4],
				[0, 0, 3, 0, 1, 4, 0, 0],
				[5, 5, 1, 1, 4, 4, 0, 4],
				[5, 5, 1, 1, 3, 4, 0, 0],
				[3, 3, 0, 0, 1, 1, 4, 4],
				[0, 0, 3, 0, 1, 4, 0, 4],
			]
		)
	)


static func make(id: StringName) -> MusicTheme:
	var melody: PackedStringArray = (
		RiverTune
		. lines(
			[
				FIRST,
				E,
				RiverTune.ending(E, ["8 - 6 4 - 6", "7 - - . . ."]),
				F,
				RiverTune.ending(E, ["8 - 9 8 6 4", "0 - - . . ."]),
				G,
				H,
			]
		)
	)
	var home: PackedInt32Array = RiverTune.ending_roots(E_ROOTS, [4, 0])
	var chords: PackedInt32Array = RiverTune.roots(
		[_first_roots(), E_ROOTS, home, F_ROOTS, home, G_ROOTS, H_ROOTS]
	)
	var theme: MusicTheme = RiverTune.begin(id, 48, MusicTheme.MAJOR, 6, chords)
	theme.room = 0.9
	var box: MusicPart = MusicPart.of(&"reed", 1, 0.42, melody)
	box.placed(-0.2, 0.6).wet(0.25)
	var string: MusicPart = MusicPart.of(&"banjo", 1, 0.75, melody)
	string.wet(0.2).dragging(0.011)
	theme.layers = [
		_bed(),
		MusicLayer.of(&"tune", [box]),
		MusicLayer.of(&"second", [string], false, 0.0),
		_bells(),
		_drums(),
		_rapids(),
		RiverTune.quiet(&"pluck", 1, 0.6, melody, 6),
	]
	RiverTune.mix(theme, [1.0, 1.34, 1.76, 1.03, 1.0, 0.88, 0.71])
	return theme


## The tuba is always a little late and forgets a note at the end of the line.
static func _bed() -> MusicLayer:
	var tuba: MusicPart = (
		MusicPart
		. of(
			&"tuba",
			-1,
			1.0,
			[
				"0 - . -1 - .",
				"0 - . -1 - .",
				"0 - . -1 - .",
				"0 - . 1 2 .",
				"0 - . -1 - .",
				"0 - . -1 - .",
				"0 - . -1 - .",
				"0 - . . . -1?",
			]
		)
	)
	tuba.chordal().wet(0.12).dragging(0.016)
	var chop: MusicPart = (
		MusicPart
		. of(
			&"banjo",
			0,
			0.4,
			[
				". . 1+2+3 . . 1+2+3",
				". . 1+2+3 . . 1+2+3?",
				". . 1+2+3 . . 1+2+3",
				". . 1+2+3 . 2? 1+2+3",
			]
		)
	)
	chop.chordal().placed(0.35).wet(0.2)
	return MusicLayer.of(&"bed", [tuba, chop])


static func _bells() -> MusicLayer:
	var part: MusicPart = (
		MusicPart
		. of(
			&"xylophone",
			1,
			0.55,
			[
				"3 . 2 3 . 4",
				"5 . 4 3 . .",
				"3 . 4 5 . 4",
				"3 . . 3? 3? 3",
				"3 . 2 3 . 4",
				"5 . 4 5 . .",
				"4 . 3 2 . 3",
				"3 3? 3 . . .",
			]
		)
	)
	part.chordal().placed(0.4).wet(0.3)
	return MusicLayer.of(&"bells", [part], true, 0.0)


static func _drums() -> MusicLayer:
	var foot: MusicPart = MusicPart.of(
		&"thump", 0, 0.5, ["0! . . 0 . .", "0! . . 0 . 0?", "0! . . 0 . .", "0! . . 0 0? ."]
	)
	foot.wet(0.1)
	var spoons: MusicPart = (
		MusicPart
		. of(
			&"wood",
			2,
			0.3,
			[
				". . 4 . . 4",
				". . 4 . 4? 4",
				". . 4 . . 4",
				". . 4 6? 4? 4",
				". . 4 . . 4",
				". . 4 . 4? 4",
				". . 4 . . 4",
				"6 4? 4? 6 . .",
			]
		)
	)
	spoons.wet(0.2)
	var shaker: MusicPart = MusicPart.of(&"shaker", 0, 0.34, ["0 0? 0? 0 0? 0"])
	shaker.wet(0.08)
	return MusicLayer.of(&"drums", [foot, spoons, shaker], false, 0.0)


## White water: rolling toms, a squeezebox that will not let go and a xylophone in a hurry.
static func _rapids() -> MusicLayer:
	var toms: MusicPart = MusicPart.of(
		&"tom", 0, 0.36, ["0! 2? 2? 4 2? 2?", "0! 2? 4 0 2 4", "0! 2? 2? 4 2? 2?", "5 4 2 0! 0 0"]
	)
	toms.wet(0.2)
	var push: MusicPart = MusicPart.of(
		&"reed", -1, 0.13, ["0+2 0+2? 0+2? 0+2 0+2? 0+2?", "0+2 0+2? 0+2? 0+2 . 0+3"]
	)
	push.chordal().wet(0.15)
	var run: MusicPart = MusicPart.of(
		&"marimba", 1, 0.34, ["0 1 2 3 2 1", "2 1 0 1 2 3", "0 2 1 3 2 4", "5 4 3 2 1 0"]
	)
	run.chordal().wet(0.25)
	return MusicLayer.of(&"rapids", [toms, push, run], false, 0.0)
