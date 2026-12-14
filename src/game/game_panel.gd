class_name GamePanel
extends Control
## Base of the overlays between legs (result, shop, voyage end): a dim, a centered panel
## and a column to fill. Opened with UiOverlay.open like every modal.

var column: VBoxContainer
var panel: PanelContainer

var _dim: ColorRect
var _waiting: Label


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dim = ColorRect.new()
	_dim.color = Color(Palette.BACKGROUND_DEEP, 0.55)
	add_child(_dim)
	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	add_child(center)
	panel = PanelContainer.new()
	center.add_child(panel)
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: Control = get_node("Center")
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Juice.fade_in(self, 0.18)
	await get_tree().process_frame
	panel.pivot_offset = panel.size * 0.5
	Juice.pop(panel, 0.24, 0.9)


func add_label(text: String, variation: String, translate: bool = true) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = variation
	label.text = text
	if not translate:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	column.add_child(label)
	return label


func add_button(text: String, primary: bool) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 76.0)
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	column.add_child(button)
	return button


func add_gap(height: float = 10.0) -> void:
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, height)
	column.add_child(gap)


## "label ........ value" line. Returns the value label.
func add_row(text: String, value: String, parent: Control = null) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	var name_label: Label = Label.new()
	name_label.text = text
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var value_label: Label = Label.new()
	value_label.theme_type_variation = &"AccentLabel"
	value_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	value_label.text = value
	row.add_child(value_label)
	(parent if parent != null else column).add_child(row)
	return value_label


## Shows a new state of the voyage. Panels with more to update extend this.
func refresh(state: Dictionary) -> void:
	if _waiting == null:
		return
	var ready: String = GamePanel.ready_text(state)
	_waiting.text = tr("PANEL_WAITING").format({"ready": ready}) if not ready.is_empty() else ""
	_waiting.visible = not ready.is_empty()


## The line that says who the crew is waiting for.
func add_waiting() -> void:
	_waiting = add_label("", "DimLabel", false)


## "2/3 ready" for crews, "" when alone.
static func ready_text(state: Dictionary) -> String:
	var raw: Variant = state.get("ready", [])
	if not raw is Array:
		return ""
	var flags: Array = raw
	var here: int = 0
	var ready: int = 0
	for slot: int in flags.size():
		if VoyageState.is_set(state, "away", slot):
			continue
		here += 1
		ready += 1 if VoyageState.is_set(state, "ready", slot) else 0
	if here <= 1:
		return ""
	return "%d/%d" % [ready, here]
