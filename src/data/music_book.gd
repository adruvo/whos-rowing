class_name MusicBook
extends RefCounted
## The music of Who's Rowing, written for this game. See docs/music.md for the notation.
##
## Every river has a tune of its own (RiverTune says what they share). One bar is one stroke of a
## steady crew (32 ticks, 1.07 s), so a crew that rows in time rows with the band.

const MENU: StringName = &"mooring"
## The tune of each river, in the order of RiverDefs.IDS.
const RIVERS: Array[StringName] = [
	&"crooked", &"lantern", &"postbag", &"downhill", &"icebell", &"corkscrew"
]
const FALLS: StringName = &"falls"
const WON: StringName = &"won"
const LOST: StringName = &"lost"
## Drum hits for the strokes of the left and the right side.
const STROKES: Array[StringName] = [&"stroke_left", &"stroke_right"]
## Lines a stroke hit snaps to: two for every step of a bar, so it is never late by more than 90 ms.
const LINES_PER_STEP: int = 2
const ROOT: int = 48


static func themes() -> Array[MusicTheme]:
	return [
		mooring(),
		_stroke(STROKES[0], 0),
		_stroke(STROKES[1], 3),
		falls(),
		won(),
		lost(),
		TuneMellow.make(RIVERS[0]),
		TuneMurmur.make(RIVERS[1]),
		TuneGravel.make(RIVERS[2]),
		TuneThunder.make(RIVERS[3]),
		TuneFloes.make(RIVERS[4]),
		TuneWhirls.make(RIVERS[5]),
	]


## The tune of a river, by its place in RiverDefs.
static func river(index: int) -> StringName:
	return RIVERS[clampi(index, 0, RIVERS.size() - 1)]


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
