class_name TuneThunder
extends RefCounted
## "downhill", Thunder Falls: everything runs, and the bass counts three, three, two. A minor.
## Second half: the melody lets go and glides in long tones, as if it had just gone over the edge.

const A: PackedStringArray = [
	"7 - . 4 - . 2 4",
	"7 - . 8 - . 7 4",
	"5 - . 7 - . 9 7",
	"5 - . 4 - . 2 .",
	"6 - . 8 - . 10 8",
	"6 - . 5 - . 3 1",
	"2 - . 4 - . 7 4",
	"6 - . 4 - . . .",
]
const A_ROOTS: PackedInt32Array = [0, 0, -2, -2, -1, -1, 0, 4]
const B: PackedStringArray = [
	"10 10 . 10 9 . 7 .",
	"5 5 . 7 5 . 3 .",
	"9 9 . 9 8 . 7 .",
	"4 4 . 7 4 . 2 .",
	"9 9 . 9 7 . 5 .",
	"7 7 . 5 3 . 5 .",
	"8 - . 8 - . 6 8",
	"11 - - - - - . .",
]
const B_ROOTS: PackedInt32Array = [3, 3, 0, 0, -2, -2, 4, 4]
const DROP: PackedStringArray = [
	"9 - 7 - 4 - 2 -",
	"0 - - - . . . .",
	"",
	"",
	"9 - 7 - 5 - 2 -",
	"-2 - - - . . . .",
	"",
	"4 4 . 4 4 . 4 6",
]
const DROP_ROOTS: PackedInt32Array = [0, 0, 0, 0, -2, -2, 4, 4]
const C: PackedStringArray = [
	"9 - - - 6 - 4 -",
	"6 - - 9 - - 11 -",
	"10 - - - 8 - 6 -",
	"8 - - 6 - - 3 -",
	"7 - - - 5 - 3 -",
	"5 - - 7 - - 10 -",
	"9 - - 7 - - 4 -",
	"6 - - - - - 8 -",
]
const C_ROOTS: PackedInt32Array = [2, 2, -1, -1, 3, 3, 0, 4]
const D: PackedStringArray = [
	"5 7 9 7 5 7 9 7",
	"6 8 10 8 6 8 10 8",
	"7 9 11 9 7 9 11 9",
	"7 . 4 . 2 . 0 .",
	"5 7 9 7 5 7 9 12",
	"13 . 10 . 8 . 6 .",
	"4 8 6 11 8 13 11 8",
	"8 . . 8 . . 8 .",
]
const D_ROOTS: PackedInt32Array = [-2, -1, 0, 0, -2, -1, 4, 4]
const TURN: PackedStringArray = [
	"",
	". . . . . . 4? 2?",
	"0 - - . . . . .",
	"",
	". . . . . . 6? 5?",
	"3 - - . . . . .",
	"4 - . 6 - . 8 -",
	"11 - . . . . 4? 5?",
]
const TURN_ROOTS: PackedInt32Array = [0, 0, -2, -2, -1, -1, 4, 4]


static func make(id: StringName) -> MusicTheme:
	var melody: PackedStringArray = (
		RiverTune
		. lines(
			[
				A,
				RiverTune.ending(A, ["8 - . 6 - . 4 1", "0 - . . . . 4? 5?"]),
				B,
				RiverTune.ending(A, ["8 - . 6 - . 3 1", "0 - . 0 - . . ."]),
				DROP,
				C,
				RiverTune.ending(C, ["8 - - 6 - - 4 -", "7 - - - - - . ."]),
				D,
				RiverTune.ending(C, ["8 - - 10 - - 8 -", "7 - - - - - . ."]),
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
				RiverTune.ending_roots(A_ROOTS, [-1, 0]),
				DROP_ROOTS,
				C_ROOTS,
				RiverTune.ending_roots(C_ROOTS, [4, 0]),
				D_ROOTS,
				RiverTune.ending_roots(C_ROOTS, [-1, 0]),
				TURN_ROOTS,
			]
		)
	)
	var theme: MusicTheme = RiverTune.begin(id, 45, MusicTheme.MINOR, 8, chords)
	var string: MusicPart = MusicPart.of(&"pluck", 1, 0.95, melody)
	string.placed(-0.25).wet(0.3)
	var box: MusicPart = MusicPart.of(&"reed", 1, 0.5, melody)
	box.wet(0.25).dragging(0.01)
	theme.layers = [
		_bed(),
		MusicLayer.of(&"tune", [string]),
		MusicLayer.of(&"second", [box], false, 0.0),
		_bells(),
		_drums(),
		_rapids(),
		RiverTune.quiet(&"pluck", 0, 0.7, melody, 8),
	]
	RiverTune.mix(theme, [1.0, 1.27, 3.14, 1.88, 1.4, 1.67, 1.58])
	return theme


static func _bed() -> MusicLayer:
	var low: MusicPart = MusicPart.of(
		&"bass",
		0,
		1.0,
		["0 - . 0 - . 0 -", "0 - . 2 - . 0 -", "0 - . 0 - . 0 -", "0 - . 2 - . 3 2"]
	)
	low.chordal().wet(0.1)
	var run: MusicPart = MusicPart.of(&"marimba", 0, 0.42, ["0 2 3 0 2 3 0 2", "0 2 3 0 2 3 4 3"])
	run.chordal().placed(0.35).wet(0.2)
	return MusicLayer.of(&"bed", [low, run])


static func _bells() -> MusicLayer:
	var part: MusicPart = MusicPart.of(
		&"xylophone",
		1,
		0.5,
		["3 . . 4 . . 5 .", "5 . . 4 . . 3 .", "3 . . 4 . . 5 4", "3 . . 3 . . 3 ."]
	)
	part.chordal().placed(0.4).wet(0.3)
	return MusicLayer.of(&"bells", [part], true, 0.0)


static func _drums() -> MusicLayer:
	var foot: MusicPart = MusicPart.of(&"thump", 0, 0.5, ["0! . . 0 . . 0 .", "0! . . 0 . . 0 0?"])
	foot.wet(0.1)
	var skin: MusicPart = MusicPart.of(&"tom", 0, 0.24, [". . 5 . . 5 . .", ". . 5 . . 5 . 7?"])
	skin.wet(0.2)
	var brush: MusicPart = MusicPart.of(&"brush", 0, 0.42, ["0? 0? 0 0? 0? 0 0? 0"])
	brush.wet(0.08)
	return MusicLayer.of(&"drums", [foot, skin, brush], false, 0.0)


static func _rapids() -> MusicLayer:
	var toms: MusicPart = MusicPart.of(
		&"tom", 0, 0.38, ["0! 0? 2 0! 0? 2 4 2", "0! 0? 2 0! 4 2 0 -2"]
	)
	toms.wet(0.25)
	var push: MusicPart = MusicPart.of(&"reed", -1, 0.13, ["0+2 - . 0+2 - . 0+3 -"])
	push.chordal().wet(0.15)
	return MusicLayer.of(&"rapids", [toms, push], false, 0.0)
