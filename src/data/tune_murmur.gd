class_name TuneMurmur
extends RefCounted
## "lantern", Murmur Marsh: somebody holds a light and nobody is sure. D dorian, four slow beats, a
## kalimba that drips, long tones and frogs. Second half: a squeezebox somewhere in the fog.

const A: PackedStringArray = [
	"4 - - 2 . 0 1 2",
	"4 - - - . . 7? .",
	"5 - - 3 . 4 5 7",
	"5 - - - . . . .",
	"4 - 2 - 0 - 2 4",
	"3 - - 4 . 3 1 -1",
	"5 - 3 - 0? - 1 3",
	"2 - - 0 - - . .",
]
const A_ROOTS: PackedInt32Array = [0, 0, 3, 3, 0, -1, 3, 0]
const B: PackedStringArray = [
	"6 - - 4 . 6 7 8",
	"9 - - 8 6 - 4 .",
	"8 - - 6 . 8 6 5",
	"6 - - - . . 3? 5?",
	"7 - - 5 . 7 8 10",
	"9 - 7 - 5 - 3 .",
	"6 - - 4 . 3 4 6",
	"8 - - - - - . .",
]
const B_ROOTS: PackedInt32Array = [2, 2, -1, -1, 3, 3, 4, 4]
## Only the marsh, and a call from the other bank.
const DRIPS: PackedStringArray = [
	"", ". . . . 4 - 5 -", "4 - - - . . . .", "", "", ". . . . 2 - 3 -", "1 - - - . . . .", ""
]
const DRIPS_ROOTS: PackedInt32Array = [0, 0, 0, 0, -1, -1, 0, 0]
const C: PackedStringArray = [
	"7 - - - 8 - 7 -",
	"5 - - 7 - - . .",
	"4 - - - 5 - 4 -",
	"2 - - 4 - - . .",
	"3 - - - 5 - 7 -",
	"8 - - - 10 - 8 -",
	"6 - 8 - 6 - 4 -",
	"7 - - - - - . .",
]
const C_ROOTS: PackedInt32Array = [3, 3, 0, 0, 3, 1, 4, 0]
const D: PackedStringArray = [
	". 1 3 . 6 - 3 .",
	". 0 2 . 4 - 2 .",
	". 1 3 . 8 - 6 .",
	". 2 4 . 7 - 4 .",
	". 4 6 . 9 - 6 .",
	". 5 7 . 10 - 7 .",
	"11 - - 8 - - 6 -",
	"4 - - - . . . .",
]
const D_ROOTS: PackedInt32Array = [-1, 0, -1, 0, 2, 3, 4, 4]


static func make(id: StringName) -> MusicTheme:
	var melody: PackedStringArray = (
		RiverTune
		. lines(
			[
				A,
				RiverTune.ending(A, ["4 - 6 - 8 - 6 4", "7 - - - . . . ."]),
				B,
				RiverTune.ending(A, ["6 - 4 - 1 - -1 1", "0 - - - - - . ."]),
				DRIPS,
				C,
				RiverTune.ending(C, ["6 - 5 - 3 - 1 -", "0 - - - - - . ."]),
				D,
				RiverTune.ending(C, ["6 - 8 - 5 - 3 -", "4 - - - . . 2? ."]),
				DRIPS,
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
				DRIPS_ROOTS,
				C_ROOTS,
				RiverTune.ending_roots(C_ROOTS, [-1, 0]),
				D_ROOTS,
				RiverTune.ending_roots(C_ROOTS, [-1, 0]),
				DRIPS_ROOTS,
			]
		)
	)
	var theme: MusicTheme = RiverTune.begin(id, 50, MusicTheme.DORIAN, 8, chords)
	theme.room = 2.0
	var drips: MusicPart = MusicPart.of(&"kalimba", 1, 0.62, melody)
	drips.placed(-0.15).wet(0.5)
	var far: MusicPart = MusicPart.of(&"reed", 0, 0.5, melody)
	far.wet(0.6).dragging(0.02)
	theme.layers = [
		_bed(),
		MusicLayer.of(&"tune", [drips]),
		MusicLayer.of(&"second", [far], false, 0.0),
		_bells(),
		_drums(),
		_rapids(),
		RiverTune.quiet(&"kalimba", 1, 0.45, melody, 8),
	]
	RiverTune.mix(theme, [1.0, 0.7, 1.19, 1.27, 1.32, 1.11, 0.88])
	return theme


static func _bed() -> MusicLayer:
	var low: MusicPart = MusicPart.of(
		&"bass",
		-1,
		1.0,
		["0 - - - . . 2? -", "0 - - - - - . .", "0 - - . 2 - - .", "0 - - - . 1? . ."]
	)
	low.chordal().wet(0.15)
	var mist: MusicPart = MusicPart.of(&"drone", 0, 0.2, ["0+2 -*"])
	mist.chordal().placed(0.0, 1.0).wet(0.4)
	var comp: MusicPart = MusicPart.of(&"marimba", 0, 0.42, [". . 1 . . 2 . .", ". . 1 . . 3 . 2?"])
	comp.chordal().placed(0.4).wet(0.35)
	return MusicLayer.of(&"bed", [low, mist, comp])


static func _bells() -> MusicLayer:
	var part: MusicPart = MusicPart.of(
		&"bell",
		1,
		0.34,
		["3 . . 4 . . 5 .", ". . 4 . . . 3 .", "5 . . 4 . . 3 .", ". . 2? . 3 . . ."]
	)
	part.chordal().placed(0.45).wet(0.6)
	return MusicLayer.of(&"bells", [part], true, 0.0)


## Brushes, a heartbeat and two frogs who do not agree.
static func _drums() -> MusicLayer:
	var heart: MusicPart = MusicPart.of(
		&"thump", 0, 0.5, ["0! . . . 0? . . .", "0! . . . . . . 0?"]
	)
	heart.wet(0.15)
	var frogs: MusicPart = MusicPart.of(
		&"wood",
		-1,
		0.34,
		[". . . . -4 . . -4?", ". . . . 1 . . .", ". . . . -4 . -4? .", ". . 1? . 1 . . ."]
	)
	frogs.wet(0.4)
	var brush: MusicPart = MusicPart.of(&"brush", 0, 0.4, ["0? . 0 . 0? . 0 ."])
	brush.wet(0.1)
	return MusicLayer.of(&"drums", [heart, frogs, brush], false, 0.0)


static func _rapids() -> MusicLayer:
	var toms: MusicPart = MusicPart.of(
		&"tom", 0, 0.36, ["0! . 0? 2 . 0? 2? .", "0! . 0? 2 . 4 2 0"]
	)
	toms.wet(0.3)
	var pull: MusicPart = MusicPart.of(&"reed", -1, 0.12, ["0+2 - - . 0+2 - - ."])
	pull.chordal().wet(0.3)
	var run: MusicPart = MusicPart.of(&"marimba", 1, 0.32, ["0 2 3 2 0 2 4 2", "0 2 3 5 4 3 2 1"])
	run.chordal().wet(0.3)
	return MusicLayer.of(&"rapids", [toms, pull, run], false, 0.0)
