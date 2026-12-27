extends GdUnitTestSuite
## What the four places of the boat do about trouble on the river (StationTrouble).

const TICK_LIMIT: int = 60 * 30

var _seen: Array[SimEvent] = []


func _leg(players: int, kind: int, twist: int = 0, mood: int = 1, river: int = 2) -> LegSim:
	_seen.clear()
	var made: River = RiverGen.generate(river, 1, 4242)
	made.rocks = PackedVector3Array()
	made.troubles = PackedVector4Array([Vector4(float(kind), float(twist), 70.0, 0.0)])
	var spec: BoatSpec = BoatSpec.from_upgrades({}, players)
	var types: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0])
	var sim: LegSim = LegSim.new(made, spec, players, types, SimRng.new(7))
	for crate: CrateState in sim.cargo.crates:
		sim.cargo.place_on_deck(crate, CargoSim.deck_slot(crate.id))
	sim.crew.seat_all(sim.cargo)
	sim.phase = LegSim.Phase.RIVER
	sim.troubles.memory[kind] = mood
	var y: float = 69.0 if TroubleDefs.HAS_PLACE[kind] == 0 else 64.0
	if kind == TroubleDefs.Kind.TROLL:
		y = 66.0
	sim.boat.put_at(made, Vector2(made.center_at(y), y))
	return sim


func _idle(sim: LegSim) -> Array[PlayerInput]:
	var inputs: Array[PlayerInput] = []
	for slot: int in sim.player_count():
		inputs.append(PlayerInput.new())
	return inputs


func _step(sim: LegSim, inputs: Array[PlayerInput] = _idle(sim)) -> void:
	sim.step(inputs)
	_seen.append_array(sim.events)


## The one trouble of the leg.
func _trouble(sim: LegSim) -> Trouble:
	return sim.troubles.active[0] if not sim.troubles.active.is_empty() else null


## The boat drifts until the trouble is in this phase.
func _wait_for(sim: LegSim, phase: TroubleRecord.Phase, limit: int = TICK_LIMIT) -> Trouble:
	for tick: int in limit:
		_step(sim)
		var trouble: Trouble = _trouble(sim)
		if trouble != null and trouble.now.phase == phase:
			return trouble
	fail("%s never came" % str(TroubleRecord.Phase.keys()[phase]))
	return null


## Somebody of the crew stands at a place and holds the button.
func _at(sim: LegSim, slot: int, at: Vector2) -> Array[PlayerInput]:
	var member: CrewMember = sim.crew.members[slot]
	member.state = CrewMember.State.STANDING
	member.position = at
	var inputs: Array[PlayerInput] = _idle(sim)
	inputs[slot].row = 1.0
	return inputs


func test_the_pole_loosens_the_net_and_fends_the_tub_off() -> void:
	for kind: int in [TroubleDefs.Kind.NET, TroubleDefs.Kind.HADDOCK]:
		var sim: LegSim = _leg(3, kind)
		var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
		var inputs: Array[PlayerInput] = _at(sim, 2, Station.spot_of(Station.Job.POLE))
		for tick: int in 6 * 30:
			_step(sim, inputs)
			if trouble.now.is_over():
				break
		assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.BEATEN)
		assert_int(trouble.hero).is_equal(2)


func test_the_pump_hoses_beavers_at_the_plug() -> void:
	var sim: LegSim = _leg(3, TroubleDefs.Kind.BEAVERS, TroubleRecord.VARIANT, 0)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	assert_int(trouble.now.goods).is_equal(TroubleRecord.NOBODY)
	var inputs: Array[PlayerInput] = _at(sim, 2, Station.PUMP_AT)
	for tick: int in StationSim.PUMP_TICKS + 2:
		_step(sim, inputs)
	assert_int(roundi(trouble.now.way)).is_equal(TroubleBeavers.Ears.SHUT)


func test_nobody_takes_a_crate_that_somebody_leans_on() -> void:
	for kind: int in [TroubleDefs.Kind.HADDOCK, TroubleDefs.Kind.BEAVERS]:
		var sim: LegSim = _leg(3, kind)
		var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
		var crate: CrateState = sim.cargo.crates[trouble.now.goods]
		var inputs: Array[PlayerInput] = _at(sim, 2, crate.position + Vector2(0.0, -0.6))
		_step(sim, inputs)
		assert_bool(crate.guarded).is_true()
		var before: float = trouble.now.progress
		for tick: int in 30:
			_step(sim, inputs)
		assert_int(crate.zone).is_equal(CrateState.Zone.DECK)
		if trouble.now.goods == crate.id:
			assert_float(trouble.now.progress).is_less_equal(before + 0.001)


func test_whoever_is_bought_off_by_smugglers_wants_two_crates() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.BEAVERS)
	sim.kits = KitRules.new([0, 0, 0, 0, 0, 2])
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	for turn: int in 2:
		assert_bool(trouble.now.is_over()).is_false()
		var member: CrewMember = sim.crew.members[1]
		member.state = CrewMember.State.STANDING
		sim.cargo.crates[turn].zone = CrateState.Zone.HELD
		member.held = turn
		_step(sim)
		member.held = -1
		sim.cargo.drop_in_water(sim.cargo.crates[turn], sim.boat.position + Vector2(2.0, 0.0))
		_step(sim)
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.PLEASED)


func test_nobody_rows_the_oar_of_a_bench_the_goose_sits_on() -> void:
	var sim: LegSim = _leg(3, TroubleDefs.Kind.GOOSE)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	_step(sim)
	assert_int(DoubleOar.hands_on(sim, trouble.now.who)).is_equal(-1)
