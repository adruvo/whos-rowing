extends "res://tools/playtest_base.gd"
## Scripted solo playtests. Each drives the real game with simulated keys and the
## AutoPilot and saves PNGs to out/<scenario>/.
##
##   --autoplay=smoke   full tour: menu, settings, crew screen, a whole voyage with pause,
##                      boatyard and resume from the save, then a lost voyage
##   --autoplay=peek    a quick look at one leg (--river=N --leg=N)
##   --autoplay=falls   the first waterfall, before, in the air and after the landing
##                      (--river=N --leg=N, by default the third leg of the first river)
##   --autoplay=steam   needs the Steam client: Host on the crew screen must open a real
##                      Steam lobby (tools\steam_lobby_check.cmd). Prints no ids or names
##                      and takes no screenshots (the roster shows the account name).
## Options: --speed=N (game speed between screenshots), --demo (two leg demo voyage).
##
## Run: tools\autoplay.cmd [WxH] [scenario]
## Exit code 0 means every step saw what it expected.

const SEED: int = 4242


func _run() -> void:
	if argument == "peek":
		await _peek()
	elif argument == "falls":
		await _falls()
	elif argument == "steam":
		await _steam()
	else:
		await _smoke()


func _smoke() -> void:
	await _wait(1.2)
	_expect_scene("MainMenu")
	await _shot("menu")
	await _menu_and_settings()
	await _crew_screen()
	if _failed:
		return
	# A whole voyage.
	GameSession.seed_value = SEED
	_focus("Play")
	await _key(KEY_ENTER)
	await _wait(1.2)
	_expect_scene("Game")
	if _failed:
		return
	await _shot("dock_start")
	await _carry_one_crate_by_hand()
	var game: Game = _game()
	game.pilots[0] = AutoPilot.new(0, 7, 0.08)
	var leg: int = 0
	while not _failed and game.voyage.phase != VoyageSim.Phase.ENDED:
		await _play_leg(leg, leg == 0)
		if game.voyage.phase == VoyageSim.Phase.ENDED:
			break
		await _yard(leg)
		if leg == 0:
			await _leave_and_resume()
			game = _game()
			if game == null:
				return
			game.pilots[0] = AutoPilot.new(0, 7, 0.08)
			await _key(KEY_ENTER)
			await _wait(0.6)
		leg += 1
	if _failed:
		return
	await _wait(1.2)
	_expect_node("EndPanel")
	if not game.voyage.won:
		_fail("the scripted voyage should be won")
	await _shot("end_won")
	_report_frames()
	# A lost voyage: a careless crew on a boat that is one bump from sinking.
	_focus("Again")
	await _key(KEY_ENTER)
	await _wait(1.0)
	game.pilots[0] = AutoPilot.new(0, 3, 0.5)
	Engine.time_scale = _speed
	await _until(func() -> bool: return game.voyage.leg.phase == LegSim.Phase.RIVER, 120.0)
	game.voyage.leg.boat.hull = 0.5
	# Shoved at the bank until it hits: the real collision and sinking rules decide.
	await _until(
		func() -> bool:
			game.voyage.leg.boat.velocity.x = 7.0
			return game.voyage.phase == VoyageSim.Phase.ENDED,
		60.0
	)
	Engine.time_scale = 1.0
	await _wait(1.2)
	_expect_node("EndPanel")
	if game.voyage.won:
		_fail("the sunk voyage should be lost")
	await _shot("end_lost")
	_focus("Menu")
	await _key(KEY_ENTER)
	await _wait(1.4)
	_expect_scene("MainMenu")
	await _shot("menu_after_voyages")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_expect_node("ConfirmDialog")
	await _shot("quit_confirm")


## A quick look: the menu, the dock and a few moments on the river.
func _peek() -> void:
	await _wait(1.5)
	await _shot("menu")
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var river: String = DevTools.argument(arguments, "--river")
	var leg_number: String = DevTools.argument(arguments, "--leg")
	await _open_leg(river.to_int(), leg_number.to_int())
	var game: Game = _game()
	await _shot("dock")
	var leg: LegSim = game.voyage.leg
	Engine.time_scale = _speed
	await _until(func() -> bool: return leg.phase != LegSim.Phase.DOCK, 100.0)
	for index: int in 6:
		Engine.time_scale = 1.0
		await _wait(1.0)
		await _shot("river_%d" % index)
		Engine.time_scale = _speed
		var target: float = leg.progress() + 0.16
		await _until(func() -> bool: return leg.progress() >= target or leg.is_done(), 100.0)
	Engine.time_scale = 1.0


## Starts a solo voyage and jumps to one of its legs.
func _open_leg(river: int, leg_number: int) -> void:
	GameSession.seed_value = SEED
	GameSession.start_solo(river)
	SceneRouter.go_to_game()
	await _wait(1.5)
	var game: Game = _game()
	if leg_number > 0:
		game.voyage.leg_index = leg_number
		game.voyage.start_leg()
		game.play_leg_again()
		await _wait(0.5)
	game.pilots[0] = AutoPilot.new(0, 7, 0.08)


func _falls() -> void:
	await _wait(1.0)
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var leg_number: String = DevTools.argument(arguments, "--leg")
	await _open_leg(
		DevTools.argument(arguments, "--river").to_int(),
		leg_number.to_int() if not leg_number.is_empty() else 2
	)
	var leg: LegSim = _game().voyage.leg
	if leg.river.falls.is_empty():
		_fail("this leg has no waterfall")
		return
	Engine.time_scale = _speed
	var lip: float = leg.river.falls[0]
	await _until(func() -> bool: return leg.boat.position.y > lip - 12.0 or leg.is_done(), 200.0)
	Engine.time_scale = 0.5
	_measure = true
	await _until(func() -> bool: return leg.boat.position.y > lip - 1.0, 60.0)
	await _shot("before")
	for ticks: int in [26, 14, 4]:
		await _until(
			func() -> bool: return leg.boat.position.y > lip and leg.boat.air_ticks <= ticks, 30.0
		)
		await _shot("air_%d" % ticks)
	await _until(func() -> bool: return leg.boat.air_ticks == 0, 30.0)
	await _wait(0.12)
	await _shot("landing")
	await _wait(0.5)
	await _shot("after")
	await _wait(1.5)
	await _shot("back_behind")
	_measure = false
	_report_frames()


func _menu_and_settings() -> void:
	_focus("Hat")
	await _key(KEY_RIGHT)
	await _wait(0.4)
	await _shot("menu_hat")
	await _key(KEY_LEFT)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _shot("menu_gamepad_hints")
	_focus("Settings")
	await _key(KEY_ENTER)
	await _wait(0.5)
	_expect_node("SettingsScreen")
	await _shot("settings")
	for step: int in 6:
		await _key(KEY_DOWN)
	await _key(KEY_RIGHT)
	await _wait(0.3)
	await _shot("settings_slovak")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	await _shot("menu_slovak")
	Settings.set_language("en")
	await _wait(0.2)


func _crew_screen() -> void:
	_focus("Friends")
	await _key(KEY_ENTER)
	await _wait(0.5)
	_expect_node("LobbyScreen")
	await _shot("crew")
	var screen: LobbyScreen = get_tree().current_scene.find_child("LobbyScreen", true, false)
	if screen == null:
		return
	screen.port = _port + 7
	if not screen.host_direct():
		_fail("hosting on localhost failed")
	await _wait(0.4)
	await _shot("crew_hosting")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	if get_tree().current_scene.find_child("LobbyScreen", true, false) != null:
		_fail("the crew screen should close on cancel")


## Real key presses: walk to the nearest crate, grab it, turn around.
func _carry_one_crate_by_hand() -> void:
	var game: Game = _game()
	var leg: LegSim = game.voyage.leg
	var me: CrewMember = leg.crew.members[0]
	var crate: CrateState = leg.cargo.nearest(CrateState.Zone.DOCK, me.position, 100.0)
	if crate == null:
		_fail("no crates on the dock")
		return
	for step: int in 200:
		var offset: Vector2 = crate.position + Vector2(0.9, 0.0) - me.position
		if offset.length() < 0.25:
			break
		_steer_keys(offset)
		await get_tree().process_frame
	_steer_keys(Vector2.ZERO)
	await _key(KEY_F)
	await _wait(0.3)
	if me.held < 0:
		_fail("pressing grab next to a crate should pick it up")
	Input.action_press(&"move_right")
	await _wait(0.5)
	Input.action_release(&"move_right")
	await _shot("dock_carrying")


func _steer_keys(offset: Vector2) -> void:
	_set_action(&"move_right", offset.x > 0.12)
	_set_action(&"move_left", offset.x < -0.12)
	_set_action(&"move_up", offset.y > 0.12)
	_set_action(&"move_down", offset.y < -0.12)


func _set_action(action: StringName, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


## Lets the pilot play one leg and takes the screenshots on the way.
func _play_leg(leg_index: int, detailed: bool) -> void:
	var game: Game = _game()
	var leg: LegSim = game.voyage.leg
	Engine.time_scale = _speed
	await _until(func() -> bool: return leg.cargo.aboard_count() >= 3 or leg.is_done(), 100.0)
	if detailed:
		Engine.time_scale = 1.0
		await _wait(0.4)
		await _shot("dock_loading")
		Engine.time_scale = _speed
	await _until(func() -> bool: return leg.phase != LegSim.Phase.DOCK, 100.0)
	Engine.time_scale = 1.0
	_measure = true
	await _wait(1.5)
	await _shot("leg%d_cast_off" % (leg_index + 1))
	if detailed:
		await _wait(4.0)
		await _shot("river_rowing")
		await _key(KEY_ESCAPE)
		await _wait(0.5)
		_expect_node("PauseMenu")
		await _shot("pause")
		var tick: int = leg.tick
		await _wait(0.5)
		if leg.tick != tick:
			_fail("the solo game should stand still while paused")
		await _key(KEY_ESCAPE)
		await _wait(0.4)
	_measure = false
	Engine.time_scale = _speed
	var bumps: int = leg.bumps
	var shots: int = 0
	var next_progress: float = 0.3
	var flown: float = -1.0
	while not leg.is_done() and not _failed:
		await get_tree().process_frame
		if leg.boat.air_ticks > 0 and leg.boat.air_ticks < 22 and flown != leg.boat.position.y:
			flown = await _shoot_flight(leg, leg_index)
		var busy: bool = leg.bumps > bumps + 1 and shots < 2
		if busy or leg.progress() >= next_progress:
			if not busy:
				next_progress += 0.3
			else:
				shots += 1
			bumps = leg.bumps
			Engine.time_scale = 1.0
			_measure = true
			await _wait(0.5)
			await _shot("leg%d_%s" % [leg_index + 1, "bump" if busy else "river"])
			_measure = false
			Engine.time_scale = _speed
		if leg.river_ticks > leg.par_ticks() * 4:
			_fail("leg %d did not end" % leg_index)
	Engine.time_scale = 1.0
	await _wait(1.6)


## One picture in the air and one right after the landing. Returns where the boat landed.
func _shoot_flight(leg: LegSim, leg_index: int) -> float:
	Engine.time_scale = 1.0
	await _shot("leg%d_waterfall" % (leg_index + 1))
	await _until(func() -> bool: return leg.boat.air_ticks == 0, 10.0)
	await _wait(0.12)
	await _shot("leg%d_splashdown" % (leg_index + 1))
	Engine.time_scale = _speed
	return leg.boat.position.y


## Result and boatyard between two legs.
func _yard(leg_index: int) -> void:
	_expect_node("ResultPanel")
	await _shot("leg%d_result" % (leg_index + 1))
	await _key(KEY_ENTER)
	await _wait(0.7)
	_expect_node("ShopPanel")
	if _failed:
		return
	var game: Game = _game()
	var coins: int = game.voyage.coins
	var bought: int = 0
	for id: String in ["high_rails", "repair", "big_blades", "grippy_deck", "horn", "hull_plates"]:
		if not game.voyage.blocked_reason(id).is_empty() or bought >= 2:
			continue
		_focus("Buy_" + id)
		await _key(KEY_ENTER)
		bought += 1
	await _wait(0.3)
	if bought > 0 and game.voyage.coins >= coins:
		_fail("buying should cost coins")
	await _shot("leg%d_shop" % (leg_index + 1))
	if leg_index > 0:
		_focus("Continue")
		await _key(KEY_ENTER)
		await _wait(0.6)


## Pause in the boatyard, back to the menu, continue the saved voyage.
func _leave_and_resume() -> void:
	var coins: int = _game().voyage.coins
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_expect_node("PauseMenu")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _wait(0.5)
	_expect_node("ConfirmDialog")
	await _shot("pause_leave_confirm")
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	await _wait(1.4)
	_expect_scene("MainMenu")
	_expect_node("Continue")
	await _shot("menu_continue")
	if _failed:
		return
	_focus("Continue")
	await _key(KEY_ENTER)
	await _wait(1.4)
	_expect_scene("Game")
	_expect_node("ShopPanel")
	if _game() != null and _game().voyage.coins != coins:
		_fail("the resumed voyage should keep its coins")
	await _shot("resumed_in_shop")
	_focus("Continue")


## The Host button with a running Steam client: a real lobby, the game session hosted on
## its peer, the invite call. Writes no stats and leaves the lobby again.
func _steam() -> void:
	await _wait(1.5)
	var lobby: PlatformLobby = Platform.backend.lobby()
	if not lobby.is_available() or lobby is LocalLobby:
		_fail("no Steam lobby: is Steam running, and was this started without NO_STEAM?")
		return
	_focus("Friends")
	await _key(KEY_ENTER)
	await _wait(0.5)
	_expect_node("LobbyScreen")
	var screen: LobbyScreen = get_tree().current_scene.find_child("LobbyScreen", true, false)
	if screen == null:
		return
	_focus("Host")
	await _key(KEY_ENTER)
	await _until(func() -> bool: return screen.session().is_host(), 20.0)
	if _failed:
		return
	var peer_class: String = "none"
	if screen.session().peer() != null:
		peer_class = screen.session().peer().get_class()
	print(
		(
			"STEAM lobby: in_lobby=%s owner=%s members=%d id_digits=%d peer=%s players=%d"
			% [
				lobby.is_in_lobby(),
				lobby.is_owner(),
				lobby.member_ids().size(),
				lobby.lobby_id().length(),
				peer_class,
				screen.session().player_count()
			]
		)
	)
	if not lobby.is_in_lobby() or not lobby.is_owner() or lobby is LocalLobby:
		_fail("hosting did not create a Steam lobby")
	print(
		(
			"STEAM invite dialog call returned %s (false without the overlay)"
			% lobby.show_invite_dialog()
		)
	)
	await _wait(1.0)
	await _key(KEY_ESCAPE)
	await _wait(1.0)
	print("STEAM after leaving: in_lobby=%s" % lobby.is_in_lobby())
	if lobby.is_in_lobby():
		_fail("closing the crew screen should leave the lobby")
