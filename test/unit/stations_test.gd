extends GdUnitTestSuite
## The four places of the boat (docs/stations.md): Station, StationSim, PolePush, DoubleOar,
## StationPilot, and the hands that show them.


func after_test() -> void:
	StationHints.forget()


## A leg on the river with everybody seated and slot 0 on two feet at a place.
func _leg_at(at: Vector2, players: int = 2, river: River = null) -> LegSim:
	var leg: LegSim = SimFixtures.leg_on_river(river if river != null else _calm(), players)
	SimFixtures.cast_off(leg, SimFixtures.inputs(players))
	leg.crew.members[0].state = CrewMember.State.STANDING
	leg.crew.members[0].position = at
	return leg


func _calm() -> River:
	return SimFixtures.straight(600.0, 24.0)


func _held(players: int, move: Vector2 = Vector2.ZERO) -> Array[PlayerInput]:
	var inputs: Array[PlayerInput] = SimFixtures.inputs(players)
	inputs[0].row = 1.0
	inputs[0].move = move
	return inputs


func test_every_place_has_its_job() -> void:
	var crates: PackedVector2Array = [Vector2(0.4, 0.4)]
	assert_int(Station.place_of(Station.TILLER_AT, crates)).is_equal(Station.Job.TILLER)
	assert_int(Station.place_of(Station.POLE_AT, crates)).is_equal(Station.Job.POLE)
	assert_int(Station.place_of(Station.PUMP_AT, crates)).is_equal(Station.Job.PUMP)
	assert_int(Station.place_of(Vector2(0.4, 0.0), crates)).is_equal(Station.Job.CARGO)
	assert_int(Station.place_of(Vector2(0.4, 0.0), [])).is_equal(Station.Job.BUCKET)
	for job: Station.Job in [Station.Job.PUMP, Station.Job.POLE, Station.Job.TILLER]:
		assert_int(Station.place_of(Station.spot_of(job), [])).is_equal(job)


func test_the_button_works_only_with_free_hands_on_two_feet() -> void:
	var member: CrewMember = CrewMember.new()
	member.position = Station.PUMP_AT
	member.state = CrewMember.State.STANDING
	assert_int(Station.job_of(member, 1.0, 0.0, [])).is_equal(Station.Job.PUMP)
	assert_int(Station.job_of(member, 0.0, 0.0, [])).is_equal(Station.Job.NONE)
	member.held = 0
	assert_int(Station.job_of(member, 1.0, 0.0, [])).is_equal(Station.Job.NONE)
	member.held = -1
	member.state = CrewMember.State.SEATED
	assert_int(Station.job_of(member, 1.0, 0.0, [])).is_equal(Station.Job.NONE)
	# The tiller also listens to the other oar button, as it always did.
	member.state = CrewMember.State.STANDING
	member.position = Station.TILLER_AT
	assert_int(Station.job_of(member, 0.0, 1.0, [])).is_equal(Station.Job.TILLER)


func test_the_pump_empties_the_boat_and_the_big_one_does_it_faster() -> void:
	var left: PackedFloat32Array = PackedFloat32Array()
	for parts: Dictionary in [{}, {"tinker": 1}]:
		var leg: LegSim = _leg_at(Station.PUMP_AT)
		leg.spec = BoatSpec.from_upgrades(parts, 2)
		leg.bilge.level = 0.8
		for tick: int in StationSim.PUMP_TICKS * 3:
			leg.step(_held(2))
		left.append(leg.bilge.level)
	assert_float(left[0]).is_less(0.8 - StationSim.PUMP_WATER * 2.0)
	assert_float(left[1]).is_less(left[0] - 0.1)


func test_holes_leak_only_where_there_is_somebody_to_pump() -> void:
	var levels: PackedFloat32Array = PackedFloat32Array()
	for players: int in [1, 2, 3, 4]:
		var leg: LegSim = SimFixtures.leg_on_river(_calm(), players)
		assert_float(StationSim.leak(leg)).is_equal(0.0)
		leg.boat.hull = leg.spec.hull_max * 0.5
		levels.append(StationSim.leak(leg))
	assert_float(levels[0]).is_equal(0.0)
	assert_float(levels[1]).is_greater(0.0)
	assert_float(levels[2]).is_greater(levels[1])
	assert_float(levels[3]).is_greater(levels[2])


func test_the_tiller_turns_the_boat_the_way_of_the_hand() -> void:
	for way: float in [-1.0, 1.0]:
		var leg: LegSim = _leg_at(Station.TILLER_AT)
		assert_float(StationSim.helm(leg, _held(2, Vector2(way, 0.0)))).is_equal(0.0)
		var start: float = leg.boat.heading
		for tick: int in 45:
			leg.step(_held(2, Vector2(way, 0.0)))
		assert_float((leg.boat.heading - start) * way).is_greater(0.15)
		# Whoever steers does not walk.
		assert_float(leg.crew.members[0].position.x).is_equal_approx(Station.TILLER_AT.x, 0.01)


func test_the_pole_keeps_the_bow_off_a_rock() -> void:
	var hulls: PackedFloat32Array = PackedFloat32Array()
	for holds: bool in [false, true]:
		var river: River = _calm()
		river.rocks = PackedVector3Array([Vector3(0.6, 40.0, 1.4)])
		river.current.fill(3.0)
		var leg: LegSim = _leg_at(Station.POLE_AT, 2, river)
		leg.boat.position = Vector2(0.0, 28.0)
		var pushes: int = 0
		for tick: int in 240:
			leg.step(_held(2) if holds else SimFixtures.inputs(2))
			for event: SimEvent in leg.events:
				if event.type == SimEvent.Type.POLE and event.value > 0.5:
					pushes += 1
		hulls.append(leg.boat.hull)
		assert_int(mini(pushes, 1)).is_equal(1 if holds else 0)
	assert_float(hulls[1]).is_greater(hulls[0])


func test_the_pole_finds_rocks_floes_and_banks_but_nothing_behind() -> void:
	var river: River = _calm()
	assert_bool(PolePush.target(river, Vector2(0.0, 50.0), 0.0, 3.4) == Vector2.INF).is_true()
	river.rocks = PackedVector3Array([Vector3(0.0, 56.0, 1.0)])
	var rock: Vector2 = PolePush.target(river, Vector2(0.0, 50.0), 0.0, 3.4)
	assert_float(rock.y).is_between(54.0, 56.0)
	assert_bool(PolePush.target(river, Vector2(0.0, 60.0), 0.0, 3.4) == Vector2.INF).is_true()
	var bank: Vector2 = PolePush.target(river, Vector2(22.5, 100.0), 0.0, 3.4)
	assert_float(bank.x).is_greater(22.5)
	var boat: BoatSim = BoatSim.new()
	boat.position = Vector2(0.0, 50.0)
	PolePush.push(boat, Vector2(1.0, 53.0))
	assert_float(boat.velocity.x).is_less(0.0)
	assert_float(boat.velocity.y).is_greater_equal(0.0)
	assert_float(boat.turn_rate).is_less(0.0)


func test_the_pole_brings_a_crate_into_the_hands() -> void:
	var leg: LegSim = _leg_at(Station.POLE_AT)
	var crate: CrateState = leg.cargo.crates[0]
	crate.zone = CrateState.Zone.WATER
	crate.position = leg.boat.to_world(Vector2(1.2, 4.6))
	for tick: int in PolePush.CYCLE:
		leg.step(_held(2))
	assert_int(crate.zone).is_equal(CrateState.Zone.HELD)
	assert_int(leg.crew.members[0].held).is_equal(crate.id)


func test_a_held_crate_stays_through_a_knock() -> void:
	for holds: bool in [false, true]:
		var leg: LegSim = _leg_at(Vector2(0.0, 0.0))
		for crate: CrateState in leg.cargo.crates:
			crate.position.x = CargoSim.EDGE_X if crate.id == 0 else 0.0
		leg.step(_held(2) if holds else SimFixtures.inputs(2))
		assert_bool(leg.cargo.crates[0].guarded).is_equal(holds)


func test_whoever_sits_beside_an_empty_bench_has_both_oars() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(_calm(), 4)
	SimFixtures.cast_off(leg, SimFixtures.inputs(4))
	assert_int(DoubleOar.mate_of(0)).is_equal(1)
	assert_bool(DoubleOar.is_double(leg, 0)).is_false()
	assert_float(DoubleOar.strength(leg, 0)).is_equal(1.0)
	leg.crew.members[0].state = CrewMember.State.STANDING
	assert_bool(DoubleOar.is_double(leg, 1)).is_true()
	assert_int(DoubleOar.rower_of(leg, 0)).is_equal(1)
	assert_float(DoubleOar.strength(leg, 1)).is_equal(DoubleOar.PULL)
	assert_bool(DoubleOar.is_double(leg, 2)).is_false()
	leg.crew.members[1].state = CrewMember.State.STANDING
	assert_int(DoubleOar.hands_on(leg, 0)).is_equal(-1)
	leg.crew.members[1].state = CrewMember.State.SEATED
	# Both blades go in with one button.
	var inputs: Array[PlayerInput] = SimFixtures.inputs(4)
	inputs[1].row = 1.0
	leg.step(inputs)
	assert_int(leg.oars[0].phase).is_equal(OarSim.Phase.PULL)
	assert_int(leg.oars[1].phase).is_equal(OarSim.Phase.PULL)
	var shown: LegSnapshot = LegSnapshot.new()
	shown.capture(leg, [], 0)
	assert_bool(DoubleOar.is_shown(shown, 1)).is_true()
	assert_bool(DoubleOar.is_shown(shown, 3)).is_false()


func test_one_with_both_oars_steers_by_easing_one() -> void:
	var input: PlayerInput = PlayerInput.new()
	var leg: LegSim = SimFixtures.leg_on_river(_calm(), 2)
	SimFixtures.cast_off(leg, SimFixtures.inputs(2))
	input.move.x = 1.0
	assert_float(DoubleOar.ease_of(leg, 0, input)).is_equal(1.0)
	leg.crew.members[1].state = CrewMember.State.STANDING
	var eased: PackedFloat32Array = [
		DoubleOar.ease_of(leg, 0, input), DoubleOar.ease_of(leg, 1, input)
	]
	assert_float(minf(eased[0], eased[1])).is_equal(0.0)
	assert_float(maxf(eased[0], eased[1])).is_equal(1.0)
	var start: float = leg.boat.heading
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	inputs[0].move.x = 1.0
	for tick: int in 120:
		inputs[0].row = 1.0 if tick % 20 < 12 else 0.0
		leg.step(inputs)
	# Right is right.
	assert_float(leg.boat.heading).is_greater(start + 0.05)


func test_a_crew_of_pilots_works_everywhere_and_arrives() -> void:
	var voyage: VoyageSim = VoyageSim.create(0, 4, 61)
	voyage.leg_index = 3
	voyage.start_leg()
	var pilots: Array[AutoPilot] = []
	for slot: int in 4:
		pilots.append(AutoPilot.new(slot, 9))
	var inputs: Array[PlayerInput] = SimFixtures.inputs(4)
	var guard: int = 0
	while voyage.phase == VoyageSim.Phase.LEG and guard < 12000:
		guard += 1
		for slot: int in 4:
			inputs[slot] = pilots[slot].step(voyage.leg)
		voyage.step(inputs)
	assert_int(voyage.phase).is_not_equal(VoyageSim.Phase.LEG)
	var spent: PackedInt32Array = voyage.leg.stations.spent
	for job: Station.Job in [Station.Job.TILLER, Station.Job.POLE, Station.Job.CARGO]:
		assert_int(spent[job]).is_greater(0)
	var off: StationPilot = StationPilot.new(0, inputs[0])
	off.is_off = true
	assert_bool(off.act(voyage.leg, voyage.leg.crew.members[0])).is_false()


func test_a_place_is_taught_when_the_river_asks_and_never_twice() -> void:
	var before: Dictionary = Save.data.duplicate(true)
	StationHints.forget()
	Save.data["profile"] = {}
	var hud: Hud = auto_free(Hud.new())
	add_child(hud)
	var river: River = _calm()
	var leg: LegSim = _leg_at(Vector2.ZERO)
	var shown: LegSnapshot = LegSnapshot.new()
	leg.bilge.level = 0.5
	shown.capture(leg, [], 0)
	# The first leg only rows.
	assert_str(StationHints.lesson(hud, river, shown, 0)).is_empty()
	river.leg_index = 1
	var line: String = StationHints.lesson(hud, river, shown, 0)
	assert_str(line).is_equal(hud.tr("TEACH_PUMP"))
	# One a leg: the rock has to wait for the next.
	river.rocks = PackedVector3Array([Vector3(0.0, shown.boat_position.y + 12.0, 1.0)])
	assert_str(StationHints.lesson(hud, river, shown, 0)).is_equal(line)
	shown.water = 0.0
	assert_str(StationHints.lesson(hud, river, shown, 0)).is_empty()
	# Said once: whoever stays on the oar does not hear it again.
	shown.water = 0.5
	assert_str(StationHints.lesson(hud, river, shown, 0)).is_empty()
	shown.player_job[0] = Station.Job.PUMP
	assert_str(StationHints.lesson(hud, river, shown, 0)).is_empty()
	assert_bool(SaveProfile.knows(Save.data, Station.Job.PUMP)).is_true()
	river.leg_index = 2
	shown.player_job[0] = Station.Job.NONE
	assert_str(StationHints.lesson(hud, river, shown, 0)).is_equal(hud.tr("TEACH_POLE"))
	# The first stages of the season teach one thing each.
	StationHints.forget()
	Save.data["profile"] = {}
	shown.water = 0.5
	for stage: int in StationHints.STAGE_LESSONS.size():
		river.stage = stage
		river.leg_index = 1 + stage * 2
		var said: String = StationHints.lesson(hud, river, shown, 0)
		assert_str(said).is_equal(hud.tr("TEACH_PUMP") if stage == 2 else "")
	Save.data = before


func test_the_keys_name_the_place_somebody_stands_at() -> void:
	var leg: LegSim = _leg_at(Station.TILLER_AT)
	var shown: LegSnapshot = LegSnapshot.new()
	shown.capture(leg, [], 0)
	assert_int(StationHints.place(shown, 0)).is_equal(Station.Job.TILLER)
	assert_int(StationHints.place(shown, 1)).is_equal(Station.Job.NONE)
	shown.player_held[0] = 0
	assert_int(StationHints.place(shown, 0)).is_equal(Station.Job.NONE)


func test_a_held_button_stays_held_at_a_station_with_hold_to_row() -> void:
	var own: OwnInput = OwnInput.new()
	var leg: LegSim = _leg_at(Station.PUMP_AT)
	var shown: LegSnapshot = LegSnapshot.new()
	shown.capture(leg, [], 0)
	assert_bool(own._has_oar(shown)).is_true()
	own.slot = 0
	assert_bool(own._has_oar(shown)).is_false()
	own.slot = 1
	assert_bool(own._has_oar(shown)).is_true()


func test_the_hands_and_the_tools_go_to_the_place() -> void:
	var root: Node3D = auto_free(Node3D.new())
	add_child(root)
	var boat: BoatModel = BoatModel.new()
	root.add_child(boat)
	boat.build(4, {"fisher": 3, "tinker": 3, "smuggler": 2}, 4)
	var model: CharacterModel = CharacterModel.new()
	root.add_child(model)
	model.build(0, "captain", false)
	var show: StationShow = StationShow.new()
	var leg: LegSim = _leg_at(Station.TILLER_AT)
	var shown: LegSnapshot = LegSnapshot.new()
	shown.capture(leg, [], 0)
	assert_float(boat.stations.pole_length).is_equal(BoatStations.POLE_LONGER)
	var rest: float = boat.stations.tiller_grip().x
	shown.player_job[0] = Station.Job.TILLER
	show.helm = 1.0
	for frame: int in 20:
		show.begin(boat, shown, 0, 0.05)
	assert_float(absf(boat.stations.tiller_grip().x - rest)).is_greater(0.2)
	for job: int in Station.Job.size():
		shown.player_job[0] = job
		model.position = Vector3(0.0, BoatModel.DECK_Y, 0.5)
		model.pose(CrewMember.State.STANDING, 0.0, false, false, false, 0.05)
		show.begin(boat, shown, 0, 0.05)
		show.pose(model, shown, 0, boat, leg.river, 0.05)
		assert_bool(model.global_transform.is_finite()).is_true()
	assert_float(StationShow.shift(shown, 1)).is_not_equal(0.0)
	assert_object(model.work).is_instanceof(CrewHands)
