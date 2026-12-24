class_name TuneGravel
extends RefCounted
## "postbag", Gravel Gorge: a banjo with a hat too big for it walks between the walls and hears
## itself come back. G mixolydian, a swagger in eight. Second half: the
## squeezebox sings, the feet stamp.

const A: PackedStringArray = [
	"0 2 4 . 7 - 4 .",
	"5 4 2 . 4 - . .",
	"1 3 6 . 8 - 6 .",
	"5 3 1 . 3 - . .",
	"0 2 4 . 7 - 9 .",
	"10 - 9 7 5 - 7 .",
	"8 6 5 3 1 - 3 .",
	"2 - 0 . . . 4? .",
]
const A_ROOTS: PackedInt32Array = [0, 0, -1, -1, 0, 3, -1, 0]
const B: PackedStringArray = [
	"10 . 10 9 7 . 5 .",
	"7 . 7 5 3 . . .",
	"9 . 9 7 4 . 7 .",
	"4 . 4 2 0 . . .",
	"8 . 8 6 3 . 6 .",
	"5 3 1 . -1 . 1 3",
	"4 . 6 . 8 . 6 8",
	"11 - - 8 4 . . .",
]
const B_ROOTS: PackedInt32Array = [3, 3, 0, 0, -1, -1, 4, 4]
## The gorge answers.
const ECHO: PackedStringArray = [
	"0 2 4 7 . . . .",
	"0? 2? 4? 7? . . . .",
	"-1 1 3 6 . . . .",
	"-1? 1? 3? 6? . . . .",
	"3 5 7 10 . . . .",
	"3? 5? 7? 10? . . . .",
	"4 . 6 . 8 . 11 .",
	"11? . . . . . . .",
]
const ECHO_ROOTS: PackedInt32Array = [0, 0, -1, -1, 3, 3, 4, 4]
const C: PackedStringArray = [
	"7 - - 9 10 - 9 -",
	"7 - 5 - 3 - . .",
	"4 - - 7 9 - 7 -",
	"4 - 2 - 4 - . .",
	"5 - - 8 10 - 8 -",
	"12 - 10 - 8 - 5 -",
	"6 - 8 - 10 - 8 -",
	"9 - - - . . . .",
]
const C_ROOTS: PackedInt32Array = [3, 3, 0, 0, 1, 1, -1, 0]
const D: PackedStringArray = [
	"6 6 . 8 . 6 3 .",
	"1 1 . 3 . 1 -1 .",
	"7 7 . 10 . 7 5 .",
	"3 3 . 5 . 7 5 .",
	"9 9 . 11 . 9 7 .",
	"4 4 . 7 . 4 2 .",
	"8 . 6 . 4 . 6 .",
	"8 8 8 . 11 . . .",
]
const D_ROOTS: PackedInt32Array = [-1, -1, 3, 3, 0, 0, 4, 4]
const TURN: PackedStringArray = [
	"",
	". . . . 4? . 7? .",
	"",
	". . . . 3? . 6? .",
	"",
	". . 4? . 7? . . .",
	"8 - 7 - 6 - 5 -",
	"4 - - - . . 4? .",
]
const TURN_ROOTS: PackedInt32Array = [0, 0, -1, -1, 0, 0, 4, 4]


static func make(id: StringName) -> MusicTheme:
	var melody: PackedStringArray = (
		RiverTune
		. lines(
			[
				A,
				RiverTune.ending(A, ["8 - 6 4 6 - 8 .", "7 - . 7? 7 - . ."]),
				B,
				RiverTune.ending(A, ["8 6 5 3 1 - -1 .", "0 - . 0? 0 - . ."]),
				ECHO,
				C,
				RiverTune.ending(C, ["8 - 6 - 3 - 1 -", "0 - - - - - . ."]),
				D,
				RiverTune.ending(C, ["10 - 8 - 6 - 3 -", "7 - - - - - . ."]),
				TURN,
			]
		)
	)
	var chords: PackedInt32Array = (
		RiverTune
		. roots(
			[
				A_ROOTS,
				RiverTune.ending_roots(A_ROOTS, [4, 0]),
				B_ROOTS,
				A_ROOTS,
				ECHO_ROOTS,
				C_ROOTS,
				C_ROOTS,
				D_ROOTS,
				C_ROOTS,
				TURN_ROOTS,
			]
		)
	)
	var theme: MusicTheme = RiverTune.begin(id, 43, MusicTheme.MIXOLYDIAN, 8, chords)
	theme.room = 1.5
	var string: MusicPart = MusicPart.of(&"banjo", 1, 0.95, melody)
	string.placed(-0.3).wet(0.35)
	var box: MusicPart = MusicPart.of(&"reed", 1, 0.5, melody)
	box.wet(0.3).dragging(0.014)
	theme.layers = [
		_bed(),
		MusicLayer.of(&"tune", [string]),
		MusicLayer.of(&"second", [box], false, 0.0),
		_bells(),
		_drums(),
		_rapids(),
		RiverTune.quiet(&"pluck", 1, 0.6, melody, 8),
	]
	RiverTune.mix(theme, [1.0, 1.34, 2.08, 0.62, 1.08, 1.19, 1.1])
	return theme


## A bass that walks, and a string that scratches behind the beat.
static func _bed() -> MusicLayer:
	var walk: MusicPart = MusicPart.of(
		&"bass",
		0,
		1.0,
		["0 - . . 2 - . .", "0 - . . 2 - 1 .", "0 - . . 2 - . .", "3 - 2 . 1 . . ."]
	)
	walk.chordal().wet(0.12)
	var scratch: MusicPart = MusicPart.of(
		&"pluck", 0, 0.42, [". . 1+2+3 . . . 1+2+3 .", ". . 1+2+3 . . . 1+2+3 2?"]
	)
	scratch.chordal().placed(0.35).wet(0.2)
	return MusicLayer.of(&"bed", [walk, scratch])


static func _bells() -> MusicLayer:
	var part: MusicPart = MusicPart.of(
		&"marimba",
		1,
		0.6,
		["3 . 4 3 . 5 . 4", ". 3 . 4 . 5 4 3", "5 . 4 5 . 3 . 4", "3 . 3 . 3 4 . ."]
	)
	part.chordal().placed(0.4).wet(0.3)
	return MusicLayer.of(&"bells", [part], true, 0.0)


## Boots, a horse that is not there and a tambourine made of nails.
static func _drums() -> MusicLayer:
	var boots: MusicPart = MusicPart.of(&"thump", 0, 0.5, ["0! . . . 0 . . .", "0! . . . 0 . 0? ."])
	boots.wet(0.1)
	var hooves: MusicPart = MusicPart.of(
		&"wood", 0, 0.32, [". . 0 3? . . 0 .", ". . 0 3? . 3? 0 3?"]
	)
	hooves.wet(0.3)
	var nails: MusicPart = MusicPart.of(&"shaker", 0, 0.34, [". . 0 . . . 0 0?"])
	nails.wet(0.1)
	return MusicLayer.of(&"drums", [boots, hooves, nails], false, 0.0)


static func _rapids() -> MusicLayer:
	var toms: MusicPart = MusicPart.of(&"tom", 0, 0.36, ["0! . 2? 0 . 2? 4 .", "0! . 2? 0 4 2 0 0"])
	toms.wet(0.25)
	var push: MusicPart = MusicPart.of(&"reed", -1, 0.13, ["0+2 . 0+2? . 0+2 . 0+2? 0+3"])
	push.chordal().wet(0.15)
	var run: MusicPart = MusicPart.of(&"banjo", 0, 0.4, ["0 1 2 3 2 3 2 1", "3 2 1 2 3 4 3 2"])
	run.chordal().wet(0.25)
	return MusicLayer.of(&"rapids", [toms, push, run], false, 0.0)
