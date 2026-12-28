extends GdUnitTestSuite
## The end of a leg on the screen of a guest whose line loses every packet that may get lost:
## the outcome, the panel and the next start must still be right. A host and a guest scene
## over ENet in one process.

const GAME: String = "res://src/game/game.tscn"

static var _next_port: int = 0

var _dir: String
var _host: NetSession
var _guest: NetSession
var _host_game: Game
var _guest_game: Game


func before() -> void:
	_dir = create_temp_dir("crew_end")
	DevTools.force_automated = true


func before_test() -> void:
	_next_port = EnetTransport.free_port()
	Settings.use_path(_dir.path_join("settings.cfg"))
	Settings.set_language("en")
	Settings.set_reduced_motion(true)
	# The river court has its own test (whose_fault_scene_test).
	Settings.set_whose_fault(false)
	Save.use_path(_dir.path_join("save.json"))
	Save.data = SaveMigrations.defaults()
	GameSession.leave()
	GameSession.seed_value = 4242


func after_test() -> void:
	_guest.close()
	_host.close()
	GameSession.leave()
	GameSession.seed_value = 0


func after() -> void:
	DevTools.force_automated = false
	Settings.set_reduced_motion(false)
	Save.data = SaveMigrations.defaults()


func _until(check: Callable, seconds: float = 20.0) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var done: bool = check.call()
		if done:
			return true
	return false


func _is_shown(phase: LegSim.Phase) -> bool:
	return _guest_game.shown().phase == phase and not _guest_game.shown().oar_phase.is_empty()


## A crew of two on the river, the guest sees the boat move.
func _sail() -> void:
	_host = NetSession.new()
	_guest = NetSession.new()
	var transport: EnetTransport = EnetTransport.new("127.0.0.1", _next_port)
	assert_int(_host.host(transport, "Host", 1)).is_equal(OK)
	assert_int(_guest.join(transport, "Guest", 2)).is_equal(OK)
	await _until(
		func() -> bool:
			_host.poll()
			_guest.poll()
			return _guest.is_joined()
	)
	var scene: PackedScene = load(GAME)
	GameSession.start_host(_host, 0)
	_host_game = auto_free(scene.instantiate())
	add_child(_host_game)
	GameSession.mode = GameSession.Mode.CLIENT
	GameSession.net = _guest
	_guest_game = auto_free(scene.instantiate())
	add_child(_guest_game)
	GameSession.mode = GameSession.Mode.HOST
	GameSession.net = _host
	await _until(func() -> bool: return _host_game.voyage != null and _guest_game.hud != null)
	await _until(func() -> bool: return not _host_game.world.is_loading())
	_host_game.publish()
	_host_game.voyage.leg.dock_ticks_left = 1
	await _until(func() -> bool: return _is_shown(LegSim.Phase.RIVER))
	assert_bool(_is_shown(LegSim.Phase.RIVER)).is_true()


func test_a_guest_sees_the_boat_sink_when_every_loose_packet_is_lost() -> void:
	await _sail()
	_guest.conditions = NetConditions.new(60.0, 10.0, 1.0, 5)
	_host_game.voyage.leg.boat.hull = 0.0
	var opened: bool = await _until(
		func() -> bool: return _guest_game.current_panel() is EndPanel, 10.0
	)
	assert_bool(opened).is_true()
	assert_int(_guest_game.shown().phase).is_equal(LegSim.Phase.DONE)
	assert_int(_guest_game.shown().outcome).is_equal(LegResult.Outcome.SUNK)
	assert_int(_guest_game.snapshot().tick).is_equal(_host_game.snapshot().tick)
	assert_bool(_guest_game.state.get("won", true) == false).is_true()


## A guest whose machine stands still: a duck rows, the others read why, and it is over as soon
## as something is heard again. A captain who stands still: a calm notice, no way back needed.
func test_a_silence_is_told_and_a_duck_rows_meanwhile() -> void:
	await _sail()
	_host.seat_quiet.emit(1)
	assert_bool(_host_game.voyage.leg.is_duck_at(1)).is_true()
	assert_int(_host_game.voyage.away[1]).is_equal(1)
	assert_str(SceneRouter.toast_text()).contains("No word from Guest")
	_host.seat_heard.emit(1)
	assert_bool(_host_game.voyage.leg.is_duck_at(1)).is_false()
	assert_str(SceneRouter.toast_text()).contains("Guest is back")
	var curtain: LoadCurtain = _guest_game.curtain
	_guest.seat_quiet.emit(0)
	assert_str(curtain.notice()).contains("No word from the captain")
	_guest.seat_heard.emit(0)
	assert_str(curtain.notice()).is_empty()


## The captain's machine stands still right at the start: the guest saw the boat from inside.
func test_a_guest_without_a_picture_waits_behind_the_curtain() -> void:
	var curtain: LoadCurtain = auto_free(LoadCurtain.new())
	add_child(curtain)
	curtain.follow(false, true, 0.6)
	assert_bool(curtain.is_down()).is_true()
	assert_str(curtain.notice()).is_empty()
	curtain.follow(false, true, 0.6)
	assert_str(curtain.notice()).contains("Waiting for the captain")
	curtain.set_notice("No word")
	assert_str(curtain.notice()).is_equal("No word")
	curtain.set_notice("")
	curtain.follow(false, false, 2.0)
	assert_str(curtain.notice()).is_empty()
	assert_bool(curtain.is_down()).is_false()
	var view: GuestView = GuestView.new()
	assert_bool(view.is_blind()).is_true()
	view.begin_leg(0, 1, RiverGen.generate(0, 0, 1), BoatSpec.new())
	assert_bool(view.is_blind()).is_true()


func test_the_same_river_from_its_start_moves_again_for_a_guest() -> void:
	await _sail()
	await _until(func() -> bool: return _guest_game.snapshot().tick > 40)
	_host_game.voyage.leg.boat.hull = 0.0
	await _until(func() -> bool: return _guest_game.current_panel() is EndPanel)
	var ended: int = _guest_game.snapshot().tick
	# Same river, leg and seed, like a daily river that was lost on its first leg.
	_guest_game.command_ready()
	_host_game.command_ready()
	var fresh: bool = await _until(
		func() -> bool:
			var tick: int = _guest_game.snapshot().tick
			return _guest_game.current_panel() == null and tick > 0 and tick < ended,
		10.0
	)
	assert_bool(fresh).is_true()
	assert_int(_guest_game.shown().phase).is_equal(LegSim.Phase.DOCK)


func test_a_guest_that_comes_back_after_the_end_gets_the_panel_and_the_picture() -> void:
	await _sail()
	_guest.peer().close()
	await _until(func() -> bool: return _guest.is_rejoining())
	_host_game.voyage.leg.boat.hull = 0.0
	await _until(func() -> bool: return _host_game.voyage.phase == VoyageSim.Phase.ENDED)
	var opened: bool = await _until(
		func() -> bool: return _guest_game.current_panel() is EndPanel, 15.0
	)
	assert_bool(opened).is_true()
	assert_int(_guest_game.shown().phase).is_equal(LegSim.Phase.DONE)
	assert_int(_guest_game.shown().outcome).is_equal(LegResult.Outcome.SUNK)


## The captain leaves at the end panel: the crew stays there together, and the guest who has the
## helm now can start the next voyage (HelmChange).
func test_the_crew_stays_at_the_end_panel_when_the_captain_leaves() -> void:
	await _sail()
	_host_game.voyage.leg.boat.hull = 0.0
	await _until(func() -> bool: return _guest_game.current_panel() is EndPanel)
	_host_game.process_mode = Node.PROCESS_MODE_DISABLED
	# From here on this process is the guest's.
	GameSession.mode = GameSession.Mode.CLIENT
	GameSession.net = _guest
	_host.close()
	assert_bool(await _until(func() -> bool: return _guest.is_host(), 15.0)).is_true()
	await _until(func() -> bool: return SceneRouter.toast_text().contains("captain"), 3.0)
	assert_object(_guest_game.current_panel()).is_instanceof(EndPanel)
	assert_bool(SceneRouter.is_transitioning).is_false()
	assert_int(GameSession.mode).is_equal(GameSession.Mode.HOST)
	assert_array(_guest_game.state["names"]).is_equal(["Host", "Guest"])
	assert_array(_guest_game.state["away"]).is_equal([1, 0])


## The session outlives the scene: nothing of the scene may hang on its signals, or both stay.
func test_a_session_does_not_hold_the_scene_it_was_rowed_in() -> void:
	await _sail()
	var helm: WeakRef = weakref(_guest_game._helm)
	# As a bool: an assert of an object would hold it.
	assert_bool(helm.get_ref() == null).is_false()
	_guest_game.queue_free()
	await _until(func() -> bool: return not is_instance_valid(_guest_game), 3.0)
	assert_bool(helm.get_ref() == null).is_true()


## In the middle of a leg the guest gets everything a captain needs: river, purchases, picture.
func test_the_voyage_of_a_guest_is_enough_to_go_on_with() -> void:
	await _sail()
	await _until(func() -> bool: return _guest_game.snapshot().tick > 30)
	var state: Dictionary = _guest_game.state
	var voyage: VoyageSim = VoyageSim.handed_over(
		VoyageState.dictionary(state, "save"), 2, 0, true, _guest_game.snapshot()
	)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.LEG)
	assert_int(voyage.seed_value).is_equal(4242)
	assert_int(voyage.leg.tick).is_equal(_guest_game.snapshot().tick)
	assert_int(voyage.leg.cargo.aboard_count()).is_equal(_guest_game.snapshot().aboard_count())


## The captain's game is gone: the guest rows on in the same scene, in the same world, and is the
## captain of it a few seconds later.
func test_the_heir_rows_on_without_a_new_scene() -> void:
	await _sail()
	_host_game.voyage.leg.dock_ticks_left = 1
	await _until(func() -> bool: return _guest_game.shown().phase == LegSim.Phase.RIVER, 10.0)
	await _until(func() -> bool: return _guest_game.snapshot().tick > 90, 10.0)
	GameSession.mode = GameSession.Mode.CLIENT
	GameSession.net = _guest
	var key: String = VoyageState.leg_key(_guest_game.state)
	var game: Game = _guest_game
	_host_game.queue_free()
	_host._watch.stop()
	_host.peer().close()
	var before: float = game.shown().boat_position.y
	var hands: PlayerInput = PlayerInput.new()
	game.set_input_source(
		func(seen: LegSnapshot) -> PlayerInput:
			hands.row = 1.0 if seen.tick % 36 < 14 else 0.0
			return hands
	)
	var keeper: Caretaker = game.guest_view().caretaker
	assert_bool(await _until(func() -> bool: return keeper.is_rowing(), 3.0)).is_true()
	assert_bool(await _until(func() -> bool: return game.voyage != null, 15.0)).is_true()
	assert_bool(SceneRouter.is_transitioning).is_false()
	assert_int(GameSession.mode).is_equal(GameSession.Mode.HOST)
	assert_int(game.my_slot()).is_equal(1)
	assert_str(VoyageState.leg_key(game.state)).is_equal(key)
	assert_array(game.state["away"]).is_equal([1, 0])
	assert_float(game.shown().boat_position.y).is_greater(before + 1.5)
	assert_object(game.guest_view()).is_null()
	var tick: int = game.voyage.leg.tick
	assert_bool(await _until(func() -> bool: return game.voyage.leg.tick > tick + 20)).is_true()
