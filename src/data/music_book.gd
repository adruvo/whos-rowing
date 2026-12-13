class_name MusicBook
extends RefCounted
## The music of Who's Rowing, written for this game. All of it is in C, like the small tones
## of the game (sync, coin, fanfare). See docs/music.md for the notation.
##
## "crooked" plays on the river. One bar is one stroke of a steady crew (32 ticks, 1.07 s),
## so a crew that rows in time rows with the band. Its layers: bed (tuba and banjo, always),
## tune (a squeezebox), bells (a crew in rhythm), drums (the better the rhythm the louder)
## and rapids. RiverMood decides their levels.

const MENU: StringName = &"mooring"
const GAME: StringName = &"crooked"
const FALLS: StringName = &"falls"
const WON: StringName = &"won"
const LOST: StringName = &"lost"
## Drum hits for the strokes of the left and the right side.
const STROKES: Array[StringName] = [&"stroke_left", &"stroke_right"]
## Lines per bar a stroke hit snaps to: half an eighth, so it is never late by more than
## 90 ms.
const STROKE_GRID: int = 12
const STROKE_TICKS: int = 32
const ROOT: int = 48


static func themes() -> Array[MusicTheme]:
	return [
		mooring(),
		crooked(),
		_stroke(STROKES[0], 0),
		_stroke(STROKES[1], 3),
		falls(),
		won(),
		lost(),
	]


## A slow waltz at the dock: soft squeezebox chords, a string and now and then a bell.
static func mooring() -> MusicTheme:
	var theme: MusicTheme = MusicTheme.create(MENU, ROOT, MusicTheme.MAJOR)
	theme.tempo(88.0, 3.0)
	theme.steps_per_bar = 6
	theme.bar_count = 24
	theme.chords = [0, 0, 3, 3, -2, -2, 1, -3, 0, 2, 3, 0, 1, 1, -3, -3, 3, 3, 2, -2, 1, -3, 0, 0]
	theme.loudness = 0.05
	theme.room = 2.0
	var low: MusicPart = MusicPart.of(&"bass", -1, 0.6, ["0 - - - - .", "2 - - - . ."])
	low.chordal().wet(0.1)
	var chords: MusicPart = (
		MusicPart
		. of(
			&"pad",
			0,
			0.26,
			[
				"0+4+9 -*",
				"- - - - - -",
				"0+3+5 -*",
				"- - - - - -",
				"0+2+5 -*",
				"- - - - - -",
				"1+3+5 -*",
				"-1+1+4 -*",
				"0+4+9 -*",
				"-1+2+4 -*",
				"0+3+5 -*",
				"0+2+4 -*",
				"1+3+5 -*",
				"1+3+7 -*",
				"-1+1+4 -*",
				"-1+3+4 -*",
				"0+3+5 -*",
				"0+3+7 -*",
				"-1+2+4 -*",
				"0+2+5 -*",
				"1+3+5 -*",
				"-1+1+4 -*",
				"0+2+4 -*",
				"- - - - - -",
			]
		)
	)
	chords.placed(0.0, 1.0).wet(0.35)
	var string: MusicPart = MusicPart.of(
		&"pluck", 0, 0.6, [". . 3 - 4 -", ". . 2 - 3 .", ". . 4 - 2 -", ". . 3 . . ."]
	)
	string.chordal().placed(-0.35).wet(0.3)
	var tune: MusicPart = (
		MusicPart
		. of(
			&"pluck",
			1,
			0.95,
			[
				"4 - - - 2 3",
				"4 - 1 - . .",
				"5 - - - 3 1",
				"0 - - - . .",
				"2 - - - 4 5",
				"7 - 4 - . .",
				"3 - 5 - 4 3",
				"1 - - - . .",
				"4 - - - 2 3",
				"6 - 4 - . .",
				"5 - - - 7 8",
				"7 - - - . .",
				"8 - - - 5 3",
				"5 - 3 - 1 .",
				"4 - 3 - 1 -",
				"-1 - - - . .",
				"5 - - - 7 -",
				"8 - 7 - 5 -",
				"6 - - - 4 2",
				"5 - - - . .",
				"3 - 1 - 3 5",
				"4 - 1 - -1 -",
				"0 - - - - -",
				"",
			]
		)
	)
	tune.placed(0.15).wet(0.45).dragging(0.012)
	var bell: MusicPart = MusicPart.of(
		&"bell", 2, 0.13, ["", ". . . . 4 -", "", ". . 2 -*", "", "", ". . 3 - 1 -", ""]
	)
	bell.placed(0.5).wet(0.8)
	theme.layers = [
		MusicLayer.of(&"bed", [low, chords, string]), MusicLayer.of(&"tune", [tune, bell])
	]
	return theme


static func crooked() -> MusicTheme:
	var theme: MusicTheme = MusicTheme.create(GAME, ROOT, MusicTheme.MAJOR)
	theme.bar_seconds = float(STROKE_TICKS) / 30.0
	theme.steps_per_bar = 6
	theme.bar_count = 48
	theme.chords = [
		0,
		0,
		3,
		0,
		0,
		5,
		1,
		4,
		0,
		0,
		3,
		0,
		1,
		4,
		0,
		0,
		5,
		5,
		1,
		1,
		4,
		4,
		0,
		4,
		5,
		5,
		1,
		1,
		3,
		4,
		0,
		0,
		3,
		3,
		0,
		0,
		1,
		1,
		4,
		4,
		0,
		0,
		3,
		0,
		1,
		4,
		0,
		4,
	]
	theme.loudness = 0.095
	theme.room = 0.9
	theme.layer_fade = 1.4
	theme.layers = [_bed(), _tune(), _bells(), _drums(), _rapids()]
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


## Four lines of eight bars; in the fifth the squeezebox rests and only coughs, then the
## first line comes back with another ending.
static func _tune() -> MusicLayer:
	var lines: PackedStringArray = [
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
	var box: MusicPart = MusicPart.of(&"reed", 1, 0.42, lines)
	box.placed(-0.2, 0.6).wet(0.25)
	var string: MusicPart = MusicPart.of(&"banjo", 1, 0.75, lines)
	string.placed(-0.45).wet(0.2).dragging(0.011)
	return MusicLayer.of(&"tune", [box, string], true, 0.5)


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


static func _sting(id: StringName, scale: PackedInt32Array, beats: float, bars: int) -> MusicTheme:
	var theme: MusicTheme = MusicTheme.create(id, ROOT, scale)
	theme.loops = false
	theme.steps_per_bar = 8
	theme.bar_count = bars
	theme.tempo(beats, 4.0)
	theme.loudness = 0.09
	theme.room = 1.0
	return theme


static func _stroke(id: StringName, higher: int) -> MusicTheme:
	var theme: MusicTheme = _sting(id, MusicTheme.MAJOR, 480.0, 1)
	var skin: MusicPart = MusicPart.of(&"tom", 0, 0.8, ["%d .*" % higher])
	skin.human = 0.0
	var rim: MusicPart = MusicPart.of(&"wood", 0, 0.25, ["%d .*" % higher])
	rim.human = 0.0
	theme.loudness = 0.022
	theme.layers = [MusicLayer.of(&"all", [skin, rim], false)]
	return theme


## Over the edge: everybody runs down the stairs at once and the tuba falls last.
static func falls() -> MusicTheme:
	var theme: MusicTheme = _sting(FALLS, MusicTheme.MAJOR, 200.0, 2)
	var run: MusicPart = MusicPart.of(
		&"xylophone", 2, 0.6, ["8! 7 6 5 4 3 2 1", "0 -1 -2 -3 -4 -5 -6 -7!"]
	)
	run.placed(0.3).wet(0.3)
	var chase: MusicPart = MusicPart.of(
		&"banjo", 1, 0.6, [". 8 7 6 5 4 3 2", "1 0 -1 -2 -3 -4 -5 ."]
	)
	chase.placed(-0.3).wet(0.3)
	var tuba: MusicPart = MusicPart.of(&"tuba", -1, 1.0, ["4 - - . 2 - - .", "1 - - . . . . 0!"])
	tuba.wet(0.2)
	var roll: MusicPart = MusicPart.of(
		&"tom", 0, 0.5, ["7? 6? 6? 5? 5 4 4 3", "3 2 2 1 1 0 0! -4!"]
	)
	roll.wet(0.2)
	theme.layers = [MusicLayer.of(&"all", [run, chase, tuba, roll])]
	return theme


## Home with the cargo: up the chord, a wrong foot, and everybody on the last note.
static func won() -> MusicTheme:
	var theme: MusicTheme = _sting(WON, MusicTheme.MAJOR, 138.0, 3)
	var box: MusicPart = MusicPart.of(
		&"reed",
		1,
		0.3,
		["0+2 - 2+4 . 2+4 4+7 - .", "3+5 - 5+7 . 6+8 . . 6+8?", "4+7+9! - - - - - . ."]
	)
	box.placed(-0.2, 0.6).wet(0.3)
	var bells: MusicPart = MusicPart.of(
		&"xylophone", 2, 0.5, ["0 . 2 . 2 4 . 4?", "3 . 5 . 6 . 6? 6?", "7! 4 2 4 7! . . ."]
	)
	bells.placed(0.4).wet(0.3)
	var tuba: MusicPart = MusicPart.of(
		&"tuba", -1, 1.0, ["0 - . . 4 - . .", "3 - . . 4 - . 4", "0! - - . . . 0 -"]
	)
	tuba.wet(0.15).dragging(0.03)
	var drum: MusicPart = MusicPart.of(
		&"thump", 0, 0.7, ["0 . . . 0 . . .", "0 . . . 0 . 0 0", "0! . . . . . 0 ."]
	)
	drum.wet(0.15)
	theme.layers = [MusicLayer.of(&"all", [box, bells, tuba, drum])]
	return theme


## The boat is gone: three tired steps down, and the tuba lies down at the bottom.
static func lost() -> MusicTheme:
	var theme: MusicTheme = _sting(LOST, MusicTheme.MINOR, 96.0, 2)
	var box: MusicPart = MusicPart.of(
		&"reed", 0, 0.3, ["7+9 - . 5+7 - . 3+5 -", "- . 2+4 - - - - -"]
	)
	box.placed(-0.2, 0.6).wet(0.4)
	var tuba: MusicPart = MusicPart.of(&"tuba", -1, 1.1, ["0 - . 3 - . 1 -", "- . -3 - . 0 - -"])
	tuba.wet(0.2).dragging(0.05)
	var bell: MusicPart = MusicPart.of(&"marimba", 1, 0.4, ["", ". . . . . . 2? 0?"])
	bell.placed(0.4).wet(0.5)
	theme.layers = [MusicLayer.of(&"all", [box, tuba, bell])]
	return theme
