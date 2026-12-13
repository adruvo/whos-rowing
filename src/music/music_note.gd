class_name MusicNote
extends RefCounted
## One note of a part after the bars were read: when, how long, which pitch, how loud.

var start: float = 0.0
var length: float = 0.0
## MIDI number. For percussion 60 + the written step.
var pitch: int = 60
var loud: float = 1.0


static func of(new_start: float, new_length: float, new_pitch: int, new_loud: float) -> MusicNote:
	var note: MusicNote = MusicNote.new()
	note.start = new_start
	note.length = new_length
	note.pitch = new_pitch
	note.loud = new_loud
	return note


func frequency() -> float:
	return 440.0 * pow(2.0, float(pitch - 69) / 12.0)
