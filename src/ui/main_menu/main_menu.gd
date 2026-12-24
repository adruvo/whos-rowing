extends Control
## Main menu over the live river: row solo, continue a voyage, play with friends, pick a
## hat and a river, settings, quit. Works with keyboard, gamepad, mouse and touch.

## The invite the game was started with is followed once, not after every voyage.
static var _launch_invite_used: bool = false

var _hat_ids: PackedStringArray = PackedStringArray()
var _river: int = 0
var _daily: Button
var _logbook: Button
var _rooms: MenuDoors

@onready var _content: MarginContainer = %Content
@onready var _continue: Button = %Continue
@onready var _play: Button = %Play
@onready var _friends: Button = %Friends
@onready var _options: VBoxContainer = %Options
@onready var _settings: Button = %Settings
@onready var _quit: Button = %Quit
@onready var _best_score: Label = %BestScore
@onready var _demo_badge: PanelContainer = %DemoBadge
@onready var _version: Label = %Version
@onready var _hints: HintBar = %Hints
@onready var _backdrop: MenuBackdrop = $Backdrop


func _ready() -> void:
	_continue.pressed.connect(_on_continue)
	_play.pressed.connect(_on_play)
	_friends.pressed.connect(open_lobby)
	_settings.pressed.connect(_on_settings)
	_quit.pressed.connect(_on_quit)
	_demo_badge.visible = Platform.entitlements.is_demo()
	_version.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_version.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", ""))
	_hints.set_hints([&"ui_accept", &"ui_cancel"], ["HINT_SELECT", "HINT_QUIT"])
	# Quit makes no sense on phones and consoles handle it themselves.
	_quit.visible = not OS.has_feature("mobile")
	_build_options()
	_build_extra_buttons()
	_build_rejoin()
	_refresh_best_score()
	# The rules take long to load, so a broken save is found when they are there (_check_save).
	var saved: int = RiverDefs.saved_in(SaveProfile.voyage(Save.data))
	var full: bool = Platform.entitlements.is_full_game()
	_continue.visible = saved >= 0 and (full or RiverDefs.is_in_demo(saved))
	if _continue.visible:
		_backdrop.rooms_ready.connect(_check_save)
	# One yellow button: the thing the player most likely wants.
	_play.theme_type_variation = &"" if _continue.visible else &"PrimaryButton"
	UiOverlay.focus(_continue if _continue.visible else _play)
	Juice.slide_in(_content, Vector2(-60.0, 0.0), 0.4)
	Audio.music.play(MusicBook.MENU)
	var lobby: PlatformLobby = Platform.backend.lobby()
	lobby.invite_accepted.connect(_on_invite)
	var from_launch: String = PlatformLobby.pending_invite
	PlatformLobby.pending_invite = ""
	if from_launch.is_empty() and not _launch_invite_used:
		_launch_invite_used = true
		from_launch = lobby.launch_lobby_id()
	if not from_launch.is_empty():
		_on_invite.call_deferred(from_launch)
	elif not Settings.data.welcomed:
		_welcome.call_deferred()


## The very first start asks what a player may need before reading anything else.
## Waits a frame: a tool or test may answer the questions for the player first.
func _welcome() -> void:
	await get_tree().process_frame
	if not Settings.data.welcomed and not _is_blocked() and is_inside_tree():
		UiOverlay.open(_content, WelcomeScreen.new(), self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_best_score()


func _unhandled_input(event: InputEvent) -> void:
	if _is_blocked():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_quit()


## Opens the crew screen. invite: a platform lobby id to join right away.
func open_lobby(invite: String = "") -> void:
	UiOverlay.open(_content, _doors().lobby_screen(_river, invite, {}), self)


func _doors() -> MenuDoors:
	if _rooms == null:
		_rooms = MenuDoors.open()
	return _rooms


func _is_blocked() -> bool:
	return _content.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED


func _build_options() -> void:
	var full: bool = Platform.entitlements.is_full_game()
	_hat_ids = HatDefs.unlocked(SaveProfile.stats(Save.data), full)
	var names: PackedStringArray = PackedStringArray()
	for id: String in _hat_ids:
		names.append(HatDefs.name_key(id))
	var hat: OptionCycle = _option("MENU_HAT", names, _hat_ids.find(SaveProfile.hat(Save.data)))
	hat.name = "Hat"
	hat.selected.connect(_on_hat)
	var won: int = SaveProfile.stats(Save.data)["voyages_won"]
	var rivers: PackedInt32Array = RiverDefs.unlocked(won, full)
	_river = rivers[rivers.size() - 1]


## Daily river under the crew button, logbook next to the settings.
func _build_extra_buttons() -> void:
	_daily = Button.new()
	_daily.name = "Daily"
	_daily.text = "MENU_DAILY"
	_daily.custom_minimum_size = _friends.custom_minimum_size
	_daily.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_daily.pressed.connect(_on_daily)
	_friends.add_sibling(_daily)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Pair"
	row.add_theme_constant_override("separation", 12)
	row.custom_minimum_size = Vector2(_settings.custom_minimum_size.x, 0.0)
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_settings.add_sibling(row)
	var half: Vector2 = Vector2((_settings.custom_minimum_size.x - 12.0) * 0.5, 70.0)
	_logbook = Button.new()
	_logbook.name = "Logbook"
	_logbook.text = "MENU_LOGBOOK"
	_logbook.custom_minimum_size = half - Vector2(16.0, 0.0)
	_logbook.pressed.connect(_on_logbook)
	row.add_child(_logbook)
	_settings.reparent(row)
	# "Nastavenia" is longer than half a row, so the right column is a little wider.
	_settings.custom_minimum_size = half + Vector2(16.0, 0.0)
	# Owned like the nodes of the scene, so lookups by name find them.
	for node: Node in [_daily, row, _logbook, _settings]:
		node.owner = self
	_logbook.focus_neighbor_right = _settings.get_path()
	_settings.focus_neighbor_left = _logbook.get_path()
	# Down from the hat and up from quit land on the left half, the way the eye reads.
	var hat: Control = _options.find_child("Hat", true, false)
	if hat != null:
		hat.focus_neighbor_bottom = _logbook.get_path()
		_logbook.focus_neighbor_top = hat.get_path()
		_settings.focus_neighbor_top = hat.get_path()
	_quit.focus_neighbor_top = _logbook.get_path()
	_build_credits()


## Credits share the last row with quit; without quit (phones) they take the whole row.
func _build_credits() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "LastRow"
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_quit.add_sibling(row)
	var half: Vector2 = Vector2(_logbook.custom_minimum_size.x, 70.0)
	var credits: Button = Button.new()
	credits.name = "Credits"
	credits.text = "MENU_CREDITS"
	credits.custom_minimum_size = half
	credits.pressed.connect(_on_credits)
	row.add_child(credits)
	_quit.reparent(row)
	_quit.custom_minimum_size = half + Vector2(32.0, 0.0)
	for node: Node in [row, credits, _quit]:
		node.owner = self
	credits.focus_neighbor_right = _quit.get_path()
	_quit.focus_neighbor_left = credits.get_path()
	credits.focus_neighbor_top = _logbook.get_path()


func _on_credits() -> void:
	UiOverlay.open(_content, CreditsScreen.new(), self)


## After a crash or a lost connection the way back to the crew is one press. When it was the
## captain's game that ended, anybody of the crew takes the helm of the saved voyage instead.
func _build_rejoin() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "CrewAgain"
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.custom_minimum_size = Vector2(_friends.custom_minimum_size.x, 0.0)
	_friends.add_sibling(row)
	var crew: Dictionary = SaveProfile.last_crew(Save.data)
	if not str(crew.get("kind", "")).is_empty():
		_crew_button(row, "Rejoin", "MENU_REJOIN", crew)
	var saved: int = RiverDefs.saved_in(SaveProfile.crew_voyage(Save.data))
	if saved >= 0 and (Platform.entitlements.is_full_game() or RiverDefs.is_in_demo(saved)):
		_crew_button(row, "TakeHelm", "MENU_TAKE_HELM", SaveProfile.TAKE_HELM)
	row.visible = row.get_child_count() > 0
	# Both side by side are as wide as the buttons above and below them.
	if row.get_child_count() > 1:
		row.add_theme_constant_override("separation", 8)
		for button: Button in row.get_children():
			button.add_theme_font_size_override("font_size", 22)
			button.clip_text = true


func _crew_button(row: Control, node_name: String, text: String, crew: Dictionary) -> void:
	var button: Button = Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(0.0, _friends.custom_minimum_size.y)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(_on_rejoin.bind(crew))
	row.add_child(button)


func _on_rejoin(crew: Dictionary) -> void:
	UiOverlay.open(_content, _doors().lobby_screen(_river, "", crew), self)


func _option(title: String, names: PackedStringArray, current: int) -> OptionCycle:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"HudPanel"
	panel.custom_minimum_size = Vector2(520.0, 0.0)
	var row: HBoxContainer = HBoxContainer.new()
	panel.add_child(row)
	var label: Label = Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var cycle: OptionCycle = OptionCycle.new()
	cycle.set_options(names, maxi(current, 0))
	# As wide as the buttons above and below it.
	cycle.set_value_width(232.0)
	row.add_child(cycle)
	_options.add_child(panel)
	return cycle


func _refresh_best_score() -> void:
	var best: int = SaveProfile.best_score(Save.data)
	_best_score.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_best_score.text = tr("MENU_BEST_SCORE").format({"score": best}) if best > 0 else ""
	# Nothing to press: in a small window its line belongs to the prompts below.
	_best_score.visible = not SettingsData.is_small(Vector2(get_tree().root.size))


func _on_hat(index: int) -> void:
	SaveProfile.set_hat(Save.data, _hat_ids[index])
	Save.save_game()
	_backdrop.set_hat(_hat_ids[index])


## Takes the button away when the saved voyage cannot be read.
func _check_save() -> void:
	if _continue.visible and not _doors().can_continue():
		_play.theme_type_variation = &"PrimaryButton"
		if _continue.has_focus():
			UiOverlay.focus(_play)
		_continue.visible = false


func _on_continue() -> void:
	_check_save()
	if not _continue.visible:
		return
	Audio.play_ui(&"ui_confirm")
	_doors().continue_voyage()


func _on_play() -> void:
	# The very first voyage starts at once: nothing to choose yet, and the river teaches.
	if SaveProfile.runs(Save.data) == 0:
		Audio.play_ui(&"ui_confirm")
		_doors().first_voyage(_river)
		return
	UiOverlay.open(_content, _doors().voyage_screen(_river), self)


func _on_daily() -> void:
	UiOverlay.open(_content, _doors().daily_screen(), self)


func _on_logbook() -> void:
	UiOverlay.open(_content, _doors().logbook_screen(), self)


## An invite counts wherever the player is: on the crew screen, in the settings, anywhere.
func _on_invite(id: String) -> void:
	var screen: Node = find_child("LobbyScreen", false, false)
	if screen != null:
		_doors().follow_invite(screen, id)
	elif _is_blocked():
		PlatformLobby.pending_invite = id
		SceneRouter.go_to_menu()
	else:
		open_lobby(id)


func _on_settings() -> void:
	UiOverlay.open(_content, _doors().settings_screen(), self)


func _on_quit() -> void:
	if not _quit.visible:
		return
	var dialog: ConfirmDialog = ConfirmDialog.create("QUIT_TITLE", "QUIT_TEXT", "QUIT_CONFIRM")
	UiOverlay.open(_content, dialog, self)
	dialog.finished.connect(_on_quit_answer)


func _on_quit_answer(confirmed: bool) -> void:
	if confirmed:
		SceneRouter.quit_game()
