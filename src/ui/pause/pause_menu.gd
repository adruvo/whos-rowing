class_name PauseMenu
extends Control
## Pause overlay. The owner pauses the tree and adds this with UiOverlay.open().

signal resumed
signal menu_requested

const SETTINGS_SCENE: PackedScene = preload("res://src/ui/settings/settings_screen.tscn")

## The crew's session, null when rowing alone. Set before opening.
var session: NetSession
## The voyage state (VoyageState.build), for the line that says where the crew is.
var voyage: Dictionary = {}

var _content: CenterContainer
var _panel: PanelContainer
var _resume: Button
var _accepts_input: bool = false


func _ready() -> void:
	name = "PauseMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_DEEP, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_content = CenterContainer.new()
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(620.0 if session == null else 980.0, 0.0)
	_content.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	_panel.add_child(column)
	var title: Label = Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "PAUSE_TITLE"
	column.add_child(title)
	for line: String in PauseMenu.describe(voyage):
		var where: Label = Label.new()
		where.theme_type_variation = (
			&"DimLabel" if column.get_child_count() > 1 else &"SectionLabel"
		)
		where.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		where.text = line
		column.add_child(where)
	var hints: HintBar = HintBar.new()
	hints.set_hints([&"ui_accept", &"ui_cancel"], ["HINT_SELECT", "HINT_RESUME"])
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, 8.0)
	column.add_child(gap)
	_resume = _button(column, "PAUSE_RESUME", true)
	_resume.pressed.connect(resume)
	if session != null:
		_build_crew(column)
	_button(column, "MENU_SETTINGS", false).pressed.connect(_on_settings)
	_button(column, "PAUSE_TO_MENU", false).pressed.connect(_on_menu)
	var gap2: Control = Control.new()
	gap2.custom_minimum_size = Vector2(0.0, 8.0)
	column.add_child(gap2)
	column.add_child(hints)
	UiOverlay.focus(_resume)
	Juice.fade_in(self, 0.14)
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size * 0.5
	Juice.pop(_panel, 0.2, 0.94)
	_accepts_input = true


## Where the crew is: river, leg, boat and difficulty in one line, the contract of the leg
## in a second one. Empty without a voyage.
static func describe(state: Dictionary) -> PackedStringArray:
	if not state.has("river") or not state.has("legs"):
		return PackedStringArray()
	var parts: PackedStringArray = [
		TranslationServer.translate(VoyageState.title_key(state)),
		TranslationServer.translate("PAUSE_LEG").format(
			{"leg": VoyageState.leg_of(state).x, "legs": VoyageState.leg_of(state).y}
		),
	]
	if OpenNews.is_open(state):
		parts = PackedStringArray([OpenNews.title(state), OpenNews.buoys(state)])
	var boat: int = VoyageState.number(state, "boat")
	parts.append(TranslationServer.translate(HullDefs.name_key(HullDefs.id_at(boat))))
	var level: int = DifficultyDefs.clamp_level(VoyageState.number(state, "difficulty"))
	parts.append(TranslationServer.translate(DifficultyDefs.name_key(level)))
	var lines: PackedStringArray = ["  \u00b7  ".join(parts)]
	var contract: String = VoyageState.text(state, "contract")
	if ContractDefs.index_of(contract) >= 0:
		lines.append(
			TranslationServer.translate("CONTRACT_OPEN").format(
				{"name": TranslationServer.translate(ContractDefs.name_key(contract))}
			)
		)
	return lines


func _unhandled_input(event: InputEvent) -> void:
	if not _accepts_input:
		return
	if _content.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		resume()


func resume() -> void:
	if is_queued_for_deletion():
		return
	UiOverlay.close(self)
	resumed.emit()


func _button(parent: Control, text: String, primary: bool) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 80.0)
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	parent.add_child(button)
	return button


func _build_crew(column: VBoxContainer) -> void:
	var crew: CrewList = CrewList.new()
	crew.name = "Crew"
	crew.show_empty = false
	column.add_child(crew)
	crew.setup(session)
	crew.kick_requested.connect(_on_kick)
	if session.is_host():
		var door: CrewDoor = CrewDoor.new()
		door.name = "Door"
		column.add_child(door)
		var port: int = 0
		if session.transport_used() is EnetTransport:
			var direct: EnetTransport = session.transport_used()
			port = direct.port
		door.setup(session, port)


## Throwing somebody out in the middle of a voyage takes a second press.
func _on_kick(slot: int) -> void:
	var who: String = GameSession.name_of(slot)
	var dialog: ConfirmDialog = ConfirmDialog.create(
		tr("LOBBY_KICK_TITLE").format({"name": who}), "LOBBY_KICK_TEXT", "LOBBY_KICK"
	)
	UiOverlay.open(_content, dialog, self)
	dialog.finished.connect(_on_kick_answer.bind(slot, who))


func _on_kick_answer(confirmed: bool, slot: int, who: String) -> void:
	# Seats do not move during a voyage, but the player may have gone meanwhile.
	if confirmed and GameSession.name_of(slot) == who:
		session.kick(slot)


func _on_settings() -> void:
	var screen: Control = SETTINGS_SCENE.instantiate()
	UiOverlay.open(_content, screen, self)


func _on_menu() -> void:
	var text: String = "PAUSE_TO_MENU_TEXT"
	if session != null:
		text = "PAUSE_TO_MENU_TEXT_HOST" if session.is_host() else "PAUSE_TO_MENU_TEXT_CREW"
	var dialog: ConfirmDialog = ConfirmDialog.create(
		"PAUSE_TO_MENU_TITLE", text, "PAUSE_TO_MENU_CONFIRM"
	)
	UiOverlay.open(_content, dialog, self)
	dialog.finished.connect(_on_menu_answer)


func _on_menu_answer(confirmed: bool) -> void:
	if confirmed:
		menu_requested.emit()
