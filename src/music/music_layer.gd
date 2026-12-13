class_name MusicLayer
extends RefCounted
## A stem: parts that always fade together. The game sets its level while the theme plays.

var id: StringName = &"layer"
var parts: Array[MusicPart] = []
## Stereo stems take twice the memory. Bass and drums do not need it.
var stereo: bool = true
## Level 0..1 the layer has when the theme starts.
var start_level: float = 1.0


static func of(
	new_id: StringName,
	new_parts: Array[MusicPart],
	new_stereo: bool = true,
	new_start_level: float = 1.0
) -> MusicLayer:
	var layer: MusicLayer = MusicLayer.new()
	layer.id = new_id
	layer.parts = new_parts
	layer.stereo = new_stereo
	layer.start_level = new_start_level
	return layer


func describe() -> String:
	var text: String = str([id, stereo])
	for part: MusicPart in parts:
		text += "\n" + part.describe()
	return text
