class_name ContractCard
extends Button
## A contract on the board of the boatyard: what it asks, what it pays, taken or not.

const TAKEN_COLOR: Color = Color("2f9e5b")

var _state: Label
var _stamp: StyleBoxFlat


func setup(id: String) -> void:
	name = "Contract_" + id
	custom_minimum_size = Vector2(590.0, 142.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	margin.add_child(column)
	var head: HBoxContainer = HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 16)
	column.add_child(head)
	var title: Label = _label(&"AccentLabel", ContractDefs.name_key(id), head)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_state = _label(&"SectionLabel", "CONTRACT_TAKEN", head)
	_state.add_theme_color_override("font_color", TAKEN_COLOR)
	var pay: Label = _label(&"AccentLabel", "+%d" % ContractDefs.reward(id), head)
	pay.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var text: Label = _label(&"DimLabel", ContractDefs.description_key(id), column)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stamp = StyleBoxFlat.new()
	_stamp.draw_center = false
	_stamp.border_color = TAKEN_COLOR
	_stamp.set_border_width_all(6)
	_stamp.set_corner_radius_all(18)
	set_taken(false)


func set_taken(taken: bool) -> void:
	_state.visible = taken
	queue_redraw()


func is_taken() -> bool:
	return _state.visible


func _draw() -> void:
	if is_taken():
		draw_style_box(_stamp, Rect2(Vector2.ZERO, size))


func _label(variation: StringName, text: String, parent: Control) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
