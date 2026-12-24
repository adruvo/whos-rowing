class_name GamePanel
extends Control
## Base of the overlays between legs (result, shop, voyage end): a dim, a centered panel
## and a column to fill. Opened with UiOverlay.open like every modal.

var column: VBoxContainer
var panel: PanelContainer

var _dim: ColorRect
var _waiting: Label
var _side: VBoxContainer
## Who is waited for, and for how many more seconds (-1 without an end).
var _missing: String = ""
var _hurry: float = -1.0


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


func _process(delta: float) -> void:
	if _hurry > 0.0:
		_hurry = maxf(_hurry - delta, 0.0)
		_show_waiting()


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


## The row of prompts under the buttons, in the glyphs of the device used last.
func add_hints(actions: Array[StringName], labels: Array[String]) -> HintBar:
	var hints: HintBar = HintBar.new(true)
	hints.name = "Hints"
	hints.set_hints(actions, labels)
	column.add_child(hints)
	return hints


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


## A second column beside the first one (crew awards, news), made on first use.
func side_column(width: float = 520.0) -> VBoxContainer:
	if _side != null:
		return _side
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Columns"
	row.add_theme_constant_override("separation", 40)
	panel.remove_child(column)
	panel.add_child(row)
	row.add_child(column)
	row.add_child(VSeparator.new())
	var side: VBoxContainer = VBoxContainer.new()
	side.name = "Side"
	side.custom_minimum_size = Vector2(width, 0.0)
	side.add_theme_constant_override("separation", 18)
	row.add_child(side)
	_side = side
	return side


## The crew awards of a log in the state ("crew_leg" or "crew_voyage") under a title, in a
## column beside the panel. leg: the leg they are for, it counts for somebody alone.
## Returns the rows, empty when nobody earned anything.
func add_awards(
	state: Dictionary, key: String, title: String, leg: LegResult = null
) -> Array[Control]:
	var rows: Array[Control] = []
	var names: PackedStringArray = VoyageState.strings(state, "names")
	var log: CrewLog = CrewLog.from_dict(VoyageState.dictionary(state, key))
	var present: PackedInt32Array = PackedInt32Array()
	for slot: int in mini(names.size(), log.player_count()):
		if not VoyageState.is_set(state, "away", slot):
			present.append(slot)
	var found: Array[Dictionary] = CrewAwards.pick(log, present)
	if leg != null and present.size() == 1:
		found = CrewAwards.pick_alone(log, present[0], leg)
	if found.is_empty():
		return rows
	var side: VBoxContainer = side_column()
	var header: Label = Label.new()
	header.theme_type_variation = &"SectionLabel"
	header.text = title
	side.add_child(header)
	for entry: Dictionary in found:
		var award: int = entry["award"]
		var slot: int = entry["slot"]
		var count: int = entry["count"]
		var row: Control = _award_row(award, names[slot], slot, count)
		row.name = "Award%d" % rows.size()
		side.add_child(row)
		rows.append(row)
	return rows


func _award_row(award: int, who: String, slot: int, count: int) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var swatch: ColorRect = ColorRect.new()
	swatch.color = CharacterModel.shirt_of(slot)
	swatch.custom_minimum_size = Vector2(12.0, 0.0)
	row.add_child(swatch)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	row.add_child(lines)
	var title: Label = Label.new()
	title.theme_type_variation = &"AccentLabel"
	title.text = CrewAwards.TITLE_KEYS[award]
	lines.add_child(title)
	var detail: Label = Label.new()
	detail.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var what: String = tr(CrewAwards.DETAIL_KEYS[award]).format({"count": count})
	var shown: String = who.left(CrewTags.LONGEST)
	if slot == GameSession.my_slot():
		shown = tr("AWARD_YOU") if shown.is_empty() else "%s %s" % [shown, tr("LOBBY_YOU")]
	detail.text = "%s - %s" % [shown, what]
	lines.add_child(detail)
	return row


## Shows a new state of the voyage. Panels with more to update extend this.
func refresh(state: Dictionary) -> void:
	if _waiting == null:
		return
	_missing = GamePanel.waiting_names(state)
	var raw: Variant = state.get("hurry", -1.0)
	_hurry = raw if raw is float else -1.0
	_show_waiting()


func _show_waiting() -> void:
	var key: String = "PANEL_WAITING_FOR" if _hurry < 0.0 else "PANEL_WAITING_TIME"
	var text: String = tr(key).format({"names": _missing, "seconds": ceili(_hurry)})
	text = "" if _missing.is_empty() else text
	if _waiting.text != text:
		_waiting.text = text
	_waiting.visible = not _missing.is_empty()


## The line that says who the crew is waiting for.
func add_waiting() -> void:
	_waiting = add_label("", "DimLabel", false)


## The names of the crew who are here and not ready yet, "" when alone or all are ready.
static func waiting_names(state: Dictionary) -> String:
	if GamePanel.ready_text(state).is_empty():
		return ""
	var names: PackedStringArray = VoyageState.strings(state, "names")
	var raw: Variant = state.get("ready", [])
	if not raw is Array:
		return ""
	var flags: Array = raw
	var missing: PackedStringArray = PackedStringArray()
	for slot: int in flags.size():
		if VoyageState.is_set(state, "away", slot) or VoyageState.is_set(state, "ready", slot):
			continue
		missing.append(names[slot].left(CrewTags.LONGEST) if slot < names.size() else "?")
	return ", ".join(missing)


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
