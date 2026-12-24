class_name HintBar
extends HBoxContainer
## Row of input hints ("Enter Select", "A Select") that follows the last used device.

var _actions: Array[StringName] = []
var _labels: Array[String] = []
var _gives_way: bool = false


## gives_way: in a small window the row leaves, where the buttons above it say the same and need
## its room.
func _init(gives_way: bool = false) -> void:
	_gives_way = gives_way


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.input_device_changed.connect(_on_device_changed)
	Events.setting_changed.connect(_on_setting_changed)
	if _gives_way:
		get_tree().root.size_changed.connect(_make_room)
		_make_room()
	_rebuild()


## actions and labels are parallel lists; labels are translation keys.
func set_hints(actions: Array[StringName], labels: Array[String]) -> void:
	_actions = actions
	_labels = labels
	if is_inside_tree():
		_rebuild()


## Glyph texts currently shown, in order. Used by tests.
func shown_glyphs() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for index: int in _actions.size():
		var glyph: String = InputHints.glyph(_actions[index])
		if not glyph.is_empty():
			result.append(glyph)
	return result


func _on_device_changed(_device: int) -> void:
	_rebuild()


func _on_setting_changed(key: StringName) -> void:
	if key == &"input_bindings" or key == &"":
		_rebuild()


func _make_room() -> void:
	visible = not SettingsData.is_small(Vector2(get_tree().root.size))


func _rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for index: int in mini(_actions.size(), _labels.size()):
		var glyph: String = InputHints.glyph(_actions[index])
		if glyph.is_empty():
			continue
		add_child(GlyphCap.new(glyph))
		var text: Label = Label.new()
		text.theme_type_variation = &"DimLabel"
		text.text = _labels[index]
		add_child(text)
		var gap: Control = Control.new()
		gap.custom_minimum_size = Vector2(20.0, 0.0)
		add_child(gap)
