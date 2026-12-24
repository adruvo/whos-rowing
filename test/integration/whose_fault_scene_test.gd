extends GdUnitTestSuite
## Whose fault was it, in the real game scene: the letter in the corner, the pictures, the river
## court between the leg and the pay slip, and a guest whose letter nobody else gets.

const GAME: String = "res://src/game/game.tscn"

var _dir: String


func before() -> void:
	_dir = create_temp_dir("whose_fault")
	DevTools.force_automated = true
	while not Audio.prepare_river():
		await get_tree().process_frame


func before_test() -> void:
	Settings.use_path(_dir.path_join("settings.cfg"))
	Settings.set_language("en")
	Settings.set_reduced_motion(true)
	Settings.set_whose_fault(true)
	Save.use_path(_dir.path_join("save.json"))
	Save.data = SaveMigrations.defaults()
	GameSession.leave()
	GameSession.seed_value = 4242


func after_test() -> void:
	GameSession.leave()
	GameSession.seed_value = 0
	Input.action_release(&"letter")


func after() -> void:
	DevTools.force_automated = false
	Settings.set_reduced_motion(false)
	Save.data = SaveMigrations.defaults()


## The second leg with an errand for the first player.
func _on_second_leg(runner: GdUnitSceneRunner, errand: ErrandDefs.Errand) -> Game:
	await runner.simulate_frames(5)
	var game: Game = runner.scene()
	assert_int(game.voyage.fault.secret).is_not_equal(0)
	game.voyage.leg_index = 1
	game.voyage.start_leg()
	game.voyage.fault.errands = ErrandSim.new(game.voyage.player_count)
	game.voyage.fault.errands.give(0, errand)
	game.play_leg_again()
	var guard: int = 0
	while game.world.is_loading() and guard < 300:
		guard += 1
		await runner.simulate_frames(1)
	await runner.simulate_frames(3)
	return game


func test_the_letter_opens_only_while_the_key_is_held() -> void:
	GameSession.start_solo(0)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	await runner.simulate_frames(5)
	var game: Game = runner.scene()
	assert_bool(game.fault.note.visible).is_false()
	await _on_second_leg(runner, ErrandDefs.Errand.NAP)
	var note: ErrandNote = game.fault.note
	assert_bool(note.visible).is_true()
	assert_bool(note.is_open()).is_false()
	assert_str(note.shown_text()).is_equal(tr("ERRAND_NAP"))
	Input.action_press(&"letter")
	await runner.simulate_frames(2)
	assert_bool(note.is_open()).is_true()
	Input.action_release(&"letter")
	await runner.simulate_frames(2)
	assert_bool(note.is_open()).is_false()


func test_the_court_sits_before_the_pay_slip_and_pays_tickets_once() -> void:
	GameSession.start_solo(0)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _on_second_leg(runner, ErrandDefs.Errand.NAP)
	var voyage: VoyageSim = game.voyage
	voyage.fault.errands.done[0] = 1
	voyage.fault.diary.note(Incident.create(Incident.Kind.SWIM, 0, -1, 40))
	voyage.leg.cargo.crates[0].zone = CrateState.Zone.DECK
	voyage.leg.outcome = LegResult.Outcome.DELIVERED
	voyage.leg.phase = LegSim.Phase.DONE
	voyage.step(SimFixtures.inputs(1))
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.RESULT)
	game.publish()
	await runner.simulate_frames(200)
	var court: CourtPanel = game.current_panel() as CourtPanel
	assert_object(court).is_not_null()
	assert_object(court.find_child("Photo0", true, false)).is_not_null()
	var duck: Button = court.find_child("Suspect%d" % CourtSim.DUCK, true, false)
	assert_object(duck).is_not_null()
	duck.pressed.emit()
	assert_int(voyage.fault.court.points[0]).is_equal(CourtSim.DUCK)
	# The captain's clock, faster.
	for step: int in 200:
		if voyage.fault.court.stage == CourtSim.Stage.LETTERS:
			break
		if voyage.wait(0.1):
			game.publish()
	await runner.simulate_frames(3)
	assert_object(court.find_child("Letter0", true, false)).is_not_null()
	var stats: Dictionary = SaveProfile.stats(Save.data)
	var paid: int = stats.get("tickets", 0)
	assert_int(paid).is_equal(voyage.fault.court.tickets[0])
	assert_int(paid).is_between(1, 2)
	game.publish()
	stats = SaveProfile.stats(Save.data)
	assert_int(VoyageState.number(stats, "tickets")).is_equal(paid)
	var go_on: Button = court.find_child("Continue", true, false)
	assert_bool(go_on.visible).is_true()
	go_on.pressed.emit()
	await runner.simulate_frames(5)
	assert_object(game.current_panel() as ResultPanel).is_not_null()
	assert_int(voyage.fault.bucket).is_equal(voyage.fault.court.wears)


func test_a_guest_gets_only_the_own_letter_and_points_over_the_network() -> void:
	var host: NetSession = NetSession.new()
	var guests: Array[NetSession] = [NetSession.new(), NetSession.new()]
	var transport: EnetTransport = EnetTransport.new("127.0.0.1", 24973)
	assert_int(host.host(transport, "Host", 1)).is_equal(OK)
	var letters: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]
	var states: Array[Dictionary] = [{}, {}]
	for index: int in 2:
		var guest: NetSession = guests[index]
		guest.letter_received.connect(func(bytes: PackedByteArray) -> void: letters[index] = bytes)
		guest.voyage_received.connect(func(state: Dictionary) -> void: states[index] = state)
		assert_int(guest.join(transport, "Guest%d" % index, 2)).is_equal(OK)
		for attempt: int in 300:
			host.poll()
			guest.poll()
			await get_tree().process_frame
			if guest.is_joined():
				break
		assert_bool(guest.is_joined()).is_true()
	GameSession.start_host(host, 0)
	var runner: GdUnitSceneRunner = scene_runner(GAME)
	var game: Game = await _on_second_leg(runner, ErrandDefs.Errand.FISHER)
	var voyage: VoyageSim = game.voyage
	assert_int(voyage.player_count).is_equal(3)
	await _talk(guests, 20)
	# Everybody gets a letter of the same size, also those with nothing in it.
	for index: int in 2:
		assert_int(letters[index].size()).is_equal(SecretLetter.SIZE)
		assert_bool(SecretLetter.read(letters[index]).is_empty()).is_true()
	voyage.fault.errands.give(1, ErrandDefs.Errand.CUDDLE)
	letters[1] = PackedByteArray()
	await _talk(guests, 20)
	assert_int(SecretLetter.read(letters[0]).errand).is_equal(ErrandDefs.Errand.CUDDLE)
	assert_int(letters[1].size()).is_equal(0)
	voyage.fault.diary.note(Incident.create(Incident.Kind.HAT, 0, 1, 40))
	voyage.leg.cargo.crates[0].zone = CrateState.Zone.DECK
	voyage.leg.outcome = LegResult.Outcome.DELIVERED
	voyage.leg.phase = LegSim.Phase.DONE
	voyage.step(SimFixtures.inputs(3))
	game.publish()
	await _talk(guests, 10)
	guests[0].send_command(NetSession.Command.POINT, str(CourtSim.DUCK))
	guests[1].send_command(NetSession.Command.POINT, "99")
	await _talk(guests, 20)
	assert_array(Array(voyage.fault.court.points)).is_equal([-1, CourtSim.DUCK, -1])
	var court: Dictionary = states[1]["court"]
	var pointed: Array = court["pointed"]
	assert_array(pointed).is_equal([0, 1, 0])
	assert_bool(court.has("points")).is_false()
	assert_bool(court.has("letters")).is_false()


func _talk(guests: Array[NetSession], frames: int) -> void:
	for frame: int in frames:
		for guest: NetSession in guests:
			guest.poll()
		await get_tree().process_frame
