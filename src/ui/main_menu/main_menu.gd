extends Control
## Main menu over the live river: row solo, continue a voyage, play with friends, pick a
## hat and a river, settings, quit. Works with keyboard, gamepad, mouse and touch.

const SETTINGS_SCENE: PackedScene = preload("res://src/ui/settings/settings_screen.tscn")

## The invite the game was started with is followed once, not after every voyage.
static var _launch_invite_used: bool = false

var _hat_ids: PackedStringArray = PackedStringArray()
var _river: int = 0
var _daily: Button
var _logbook: Button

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
	_continue.visible = VoyageSim.can_resume(
		SaveProfile.voyage(Save.data), Platform.entitlements.is_full_game()
	)
	# One yellow button: the thing the player most likely wants.
	_play.theme_type_variation = &"" if _continue.visible else &"PrimaryButton"
	UiOverlay.focus(_continue if _continue.visible else _play)
	Juice.slide_in(_content, Vector2(-60.0, 0.0), 0.4)
	Audio.music.play(MusicBook.MENU)
	var lobby: PlatformLobby = Platform.backend.lobby()
	lobby.invite_accepted.connect(_on_invite)
	var from_launch: String = GameSession.pending_invite
	GameSession.pending_invite = ""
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
func open_lobby(invite: String = "") -> LobbyScreen:
	var screen: LobbyScreen = LobbyScreen.new()
	screen.river = _river
	screen.invite = invite
	UiOverlay.open(_content, screen, self)
	return screen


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


## After a crash or a lost connection the way back to the crew is one press.
func _build_rejoin() -> void:
	var crew: Dictionary = SaveProfile.last_crew(Save.data)
	if VoyageState.text(crew, "kind").is_empty():
		return
	var button: Button = Button.new()
	button.name = "Rejoin"
	button.text = "MENU_REJOIN"
	button.custom_minimum_size = _friends.custom_minimum_size
	button.pressed.connect(_on_rejoin.bind(crew))
	_friends.add_sibling(button)


func _on_rejoin(crew: Dictionary) -> void:
	var screen: LobbyScreen = LobbyScreen.new()
	screen.river = _river
	screen.rejoin = crew
	UiOverlay.open(_content, screen, self)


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


func _on_hat(index: int) -> void:
	SaveProfile.set_hat(Save.data, _hat_ids[index])
	Save.save_game()
	_backdrop.set_hat(_hat_ids[index])


func _on_continue() -> void:
	Audio.play_ui(&"ui_confirm")
	var saved: Dictionary = SaveProfile.voyage(Save.data)
	GameSession.start_solo(maxi(VoyageSim.saved_river(saved), 0), saved)
	SceneRouter.go_to_game()


func _on_play() -> void:
	# The very first voyage starts at once: nothing to choose yet, and the river teaches.
	if SaveProfile.runs(Save.data) == 0:
		Audio.play_ui(&"ui_confirm")
		GameSession.start_solo(_river)
		GameSession.choose(0, DifficultyDefs.Level.NORMAL)
		SceneRouter.go_to_game()
		return
	var screen: VoyageScreen = VoyageScreen.new()
	screen.river = _river
	UiOverlay.open(_content, screen, self)


func _on_daily() -> void:
	UiOverlay.open(_content, DailyScreen.new(), self)


func _on_logbook() -> void:
	UiOverlay.open(_content, LogbookScreen.new(), self)


## An invite counts wherever the player is: on the crew screen, in the settings, anywhere.
func _on_invite(id: String) -> void:
	var screen: Node = find_child("LobbyScreen", false, false)
	if screen is LobbyScreen:
		var lobby: LobbyScreen = screen
		lobby.follow_invite(id)
	elif _is_blocked():
		GameSession.pending_invite = id
		SceneRouter.go_to_menu()
	else:
		open_lobby(id)


func _on_settings() -> void:
	var screen: Control = SETTINGS_SCENE.instantiate()
	UiOverlay.open(_content, screen, self)


func _on_quit() -> void:
	if not _quit.visible:
		return
	var dialog: ConfirmDialog = ConfirmDialog.create("QUIT_TITLE", "QUIT_TEXT", "QUIT_CONFIRM")
	UiOverlay.open(_content, dialog, self)
	dialog.finished.connect(_on_quit_answer)


func _on_quit_answer(confirmed: bool) -> void:
	if confirmed:
		SceneRouter.quit_game()
