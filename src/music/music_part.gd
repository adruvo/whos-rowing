class_name MusicPart
extends RefCounted
## One instrument line inside a MusicLayer: a voice and the bars it plays.
##
## A bar is a string of steps separated by spaces (MusicTheme.steps_per_bar of them):
##   "4"      a note, "0+2+4" a chord          "."   rest          "-"   hold the last note
##   "4!"     louder                           "4?"  quieter
##   "-*"     the same step until the end of the bar (also ".*")
## An empty string is a bar of rest. The list of bars repeats until the theme ends.
##
## Numbers are steps of the theme's scale (7 is the root an octave up in a seven note
## scale), so a wrong note cannot be written. With in_chord they are tones of the chord of
## the bar: 0 root, 1 third, 2 fifth, 3 root an octave up and so on. Percussion reads them
## as "how much higher".

var voice: StringName = &"pluck"
## Octave above or below the root of the theme.
var octave: int = 0
var gain: float = 0.5
var bars: PackedStringArray = PackedStringArray()
var in_chord: bool = false
## -1 left, 1 right.
var pan: float = 0.0
## 0..1: the voice is played twice, slightly different, left and right.
var width: float = 0.0
## How much of the part goes to the reverb, 0..1.
var send: float = 0.3
## Seconds the whole part drags behind the beat, for players that are not very good.
var late: float = 0.0
## Random part of the loudness of each note, 0..1.
var human: float = 0.12


static func of(
	new_voice: StringName, new_octave: int, new_gain: float, new_bars: PackedStringArray
) -> MusicPart:
	var part: MusicPart = MusicPart.new()
	part.voice = new_voice
	part.octave = new_octave
	part.gain = new_gain
	part.bars = new_bars
	return part


## Reads the bars as chord tones instead of scale steps.
func chordal() -> MusicPart:
	in_chord = true
	return self


func placed(new_pan: float, new_width: float = 0.0) -> MusicPart:
	pan = new_pan
	width = new_width
	return self


func wet(new_send: float) -> MusicPart:
	send = new_send
	return self


func dragging(seconds: float) -> MusicPart:
	late = seconds
	return self


## Everything that changes the sound, as text. Part of the cache key.
func describe() -> String:
	return str([voice, octave, gain, bars, in_chord, pan, width, send, late, human])
