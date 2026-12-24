class_name TuneWhirls
extends RefCounted
## "corkscrew", Corkscrew Run: ten steps in a bar, three and two and three and two, so it leans to
## one side all the time and still arrives with every stroke. E minor. Second half: the eye of the
## whirl, long and calm, and then round again.

const A: PackedStringArray = [
	"0 - 2 4 - 2 - 4 7 -",
	"4 - 2 0 - -1 - 0 2 -",
	"3 - 5 7 - 5 - 7 10 -",
	"7 - 5 3 - 1 - 3 5 -",
	"5 - 7 9 - 7 - 5 4 -",
	"6 - 8 10 - 8 - 6 5 -",
	"7 - 4 2 - 4 - 2 0 -",
	"1 - - 4 - . . . . .",
]
const A_ROOTS: PackedInt32Array = [0, 0, 3, 3, -2, -1, 0, 4]
const B: PackedStringArray = [
	"9 9 . 8 6 . 4 . 6 .",
	"4 - - 6 - - - . . .",
	"8 8 . 6 5 . 3 . 5 .",
	"3 - - 1 - - - . . .",
	"10 10 . 9 7 . 5 . 7 .",
	"5 - - 7 - 10 - - . .",
	"11 . 8 6 . 8 . 6 4 .",
	"6 - - 4 - - - . . .",
]
const B_ROOTS: PackedInt32Array = [2, 2, -1, -1, 3, 3, 4, 4]
const SPIN: PackedStringArray = [
	"0 2 4 7 4 2 4 7 4 2",
	"0 2 4 7 4 2 . . . .",
	"-2 0 2 5 2 0 2 5 2 0",
	"-2 0 2 5 2 0 . . . .",
	"3 5 7 10 7 5 7 10 7 5",
	"3 5 7 10 7 5 . . . .",
	"4 6 8 11 8 6 8 11 8 6",
	"11 - - 8 - 6 - 4 . .",
]
## The same whirl from the other side: it turns down now.
const SPIN_DOWN: PackedStringArray = [
	"11 9 7 4 . 9 7 4 2 .",
	"7 - - 4 - - 2 - . .",
	"9 7 5 2 . 7 5 2 0 .",
	"5 - - 2 - - 0 - . .",
	"12 10 7 5 . 10 7 5 3 .",
	"10 - - 7 - - 5 - . .",
	"8 6 4 . 8 6 4 . 8 6",
	"11 - - - 8 - - - . .",
]
const SPIN_ROOTS: PackedInt32Array = [0, 0, -2, -2, 3, 3, 4, 4]
const C: PackedStringArray = [
	"9 - - - - 7 - - - -",
	"5 - - - - 7 - - 8 -",
	"9 - - - - 6 - - - -",
	"4 - - - - - - - . .",
	"8 - - - - 6 - - - -",
	"3 - - - - 5 - - 6 -",
	"7 - - - - 4 - - - -",
	"6 - - - - - - - . .",
]
const C_ROOTS: PackedInt32Array = [-2, -2, 2, 2, -1, -1, 0, 4]
const D: PackedStringArray = [
	"7 . 7 5 . 7 . 5 3 .",
	"8 . 8 6 . 8 . 6 4 .",
	"9 . 9 7 . 9 . 7 4 .",
	"2 . 4 7 . . . . . .",
	"10 . 10 7 . 10 . 7 5 .",
	"11 . 11 8 . 11 . 8 6 .",
	"12 - - 9 - 7 - 5 . .",
	"4 - - 6 - 8 - 4 . .",
]
const D_ROOTS: PackedInt32Array = [3, 4, 0, 0, 3, 4, -2, 4]


static func make(id: StringName) -> MusicTheme:
	var melody: PackedStringArray = (
		RiverTune
		. lines(
			[
				A,
				RiverTune.ending(A, ["8 - 6 4 - 1 - 3 1 -", "0 - - 0 - . . . . ."]),
				B,
				RiverTune.ending(A, ["8 - 6 4 - 6 - 4 1 -", "0 - - - - . . 0? . ."]),
				SPIN,
				C,
				RiverTune.ending(C, ["8 - - - - 6 - - 4 -", "7 - - - - - - - . ."]),
				D,
				RiverTune.ending(C, ["6 - - - - 4 - - 1 -", "0 - - - - - - - . ."]),
				SPIN_DOWN,
			]
		)
	)
	var home: PackedInt32Array = RiverTune.ending_roots(A_ROOTS, [4, 0])
	var chords: PackedInt32Array = (
		RiverTune
		. roots(
			[
				A_ROOTS,
				home,
				B_ROOTS,
				home,
				SPIN_ROOTS,
				C_ROOTS,
				RiverTune.ending_roots(C_ROOTS, [4, 0]),
				D_ROOTS,
				RiverTune.ending_roots(C_ROOTS, [4, 0]),
				SPIN_ROOTS,
			]
		)
	)
	var theme: MusicTheme = RiverTune.begin(id, 40, MusicTheme.MINOR, 10, chords)
	theme.room = 1.2
	var box: MusicPart = MusicPart.of(&"reed", 1, 0.45, melody)
	box.placed(-0.2, 0.6).wet(0.3)
	var wood: MusicPart = MusicPart.of(&"marimba", 1, 1.0, melody)
	wood.wet(0.3)
	theme.layers = [
		_bed(),
		MusicLayer.of(&"tune", [box]),
		MusicLayer.of(&"second", [wood], false, 0.0),
		_bells(),
		_drums(),
		_rapids(),
		RiverTune.quiet(&"marimba", 1, 0.55, melody, 10),
	]
	RiverTune.mix(theme, [1.0, 1.91, 0.59, 0.78, 1.05, 0.94, 0.85])
	return theme


static func _bed() -> MusicLayer:
	var tuba: MusicPart = MusicPart.of(
		&"tuba",
		0,
		1.0,
		[
			"0 - . . . 2 - . . .",
			"0 - . . . -1 - . . .",
			"0 - . . . 2 - . . .",
			"0 - . -1 - 0 . . . ."
		]
	)
	tuba.chordal().wet(0.12)
	var chop: MusicPart = MusicPart.of(
		&"banjo", 1, 0.36, [". . . 0+1+2 . . . . 0+1+2 .", ". . . 0+1+2 . . . . 0+1+2 1?"]
	)
	chop.chordal().placed(0.35).wet(0.25)
	return MusicLayer.of(&"bed", [tuba, chop])


static func _bells() -> MusicLayer:
	var part: MusicPart = MusicPart.of(
		&"xylophone",
		1,
		0.45,
		[
			"3 . 4 5 . 6 . 5 4 .",
			"6 . 5 4 . 3 . . . .",
			"3 4 5 . . 3 4 5 . .",
			"5 . 4 3 . . . 3? . ."
		]
	)
	part.chordal().placed(0.4).wet(0.35)
	return MusicLayer.of(&"bells", [part], true, 0.0)


static func _drums() -> MusicLayer:
	var foot: MusicPart = MusicPart.of(
		&"thump", 0, 0.5, ["0! . . . . 0 . . . .", "0! . . . . 0 . . 0? ."]
	)
	foot.wet(0.1)
	var sticks: MusicPart = MusicPart.of(
		&"wood", 0, 0.32, [". . . 4 . . . . 4 .", ". . . 4 . . . . 4 6?"]
	)
	sticks.wet(0.2)
	var shaker: MusicPart = MusicPart.of(&"shaker", 0, 0.34, ["0 0? 0? 0 0? 0 0? 0? 0 0?"])
	shaker.wet(0.08)
	return MusicLayer.of(&"drums", [foot, sticks, shaker], false, 0.0)


static func _rapids() -> MusicLayer:
	var toms: MusicPart = MusicPart.of(
		&"tom", 0, 0.36, ["0! . 2? 4 . 0! . 2? 4 .", "0! . 2? 4 2 0! 2 4 5 4"]
	)
	toms.wet(0.25)
	var push: MusicPart = MusicPart.of(&"reed", 0, 0.12, ["0+2 - . 0+2? . 0+2 - . 0+3? ."])
	push.chordal().wet(0.15)
	var run: MusicPart = MusicPart.of(
		&"marimba", 1, 0.3, ["0 1 2 3 4 5 4 3 2 1", "5 4 3 2 1 0 1 2 3 4"]
	)
	run.chordal().wet(0.25)
	return MusicLayer.of(&"rapids", [toms, push, run], false, 0.0)
