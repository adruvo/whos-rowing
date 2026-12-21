class_name MenuModal
extends Control
## Frame of a modal screen over the main menu: a dim, a centered panel with a title and a
## column to fill, a hint bar. Cancel closes it. Opened with UiOverlay.open.

var column: VBoxContainer
var panel: PanelContainer
var _hints: HintBar


## title: translation key. width: of the panel at the base size.
func frame(title: String, width: float = 900.0) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_DEEP, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0.0)
	center.add_child(panel)
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var header: Label = Label.new()
	header.name = "Title"
	header.theme_type_variation = &"HeaderLabel"
	header.text = title
	column.add_child(header)


## Adds the hint bar at the bottom of the column. Call after filling it.
## changes: the screen has rows that left and right change.
func finish(changes: bool = false) -> void:
	_hints = HintBar.new()
	if changes:
		_hints.set_hints(
			[InputHints.SIDEWAYS, &"ui_accept", &"ui_cancel"],
			["HINT_CHANGE", "HINT_SELECT", "HINT_BACK"]
		)
	else:
		_hints.set_hints([&"ui_accept", &"ui_cancel"], ["HINT_SELECT", "HINT_BACK"])
	column.add_child(_hints)
	Juice.fade_in(self, 0.16)


func add_text(text: String, variation: String = "DimLabel", translate: bool = true) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not translate:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	column.add_child(label)
	return label


func add_button(text: String, primary: bool, parent: Control = null) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 68.0)
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	(parent if parent != null else column).add_child(button)
	return button


func close() -> void:
	UiOverlay.close(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		close()
