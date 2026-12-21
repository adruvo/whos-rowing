class_name ConfirmDialog
extends Control
## Modal yes / no question. Focus starts on the safe choice (cancel).
##
##   var dialog := ConfirmDialog.create("QUIT_TITLE", "QUIT_TEXT", "QUIT_CONFIRM")
##   UiOverlay.open(content, dialog, self)
##   dialog.finished.connect(...)

signal finished(confirmed: bool)

var _title: String
var _message: String
var _confirm_text: String
var _cancel_text: String
var _panel: PanelContainer
var _confirm: Button
var _cancel: Button
var _done: bool = false


## All texts are translation keys or plain text.
static func create(
	title: String, message: String, confirm_text: String, cancel_text: String = "COMMON_CANCEL"
) -> ConfirmDialog:
	var dialog: ConfirmDialog = ConfirmDialog.new()
	dialog._title = title
	dialog._message = message
	dialog._confirm_text = confirm_text
	dialog._cancel_text = cancel_text
	return dialog


func _ready() -> void:
	name = "ConfirmDialog"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_DEEP, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(760.0, 0.0)
	center.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	_panel.add_child(column)
	var title: Label = Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = _title
	column.add_child(title)
	var message: Label = Label.new()
	message.theme_type_variation = &"DimLabel"
	message.text = _message
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(message)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, 12.0)
	column.add_child(gap)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 20)
	column.add_child(buttons)
	# The prompts stand left of the answers: on a pad, B is the safe one.
	var hints: HintBar = HintBar.new()
	hints.name = "Hints"
	hints.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hints.set_hints([&"ui_accept", &"ui_cancel"], ["HINT_SELECT", "HINT_BACK"])
	buttons.add_child(hints)
	_cancel = _button(_cancel_text, false)
	buttons.add_child(_cancel)
	_confirm = _button(_confirm_text, true)
	buttons.add_child(_confirm)
	_cancel.pressed.connect(_finish.bind(false))
	_confirm.pressed.connect(_finish.bind(true))
	UiOverlay.focus(_cancel)
	Juice.fade_in(self, 0.14)
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size * 0.5
	Juice.pop(_panel, 0.2, 0.92)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		_finish(false)


func confirm_button() -> Button:
	return _confirm


func cancel_button() -> Button:
	return _cancel


func _button(text: String, primary: bool) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(240.0, 72.0)
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	return button


func _finish(confirmed: bool) -> void:
	if _done:
		return
	_done = true
	UiOverlay.close(self)
	finished.emit(confirmed)
