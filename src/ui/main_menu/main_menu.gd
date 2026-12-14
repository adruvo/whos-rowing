extends Control
## Main menu over the live river: row solo, continue a voyage, play with friends, pick a
## hat and a river, settings, quit. Works with keyboard, gamepad, mouse and touch.

const SETTINGS_SCENE: PackedScene = preload("res://src/ui/settings/settings_screen.tscn")

## The invite the game was started with is followed once, not after every voyage.
static var _launch_invite_used: bool = false

var _hat_ids: PackedStringArray = PackedStringArray()
var _rivers: PackedInt32Array = PackedInt32Array()
var _river: int = 0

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
	var river_names: PackedStringArray = PackedStringArray()
	var won: int = SaveProfile.stats(Save.data)["voyages_won"]
	_rivers = RiverDefs.unlocked(won, full)
	for river: int in _rivers:
		river_names.append(RiverDefs.name_key(river))
	if _rivers.size() > 1:
		var picker: OptionCycle = _option("MENU_RIVER", river_names, 0)
		picker.name = "River"
		picker.selected.connect(_on_river)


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


func _on_river(index: int) -> void:
	_river = _rivers[index]


func _on_continue() -> void:
	Audio.play_ui(&"ui_confirm")
	var saved: Dictionary = SaveProfile.voyage(Save.data)
	GameSession.start_solo(maxi(VoyageSim.saved_river(saved), 0), saved)
	SceneRouter.go_to_game()


func _on_play() -> void:
	Audio.play_ui(&"ui_confirm")
	GameSession.start_solo(_river)
	SceneRouter.go_to_game()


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
