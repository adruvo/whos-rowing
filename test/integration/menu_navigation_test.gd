extends GdUnitTestSuite
## Walks the real main menu scene with simulated keyboard and gamepad input.

const MENU: String = "res://src/ui/main_menu/main_menu.tscn"

var _dir: String


func before() -> void:
	_dir = create_temp_dir("menu_navigation")


func before_test() -> void:
	var settings_path: String = _dir.path_join("settings.cfg")
	if FileAccess.file_exists(settings_path):
		DirAccess.remove_absolute(settings_path)
	Settings.use_path(settings_path)
	Settings.set_language("en")
	Settings.set_reduced_motion(true)
	Settings.set_welcomed()
	Save.use_path(_dir.path_join("save.json"))
	InputHints.set_device(InputGlyphs.Device.KEYBOARD)


func after() -> void:
	Settings.set_reduced_motion(false)
	InputHints.set_device(InputGlyphs.Device.KEYBOARD)


func _focused() -> String:
	var owner_control: Control = get_viewport().gui_get_focus_owner()
	return String(owner_control.name) if owner_control != null else ""


func _key(runner: GdUnitSceneRunner, key: Key) -> void:
	runner.simulate_key_pressed(key)
	await runner.await_input_processed()
	await runner.simulate_frames(2)


func _pad(runner: GdUnitSceneRunner, button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await runner.await_input_processed()
	await runner.simulate_frames(2)


func _open_settings(runner: GdUnitSceneRunner) -> void:
	var settings: Button = runner.find_child("Settings")
	settings.grab_focus()
	await _key(runner, KEY_ENTER)


func test_play_is_focused_first() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	assert_str(_focused()).is_equal("Play")


func test_keyboard_moves_focus_down_and_up() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Friends")
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Daily")
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Hat")
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Logbook")
	await _key(runner, KEY_RIGHT)
	assert_str(_focused()).is_equal("Settings")
	await _key(runner, KEY_DOWN)
	assert_str(_focused()).is_equal("Quit")
	await _key(runner, KEY_UP)
	assert_str(_focused()).is_equal("Logbook")


func test_gamepad_moves_focus_and_switches_hints() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	var hints: HintBar = runner.find_child("Hints")
	assert_array(Array(hints.shown_glyphs())).is_equal(["Enter", "Escape"])
	await _pad(runner, JOY_BUTTON_DPAD_DOWN)
	assert_str(_focused()).is_equal("Friends")
	assert_array(Array(hints.shown_glyphs())).is_equal(["A", "B"])
	await _key(runner, KEY_UP)
	assert_array(Array(hints.shown_glyphs())).is_equal(["Enter", "Escape"])


func test_enter_opens_settings_and_escape_returns_focus() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _open_settings(runner)
	var screen: SettingsScreen = runner.find_child("SettingsScreen")
	assert_object(screen).is_not_null()
	assert_object(get_viewport().gui_get_focus_owner()).is_instanceof(HSlider)
	await _key(runner, KEY_ESCAPE)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("SettingsScreen", true, false)).is_null()
	assert_str(_focused()).is_equal("Settings")


func test_gamepad_a_opens_settings_and_b_closes_it() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	for step: int in 4:
		await _pad(runner, JOY_BUTTON_DPAD_DOWN)
	await _pad(runner, JOY_BUTTON_DPAD_RIGHT)
	assert_str(_focused()).is_equal("Settings")
	await _pad(runner, JOY_BUTTON_A)
	assert_object(runner.find_child("SettingsScreen")).is_not_null()
	await _pad(runner, JOY_BUTTON_B)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("SettingsScreen", true, false)).is_null()


func test_settings_slider_changes_volume_with_keyboard() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _open_settings(runner)
	await _key(runner, KEY_LEFT)
	await _key(runner, KEY_LEFT)
	assert_float(Settings.data.master_volume).is_equal_approx(0.9, 0.001)
	await _key(runner, KEY_ESCAPE)
	var saved: SettingsData = SettingsData.new()
	saved.load_from(_dir.path_join("settings.cfg"))
	assert_float(saved.master_volume).is_equal_approx(0.9, 0.001)


func test_settings_focus_cannot_escape_to_the_menu_below() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _open_settings(runner)
	var screen: SettingsScreen = runner.find_child("SettingsScreen")
	for step: int in 30:
		await _key(runner, KEY_DOWN)
		var focused: Control = get_viewport().gui_get_focus_owner()
		assert_bool(focused != null and screen.is_ancestor_of(focused)).is_true()


func test_language_cycle_switches_texts_live() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _open_settings(runner)
	# The voice volume row is hidden while voice chat is off.
	for step: int in 8:
		await _key(runner, KEY_DOWN)
	assert_object(get_viewport().gui_get_focus_owner()).is_instanceof(OptionCycle)
	var cycle: OptionCycle = get_viewport().gui_get_focus_owner()
	assert_str(cycle.current_text()).is_equal("English")
	await _key(runner, KEY_RIGHT)
	assert_str(cycle.current_text()).is_equal("Slovenčina")
	assert_str(TranslationServer.get_locale()).is_equal("sk")
	assert_str(tr("MENU_PLAY")).is_equal("Veslovať sám")
	await _key(runner, KEY_LEFT)
	assert_str(TranslationServer.get_locale()).is_equal("en")


func test_rebinding_a_key_from_the_settings_screen() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _open_settings(runner)
	var screen: SettingsScreen = runner.find_child("SettingsScreen")
	var heads: Control = runner.find_child("BindingHeads")
	assert_bool(heads.visible and heads.size.y > 20.0).is_true()
	for step: int in 15:
		await _key(runner, KEY_DOWN)
	# The pad button stands beside the key, whatever device was used last; the focus comes
	# down from the switches on the right into the pad column.
	var pad: Button = get_viewport().gui_get_focus_owner()
	assert_str(pad.text).is_equal(InputGlyphs.action_text(&"move_up", InputGlyphs.Device.GAMEPAD))
	assert_str(pad.text).is_not_equal("-")
	await _key(runner, KEY_LEFT)
	var button: Button = get_viewport().gui_get_focus_owner()
	assert_str(button.text).is_equal("W")
	await _key(runner, KEY_ENTER)
	assert_bool(screen.is_listening()).is_true()
	await _key(runner, KEY_I)
	assert_bool(screen.is_listening()).is_false()
	assert_str(button.text).is_equal("I")
	assert_str(InputGlyphs.action_text(&"move_up", InputGlyphs.Device.KEYBOARD)).is_equal("I")
	await _key(runner, KEY_ENTER)
	await _key(runner, KEY_ESCAPE)
	assert_bool(screen.is_listening()).is_false()
	assert_str(button.text).is_equal("I")
	Settings.reset_bindings()


func test_the_voice_volume_shows_only_while_voice_chat_is_on() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _open_settings(runner)
	var row: Control = runner.find_child("VoiceVolume")
	assert_bool(row.visible).is_false()
	for step: int in 3:
		await _key(runner, KEY_DOWN)
	assert_object(get_viewport().gui_get_focus_owner()).is_instanceof(OptionCycle)
	await _key(runner, KEY_RIGHT)
	assert_bool(row.visible).is_true()
	await _key(runner, KEY_LEFT)
	assert_bool(row.visible).is_false()
	assert_int(Settings.data.voice_mode).is_equal(SettingsData.VoiceMode.OFF)


func test_escape_asks_before_quitting_and_cancel_is_default() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_ESCAPE)
	var dialog: ConfirmDialog = runner.find_child("ConfirmDialog")
	assert_object(dialog).is_not_null()
	assert_object(get_viewport().gui_get_focus_owner()).is_same(dialog.cancel_button())
	await _key(runner, KEY_RIGHT)
	assert_object(get_viewport().gui_get_focus_owner()).is_same(dialog.confirm_button())
	await _key(runner, KEY_LEFT)
	await _key(runner, KEY_ENTER)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("ConfirmDialog", true, false)).is_null()
	assert_str(_focused()).is_equal("Play")


func test_best_score_is_shown_from_save() -> void:
	SaveProfile.record_run(Save.data, 12, 12)
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	var label: Label = runner.find_child("BestScore")
	assert_str(label.text).is_equal("Best voyage: 12 coins")
	Save.data = SaveMigrations.defaults()


func test_hat_picker_saves_the_hat_and_lists_only_unlocked_hats() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	var hat: OptionCycle = runner.find_child("Hat")
	assert_str(tr(hat.current_text())).is_equal("Captain")
	hat.grab_focus()
	await _key(runner, KEY_RIGHT)
	assert_str(SaveProfile.hat(Save.data)).is_equal("bucket")
	await _key(runner, KEY_RIGHT)
	assert_str(SaveProfile.hat(Save.data)).is_equal("none")
	Save.data = SaveMigrations.defaults()


func test_continue_shows_only_with_a_saved_voyage() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	var button: Button = runner.find_child("Continue")
	assert_bool(button.visible).is_false()
	var voyage: VoyageSim = VoyageSim.new(0, 1, 5)
	voyage.coins = 77
	SaveProfile.set_voyage(Save.data, voyage.to_dict())
	var second: GdUnitSceneRunner = scene_runner(MENU)
	await second.simulate_frames(3)
	var shown: Button = second.find_child("Continue")
	assert_bool(shown.visible).is_true()
	assert_str(_focused()).is_equal("Continue")
	Save.data = SaveMigrations.defaults()


func test_friends_opens_the_crew_screen_and_hosting_lists_the_player() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	var screen: LobbyScreen = runner.find_child("LobbyScreen")
	assert_object(screen).is_not_null()
	assert_str(_focused()).is_equal("Host")
	screen.port = EnetTransport.free_port()
	assert_bool(screen.host_direct()).is_true()
	await runner.simulate_frames(3)
	assert_int(screen.session().player_count()).is_equal(1)
	assert_str(_focused()).is_equal("CastOff")
	var invite: Button = runner.find_child("Invite")
	assert_bool(invite.visible).is_false()
	await _key(runner, KEY_ESCAPE)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("LobbyScreen", true, false)).is_null()
	assert_str(_focused()).is_equal("Friends")


## The heart of a captain beats on a thread: it must stop before the engine takes the scripts apart.
func test_a_crew_ends_with_the_game() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	var screen: LobbyScreen = runner.find_child("LobbyScreen")
	screen.port = EnetTransport.free_port()
	assert_bool(screen.host_direct()).is_true()
	var session: NetSession = screen.session()
	assert_bool(session.is_active()).is_true()
	Events.game_closing.emit()
	assert_bool(session.is_active()).is_false()
	screen.close()
	await runner.simulate_frames(3)


func test_cancel_leaves_the_crew_screen_from_the_address_field() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	await _pad(runner, JOY_BUTTON_DPAD_DOWN)
	assert_str(_focused()).is_equal("Address")
	await _pad(runner, JOY_BUTTON_DPAD_RIGHT)
	assert_str(_focused()).is_equal("Join")
	await _pad(runner, JOY_BUTTON_DPAD_LEFT)
	assert_str(_focused()).is_equal("Address")
	await _pad(runner, JOY_BUTTON_B)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("LobbyScreen", true, false)).is_null()
	assert_str(_focused()).is_equal("Friends")


func test_joining_nobody_reports_a_failure_and_stays_usable() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	var screen: LobbyScreen = runner.find_child("LobbyScreen")
	screen.port = EnetTransport.free_port()
	assert_bool(screen.join_direct("not an address at all")).is_false()
	assert_bool(screen.session().is_active()).is_false()
	screen.close()
	await runner.simulate_frames(3)


func test_an_invite_counts_while_the_crew_screen_is_open() -> void:
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	var screen: LobbyScreen = runner.find_child("LobbyScreen")
	screen.port = EnetTransport.free_port()
	assert_bool(screen.host_direct()).is_true()
	await runner.simulate_frames(3)
	# The crew of the invite is gone: out of the own crew, and the screen says why.
	Platform.backend.lobby().invite_accepted.emit("no such lobby")
	await runner.simulate_frames(3)
	assert_bool(screen.session().is_active()).is_false()
	assert_str(screen.status_text()).is_equal("LOBBY_INVITE_FAILED")
	screen.close()
	await runner.simulate_frames(3)


func test_a_guest_who_never_picked_a_hat_does_not_look_like_the_captain() -> void:
	Save.data = SaveMigrations.defaults()
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	assert_bool(SaveProfile.has_chosen_hat(Save.data)).is_false()
	await _key(runner, KEY_DOWN)
	await _key(runner, KEY_ENTER)
	var screen: LobbyScreen = runner.find_child("LobbyScreen")
	screen.port = EnetTransport.free_port()
	screen.join_direct("127.0.0.1")
	assert_str(SaveProfile.hat(Save.data)).is_equal(LobbyScreen.GUEST_HAT)
	screen.close()
	await runner.simulate_frames(3)


func test_row_solo_opens_the_voyage_screen_after_the_first_voyage() -> void:
	SaveProfile.record_voyage(Save.data, 300, 6, 0, 40, true, 4)
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	await _key(runner, KEY_ENTER)
	var screen: VoyageScreen = runner.find_child("VoyageScreen")
	assert_object(screen).is_not_null()
	assert_str(_focused()).is_equal("CastOff")
	var boat: OptionCycle = runner.find_child("Boat")
	var level: OptionCycle = runner.find_child("Difficulty")
	# One won voyage and four contracts open both new boats.
	var boat_row: Control = boat.get_parent()
	assert_bool(boat_row.visible).is_true()
	boat.grab_focus()
	await _key(runner, KEY_RIGHT)
	level.grab_focus()
	await _key(runner, KEY_RIGHT)
	assert_int(screen.choice.boat()).is_equal(1)
	assert_int(screen.choice.level()).is_equal(DifficultyDefs.Level.WILD)
	var info: Label = runner.find_child("Info")
	assert_str(info.text).contains(tr("HULL_TUB_DESC"))
	var kind: OptionCycle = runner.find_child("Kind")
	kind.grab_focus()
	# From the map of the season to a long voyage.
	assert_bool(screen.choice.is_stage()).is_true()
	await _key(runner, KEY_RIGHT)
	assert_bool(screen.choice.is_stage()).is_false()
	var river: OptionCycle = runner.find_child("River")
	river.grab_focus()
	# The newest river is picked, the daily river comes after the last one.
	await _key(runner, KEY_RIGHT)
	assert_bool(screen.choice.is_daily()).is_true()
	var level_row: Control = level.get_parent()
	assert_bool(level_row.visible).is_false()
	await _key(runner, KEY_ESCAPE)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("VoyageScreen", true, false)).is_null()
	assert_str(_focused()).is_equal("Play")
	Save.data = SaveMigrations.defaults()


func test_daily_and_logbook_screens_open_and_close() -> void:
	SaveProfile.add_stats(Save.data, {"legs_delivered": 3})
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	var daily: Button = runner.find_child("Daily")
	daily.grab_focus()
	await _key(runner, KEY_ENTER)
	assert_object(runner.find_child("DailyScreen")).is_not_null()
	assert_str(_focused()).is_equal("Row")
	var note: Label = runner.find_child("BoardOff")
	assert_object(note).is_not_null()
	await _key(runner, KEY_ESCAPE)
	await runner.simulate_frames(3)
	assert_str(_focused()).is_equal("Daily")
	var logbook: Button = runner.find_child("Logbook")
	logbook.grab_focus()
	await _key(runner, KEY_ENTER)
	assert_object(runner.find_child("LogbookScreen")).is_not_null()
	# Earned entries come first and take the focus.
	assert_str(_focused()).is_equal("first_leg")
	var count: Label = runner.find_child("Count")
	assert_str(count.text).is_equal("1 of 40 entries")
	await _key(runner, KEY_ESCAPE)
	await runner.simulate_frames(3)
	assert_str(_focused()).is_equal("Logbook")
	Save.data = SaveMigrations.defaults()


func test_first_launch_asks_once_and_credits_open() -> void:
	Settings.data.welcomed = false
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(4)
	assert_object(runner.find_child("WelcomeScreen", true, false)).is_not_null()
	assert_str(_focused()).is_equal("Language")
	var go: Button = runner.find_child("Go", true, false)
	go.grab_focus()
	await _key(runner, KEY_ENTER)
	await runner.simulate_frames(3)
	assert_object(runner.find_child("WelcomeScreen", true, false)).is_null()
	assert_bool(Settings.data.welcomed).is_true()
	var credits: Button = runner.find_child("Credits", true, false)
	credits.grab_focus()
	await _key(runner, KEY_ENTER)
	assert_object(runner.find_child("CreditsScreen", true, false)).is_not_null()
	assert_str(_focused()).is_equal("Back")
	await _key(runner, KEY_ESCAPE)
	await runner.simulate_frames(3)
	assert_str(_focused()).is_equal("Credits")


## The captain's game ended: a guest hosts the saved voyage with one press, at the leg it was on.
func test_a_guest_takes_the_helm_of_the_saved_voyage() -> void:
	EnetTransport.usual_port = EnetTransport.free_port()
	var before: Dictionary = Save.data.duplicate(true)
	SaveProfile.set_crew_voyage(Save.data, VoyageSim.new(0, 2, 5).to_dict(), ["Ann", "Bob"])
	var runner: GdUnitSceneRunner = scene_runner(MENU)
	await runner.simulate_frames(3)
	var helm: Button = runner.find_child("TakeHelm", true, false)
	assert_object(helm).is_not_null()
	helm.grab_focus()
	await _key(runner, KEY_ENTER)
	await runner.simulate_frames(3)
	var lobby: LobbyScreen = runner.find_child("LobbyScreen", true, false)
	assert_bool(lobby.session().is_host()).is_true()
	var plan: Dictionary = NetWire.read_plan(lobby.session().plan_bytes)
	assert_int(VoyageState.number(plan, "leg")).is_equal(1)
	lobby.close()
	Save.data = before
