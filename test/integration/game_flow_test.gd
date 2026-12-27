extends GdUnitTestSuite
## Runs the real game scene: a solo leg played by the AutoPilot, the panels between legs,
## pause, the save, and a host and a guest scene talking over ENet in one process.

const GAME: String = "res://src/game/game.tscn"

var _dir: String


func before() -> void:
	_dir = create_temp_dir("game_flow")
	DevTools.force_automated = true
	# The game waits for the river sounds, which a thread mixes. The tests count frames after that.
	while not Audio.prepare_river():
		await get_tree().process_frame


func before_test() -> void:
	Settings.use_path(_dir.path_join("settings.cfg"))
	Settings.set_language("en")
	Settings.set_reduced_motion(true)
	# The river court has its own test (whose_fault_scene_test).
	Settings.set_whose_fault(false)
	var save_path: String = _dir.path_join("save.json")
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	Save.use_path(save_path)
	Save.data = SaveMigrations.defaults()
	GameSession.leave()
	GameSession.seed_value = 4242


func after_test() -> void:
	GameSession.leave()
	GameSession.seed_value = 0
	Engine.time_scale = 1.0
	get_tree().paused = false


func after() -> void:
	DevTools.force_automated = false
	Settings.set_reduced_motion(false)
	Save.data = SaveMigrations.defaults()


func _game(runner: GdUnitSceneRunner) -> Game:
	var game: Game = runner.scene()
	return game


## The host seated the guest and the guest's last snapshot is at most 12 ticks behind.
func _caught_up(host_game: Game, guest_game: Game) -> bool:
	var gap: int = host_game.snapshot().tick - guest_game.snapshot().tick
	var seated: bool = host_game.voyage.leg.crew.members[1].state == CrewMember.State.SEATED
	return seated and gap >= 0 and gap <= 12


## Waits until the first leg is built (a piece per frame behind the curtain).
func _loaded(runner: GdUnitSceneRunner) -> void:
	var game: Game = _game(runner)
	var guard: int = 0
	while game.world.is_loading() and guard < 200:
		guard += 1
		await runner.simulate_frames(1)


## Steps the voyage directly (much faster than real time) until the leg is over.
func _finish_leg(game: Game, pilot: AutoPilot) -> void:
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	var guard: int = 0
	game.pilots[0] = pilot
	while game.voyage.phase == VoyageSim.Phase.LEG and guard < 30000:
		guard += 1
		inputs[0] = pilot.step(game.voyage.leg)
		game.voyage.step(inputs)
	game.publish()


func test_solo_game_starts_at_the_dock_with_hints_and_a_countdown() -> void:
	GameSession.start_solo(0)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	await runner.simulate_frames(10)
	var game: Game = _game(runner)
	assert_object(game.voyage).is_not_null()
	assert_int(game.voyage.phase).is_equal(VoyageSim.Phase.LEG)
	assert_int(game.snapshot().phase).is_equal(LegSim.Phase.DOCK)
	assert_int(game.state_int("legs")).is_equal(4)
	assert_str(game.hud.banner_text()).contains("Carry crates")
	assert_bool(game.hud.hint_id().is_empty()).is_false()
	assert_object(game.current_panel()).is_null()
	assert_int(game.world.crate_count()).is_equal(5)
	assert_object(game.river()).is_not_null()


func test_a_new_river_is_built_behind_a_curtain_before_anybody_rows() -> void:
	GameSession.start_solo(0)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	await runner.simulate_frames(3)
	var game: Game = _game(runner)
	assert_bool(game.world.is_loading()).is_true()
	assert_bool(game.curtain.is_down()).is_true()
	assert_int(game.voyage.leg.tick).is_equal(0)
	await _loaded(runner)
	assert_bool(game.world.is_loading()).is_false()
	assert_bool(game.world.scenery.is_built_for(game.river())).is_true()
	await runner.simulate_frames(20)
	assert_bool(game.curtain.is_down()).is_false()
	assert_int(game.voyage.leg.tick).is_greater(0)


func test_keyboard_input_reaches_the_sim() -> void:
	GameSession.start_solo(0)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	await runner.simulate_frames(5)
	await _loaded(runner)
	var game: Game = _game(runner)
	var me: CrewMember = game.voyage.leg.crew.members[0]
	var start: Vector2 = me.position
	Input.action_press(&"move_left")
	await runner.simulate_frames(30)
	Input.action_release(&"move_left")
	assert_float(me.position.x).is_less(start.x - 0.3)
	runner.simulate_key_pressed(KEY_E)
	await runner.await_input_processed()
	await runner.simulate_frames(6)
	# Too far from the seat or not: the press arrived as an event.
	assert_int(me.last_interact).is_equal(1)


func test_a_leg_ends_in_the_result_then_the_boatyard_then_the_next_leg() -> void:
	GameSession.start_solo(0)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	await runner.simulate_frames(5)
	var game: Game = _game(runner)
	_finish_leg(game, AutoPilot.new(0, 7, 0.0))
	await runner.simulate_frames(5)
	assert_int(game.voyage.phase).is_equal(VoyageSim.Phase.RESULT)
	var result: ResultPanel = runner.find_child("ResultPanel")
	assert_object(result).is_not_null()
	assert_object(game.current_panel()).is_same(result)
	var total: Label = result.find_child("Total", true, false)
	assert_str(total.text).is_equal("+%d" % game.voyage.last_result.total())
	assert_str(String(get_viewport().gui_get_focus_owner().name)).is_equal("Continue")
	# The voyage is saved from here on.
	assert_bool(SaveProfile.voyage(Save.data).is_empty()).is_false()
	game.command_ready()
	await runner.simulate_frames(5)
	var shop: ShopPanel = runner.find_child("ShopPanel")
	assert_object(shop).is_not_null()
	assert_object(runner.find_child("ResultPanel", true, false)).is_null()
	var coins: int = game.voyage.coins
	# Enough for one step of a kit, whatever the leg paid.
	game.voyage.coins = 200
	game.publish()
	await runner.simulate_frames(2)
	coins = 200
	assert_bool(shop.item_button("tinker").disabled).is_false()
	assert_bool(shop.item_button("repair").disabled).is_true()
	shop.item_button("tinker").pressed.emit()
	await runner.simulate_frames(3)
	assert_int(game.voyage.coins).is_equal(coins - ShopCatalog.cost("tinker", 1))
	# The next step costs more than what is left.
	assert_bool(shop.item_button("tinker").disabled).is_true()
	var shown: Label = shop.find_child("Coins", true, false)
	assert_str(shown.text).is_equal(str(game.voyage.coins))
	var saved: VoyageSim = VoyageSim.from_dict(SaveProfile.voyage(Save.data))
	assert_int(saved.level("tinker")).is_equal(2)
	assert_bool(BoatSpec.from_upgrades(saved.upgrades, 1).has_pump).is_true()
	# Only what is aboard is on sale.
	assert_object(shop.item_button("fisher")).is_not_null()
	assert_object(shop.item_button("circus")).is_null()
	game.command_buy("nothing")
	game.command_ready()
	await runner.simulate_frames(5)
	assert_int(game.voyage.leg_index).is_equal(1)
	assert_object(game.current_panel()).is_null()
	assert_int(game.snapshot().leg).is_equal(1)
	assert_int(game.world.crate_count()).is_equal(7)


func test_winning_the_voyage_records_stats_and_offers_another() -> void:
	GameSession.start_solo(0)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	await runner.simulate_frames(5)
	var game: Game = _game(runner)
	var pilot: AutoPilot = AutoPilot.new(0, 7, 0.0)
	for leg: int in 4:
		_finish_leg(game, pilot)
		await runner.simulate_frames(3)
		if game.voyage.phase == VoyageSim.Phase.ENDED:
			break
		game.command_ready()
		for id: String in ["repair", "tinker", "fisher"]:
			game.command_buy(id)
		game.command_ready()
		await runner.simulate_frames(3)
	assert_int(game.voyage.phase).is_equal(VoyageSim.Phase.ENDED)
	(
		assert_bool(game.voyage.won)
		. override_failure_message(
			"leg %d: %s" % [game.voyage.leg_index, str(game.voyage.last_result.to_dict())]
		)
		. is_true()
	)
	var end: EndPanel = runner.find_child("EndPanel")
	assert_object(end).is_not_null()
	var stats: Dictionary = SaveProfile.stats(Save.data)
	assert_int(stats["voyages_won"]).is_equal(1)
	assert_int(stats["crates_delivered"]).is_equal(game.voyage.delivered)
	assert_int(SaveProfile.best_score(Save.data)).is_equal(game.voyage.earned)
	assert_bool(SaveProfile.voyage(Save.data).is_empty()).is_true()
	# Twelve delivered crates and a won voyage unlock hats.
	assert_object(end.find_child("NewHat", true, false)).is_not_null()
	assert_object(end.find_child("Wishlist", true, false)).is_null()
	assert_str(String(get_viewport().gui_get_focus_owner().name)).is_equal("Again")
	assert_object(end.find_child("NextGoal", true, false)).is_not_null()
	game.command_ready()
	await runner.simulate_frames(5)
	assert_int(game.voyage.phase).is_equal(VoyageSim.Phase.LEG)
	assert_int(game.voyage.leg_index).is_equal(0)
	assert_object(game.current_panel()).is_null()
	assert_int(SaveProfile.stats(Save.data)["voyages_won"]).is_equal(1)


func test_sinking_ends_the_voyage_lost() -> void:
	GameSession.start_solo(0)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	await runner.simulate_frames(5)
	var game: Game = _game(runner)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	while game.voyage.leg.phase == LegSim.Phase.DOCK:
		game.voyage.step(inputs)
	game.voyage.leg.boat.hull = 0.0
	game.voyage.step(inputs)
	game.publish()
	await runner.simulate_frames(5)
	var end: EndPanel = runner.find_child("EndPanel")
	assert_object(end).is_not_null()
	assert_bool(game.state.get("won", true) == false).is_true()
	assert_int(SaveProfile.stats(Save.data)["voyages_won"]).is_equal(0)
	assert_int(SaveProfile.runs(Save.data)).is_equal(1)


func test_pause_stops_the_solo_game_and_resume_continues() -> void:
	GameSession.start_solo(0)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	await runner.simulate_frames(5)
	await _loaded(runner)
	var game: Game = _game(runner)
	game.open_pause()
	await runner.simulate_frames(3)
	assert_bool(game.is_pause_open()).is_true()
	assert_bool(get_tree().paused).is_true()
	var tick: int = game.voyage.leg.tick
	await runner.simulate_frames(10)
	assert_int(game.voyage.leg.tick).is_equal(tick)
	var pause: PauseMenu = runner.find_child("PauseMenu")
	pause.resume()
	await runner.simulate_frames(10)
	assert_bool(game.is_pause_open()).is_false()
	assert_bool(get_tree().paused).is_false()
	assert_int(game.voyage.leg.tick).is_greater(tick)


func test_a_saved_voyage_resumes_in_the_boatyard() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 1, 77)
	voyage.phase = VoyageSim.Phase.SHOP
	voyage.coins = 300
	voyage.upgrades = {"racer": 2, "circus": 1}
	GameSession.start_solo(0, voyage.to_dict())
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	await runner.simulate_frames(5)
	var game: Game = _game(runner)
	assert_int(game.voyage.phase).is_equal(VoyageSim.Phase.SHOP)
	assert_int(game.voyage.coins).is_equal(300)
	assert_object(runner.find_child("ShopPanel")).is_not_null()
	assert_bool(GameSession.resume.is_empty()).is_true()
	game.command_ready()
	await runner.simulate_frames(5)
	assert_int(game.voyage.leg_index).is_equal(1)
	assert_int(game.voyage.level("racer")).is_equal(2)
	assert_int(game.voyage.level("tinker")).is_equal(0)


func test_host_and_guest_scenes_show_the_same_voyage() -> void:
	var host: NetSession = NetSession.new()
	var guest: NetSession = NetSession.new()
	var transport: EnetTransport = EnetTransport.new("127.0.0.1", 24960)
	assert_int(host.host(transport, "Host", 1)).is_equal(OK)
	assert_int(guest.join(transport, "Guest", 2)).is_equal(OK)
	for attempt: int in 200:
		host.poll()
		guest.poll()
		await get_tree().process_frame
		if guest.is_joined():
			break
	assert_bool(guest.is_joined()).is_true()
	GameSession.start_host(host, 0)
	var host_runner: GdUnitSceneRunner = scene_runner(GAME)
	await host_runner.simulate_frames(3)
	var host_game: Game = _game(host_runner)
	assert_int(host_game.voyage.player_count).is_equal(2)
	assert_bool(host.accepting).is_true()
	# The guest's scene in the same process: the session is handed over by hand.
	GameSession.mode = GameSession.Mode.CLIENT
	GameSession.net = guest
	var scene: PackedScene = load(GAME)
	var guest_game: Game = auto_free(scene.instantiate())
	add_child(guest_game)
	GameSession.mode = GameSession.Mode.HOST
	GameSession.net = host
	host_game.publish()
	var pilot: AutoPilot = AutoPilot.new(0, 3, 0.0)
	host_game.pilots[0] = pilot
	var guest_input: PlayerInput = PlayerInput.new()
	guest_game.set_input_source(func(_snapshot: LegSnapshot) -> PlayerInput: return guest_input)
	var pressed: bool = false
	# A slow machine needs more frames: wait on the condition, not on a frame count.
	var deadline: int = Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var seen: LegSnapshot = guest_game.snapshot()
		if seen.player_position.size() < 2:
			continue
		# Walk from the dock to the seat with what a guest sees, then sit down.
		var offset: Vector2 = BoatSpec.seat_position(1) - seen.player_position[1]
		if seen.player_state[1] == CrewMember.State.SEATED:
			guest_input.move = Vector2.ZERO
			if _caught_up(host_game, guest_game):
				break
			continue
		if offset.length() > 1.0:
			guest_input.move = Vector2(offset.x, -offset.y).normalized()
		elif not pressed:
			guest_input.move = Vector2.ZERO
			guest_input.press_interact()
			pressed = true
	assert_int(guest_game.state_int("players")).is_equal(2)
	assert_int(guest_game.state_int("seed")).is_equal(host_game.voyage.seed_value)
	assert_object(guest_game.river()).is_not_null()
	assert_array(Array(guest_game.river().center)).is_equal(Array(host_game.river().center))
	var theirs: LegSnapshot = guest_game.snapshot()
	var ours: LegSnapshot = host_game.snapshot()
	assert_int(theirs.tick).is_greater(20)
	assert_int(ours.tick - theirs.tick).is_between(0, 12)
	assert_int(theirs.player_state.size()).is_equal(2)
	assert_int(theirs.crate_zone.size()).is_equal(ours.crate_zone.size())
	# The guest pressed "sit" and the host's sim seated them.
	assert_int(host_game.voyage.leg.crew.members[1].state).is_equal(CrewMember.State.SEATED)
	assert_int(theirs.player_state[1]).is_equal(CrewMember.State.SEATED)
	assert_int(guest.traffic().y).is_greater(500)
	assert_int(host.traffic().x).is_greater(500)
	# The result needs both players: the guest's command travels to the host.
	host_game.voyage.phase = VoyageSim.Phase.RESULT
	host_game.publish()
	host_game.command_ready()
	# Nobody can be done with a pay slip that has not arrived yet.
	for frame: int in 120:
		await get_tree().process_frame
		if guest_game.state_int("phase") == VoyageSim.Phase.RESULT:
			break
	assert_int(guest_game.state_int("phase")).is_equal(VoyageSim.Phase.RESULT)
	guest_game.command_ready()
	for frame: int in 120:
		await get_tree().process_frame
		if host_game.voyage.phase == VoyageSim.Phase.SHOP:
			break
	assert_int(host_game.voyage.phase).is_equal(VoyageSim.Phase.SHOP)
	for frame: int in 60:
		await get_tree().process_frame
		if guest_game.current_panel() is ShopPanel:
			break
	assert_bool(guest_game.current_panel() is ShopPanel).is_true()
	guest.close()
	host.close()
