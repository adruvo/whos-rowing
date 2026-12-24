class_name TuneFloes
extends RefCounted
## "icebell", Icebell Inlet: doors of ice that open and shut, so it is a waltz. F lydian, three
## beats of three. Second half: a string skates in small circles, then one tone has the whole bay
## for itself.

const A: PackedStringArray = [
	"7 - - - - - 4 - -",
	"9 - - 7 - - 4 - -",
	"8 - - - - - 5 - -",
	"10 - - 8 - - 5 - -",
	"11 - - 9 - - 7 - -",
	"9 - - - - 8 7 - -",
	"8 - - 5 - - 3 - -",
	"4 - - - - - . . .",
]
const A_ROOTS: PackedInt32Array = [0, 0, 1, 1, 0, -2, 1, 4]
const B: PackedStringArray = [
	"5 - 7 9 - - 12 - -",
	"11 - 9 7 - - 5 - -",
	"4 - 6 9 - - 11 - -",
	"9 - 8 6 - - 4 - -",
	"5 - 8 10 - - 12 - -",
	"10 - 8 5 - - 3 - -",
	"4 - 6 8 - - 11 - -",
	"11? - - 11? - - . . .",
]
const B_ROOTS: PackedInt32Array = [-2, -2, 2, 2, 1, 1, 4, 4]
## A clock under the ice.
const CLOCK: PackedStringArray = [
	"7 . . 11 . . 9 . .",
	"",
	"8 . . 12 . . 10 . .",
	"",
	"7 . . 4 . . 2 . .",
	"",
	"5 . . 3 . . 1 . .",
	"",
]
## The clock again, a little late.
const CLOCK_LATE: PackedStringArray = [
	"4 . . 2 . . 9 . .",
	"7 - - - - - . . .",
	"5 . . 3 . . 10 . .",
	"",
	"9 . . 11 . . 7 . .",
	"",
	"8 . . 5 . . 3 . .",
	"8 - - - - - . . .",
]
const CLOCK_ROOTS: PackedInt32Array = [0, 0, 1, 1, 0, 0, 1, 1]
const C: PackedStringArray = [
	"4 5 4 2 - 4 7 - -",
	"5 6 5 3 - 5 8 - -",
	"7 8 7 4 - 7 9 - -",
	"8 - - 5 - - . . .",
	"9 10 9 7 - 5 7 - -",
	"8 9 8 5 - 3 5 - -",
	"4 - 2 4 - 7 9 - -",
	"8 - - 6 - - . . .",
]
const C_ROOTS: PackedInt32Array = [0, 1, 0, 1, -2, 1, 0, 4]
const D: PackedStringArray = [
	"9 - - - - - 8 - 6",
	"4 - - - - - . . .",
	"7 - - - - - 9 - 7",
	"5 - - - - - . . .",
	"8 - - - - - 10 - 8",
	"5 - - - - - 3 - 5",
	"4 - - 6 - - 8 - -",
	"11 - - - - - . . .",
]
const D_ROOTS: PackedInt32Array = [2, 2, -2, -2, 1, 1, 4, 4]


static func make(id: StringName) -> MusicTheme:
	var melody: PackedStringArray = (
		RiverTune
		. lines(
			[
				A,
				RiverTune.ending(A, ["6 - - 8 - - 11 - -", "7 - - - - - . . ."]),
				B,
				RiverTune.ending(A, ["8 - - 6 - - 4 - -", "0 - - - - - . . ."]),
				CLOCK,
				C,
				RiverTune.ending(C, ["6 - 4 6 - 8 6 - 4", "7 - - - - - . . ."]),
				D,
				RiverTune.ending(C, ["8 - 6 4 - 6 4 - 1", "0 - - - - - . . ."]),
				CLOCK_LATE,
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
				CLOCK_ROOTS,
				C_ROOTS,
				RiverTune.ending_roots(C_ROOTS, [4, 0]),
				D_ROOTS,
				RiverTune.ending_roots(C_ROOTS, [4, 0]),
				CLOCK_ROOTS,
			]
		)
	)
	var theme: MusicTheme = RiverTune.begin(id, 41, RiverTune.LYDIAN, 9, chords)
	theme.room = 2.2
	var ice: MusicPart = MusicPart.of(&"bell", 1, 0.55, melody)
	ice.placed(-0.2).wet(0.5)
	var string: MusicPart = MusicPart.of(&"pluck", 1, 0.95, melody)
	string.wet(0.45).dragging(0.012)
	theme.layers = [
		_bed(),
		MusicLayer.of(&"tune", [ice]),
		MusicLayer.of(&"second", [string], false, 0.0),
		_bells(),
		_drums(),
		_rapids(),
		RiverTune.quiet(&"bell", 1, 0.3, melody, 9),
	]
	RiverTune.mix(theme, [1.0, 0.56, 0.93, 1.21, 1.47, 1.3, 1.03])
	return theme


static func _bed() -> MusicLayer:
	var low: MusicPart = MusicPart.of(
		&"bass",
		0,
		1.0,
		["0 - - - - - . . .", "0 - - - - - 2 - -", "0 - - - - - . . .", "2 - - - - - . . ."]
	)
	low.chordal().wet(0.2)
	var chord: MusicPart = MusicPart.of(
		&"pluck", 1, 0.36, [". . . 0+1+2 . . 0+1+2 . .", ". . . 0+1+2 . . 1+2+3 . 1?"]
	)
	chord.chordal().placed(0.35).wet(0.35)
	var frost: MusicPart = MusicPart.of(&"pad", 0, 0.14, ["1+2 -*"])
	frost.chordal().placed(0.0, 1.0).wet(0.4)
	return MusicLayer.of(&"bed", [low, chord, frost])


static func _bells() -> MusicLayer:
	var part: MusicPart = MusicPart.of(
		&"xylophone",
		1,
		0.42,
		["3 . 4 5 . 4 3 . 4", "5 . 4 3 . . 3 . .", "4 . 5 6 . 5 4 . 3", "3 . . 4? . . 5? . ."]
	)
	part.chordal().placed(0.4).wet(0.5)
	return MusicLayer.of(&"bells", [part], true, 0.0)


## A sledge: a soft foot, small bells of wood on the two light beats, runners in the snow.
static func _drums() -> MusicLayer:
	var foot: MusicPart = MusicPart.of(
		&"thump", 0, 0.5, ["0! . . . . . . . .", "0! . . . . . 0? . ."]
	)
	foot.wet(0.12)
	var sticks: MusicPart = MusicPart.of(
		&"wood", 0, 0.26, [". . . 7 . . 7 . .", ". . . 7 . . 7 . 9?"]
	)
	sticks.wet(0.35)
	var runners: MusicPart = MusicPart.of(&"brush", 0, 0.4, ["0 . . 0? . 0? 0? . 0?"])
	runners.wet(0.1)
	return MusicLayer.of(&"drums", [foot, sticks, runners], false, 0.0)


static func _rapids() -> MusicLayer:
	var toms: MusicPart = MusicPart.of(
		&"tom", 0, 0.36, ["0! . 0? 3 . 0? 3 . 0?", "0! . 0? 3 . 5 3 2 0"]
	)
	toms.wet(0.3)
	var push: MusicPart = MusicPart.of(&"reed", 0, 0.1, ["0+2 - . 0+2? . . 0+2? . ."])
	push.chordal().wet(0.2)
	var run: MusicPart = MusicPart.of(
		&"marimba", 1, 0.34, ["0 1 2 3 2 1 2 3 4", "5 4 3 4 3 2 3 2 1"]
	)
	run.chordal().wet(0.3)
	return MusicLayer.of(&"rapids", [toms, push, run], false, 0.0)
