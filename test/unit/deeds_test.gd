extends GdUnitTestSuite
## What only the whole crew can do: jams and the brink.


func _leg(river: int, leg: int, players: int = 2, style: int = AutoPilot.Style.NORMAL) -> LegSim:
	var made: River = RiverGen.generate(river, leg, 4242)
	var spec: BoatSpec = BoatSpec.from_upgrades({}, players)
	var types: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
	var sim: LegSim = LegSim.new(made, spec, players, types, SimRng.new(7))
	for crate: CrateState in sim.cargo.crates:
		sim.cargo.place_on_deck(crate, CargoSim.deck_slot(crate.id))
	sim.crew.seat_all(sim.cargo)
	# Here it is about the crew alone.
	sim.river.troubles.clear()
	sim.phase = LegSim.Phase.RIVER
	sim.tick = 100
	assert_int(style).is_greater_equal(0)
	return sim


func _deed(sim: LegSim, kind: Deeds.Kind) -> Vector3:
	for deed: Vector3 in sim.river.deeds:
		if Deeds.kind_of(deed) == kind:
			return deed
	fail("no such deed on this leg")
	return Vector3.ZERO


func _put(sim: LegSim, y: float) -> void:
	sim.boat.put_at(sim.river, Vector2(sim.river.lane_x_at(y), y))
	sim.boat.velocity = Vector2(0.0, 2.0)


func _idle(sim: LegSim) -> Array[PlayerInput]:
	var inputs: Array[PlayerInput] = []
	for slot: int in sim.player_count():
		inputs.append(PlayerInput.new())
	return inputs


## Everybody pulls at once every 34 ticks. offset: how much later the second one is.
func _row(sim: LegSim, ticks: int, offset: int = 0) -> Array[SimEvent]:
	var seen: Array[SimEvent] = []
	var inputs: Array[PlayerInput] = _idle(sim)
	for tick: int in ticks:
		for slot: int in inputs.size():
			var at: int = posmod(tick - slot * offset, 34)
			inputs[slot].row = 1.0 if at < OarSim.PULL_TICKS else 0.0
		sim.step(inputs)
		seen.append_array(sim.events)
	return seen


func _count(events: Array[SimEvent], type: SimEvent.Type) -> int:
	var total: int = 0
	for event: SimEvent in events:
		total += 1 if event.type == type else 0
	return total


func test_every_leg_has_what_the_plan_says_in_open_water() -> void:
	assert_int(Deeds.PLAN.size()).is_equal(RiverDefs.count() * RiverDefs.LEGS_PER_RIVER)
	for seed_value: int in [1, 77, 4242, 90001]:
		for river: int in RiverDefs.count():
			for leg: int in RiverDefs.LEGS_PER_RIVER:
				var made: River = RiverGen.generate(river, leg, seed_value)
				var plan: int = Deeds.PLAN[river * RiverDefs.LEGS_PER_RIVER + leg]
				(
					assert_int(made.deeds.size())
					. override_failure_message("river %d leg %d seed %d" % [river, leg, seed_value])
					. is_equal(0 if plan == Deeds.NONE else 1)
				)
				for deed: Vector3 in made.deeds:
					if Deeds.kind_of(deed) == Deeds.Kind.BRINK:
						continue
					for rock: Vector3 in made.rocks:
						assert_float(absf(rock.y - deed.z)).is_greater(Deeds.CLEAR)


func test_the_same_seed_gives_the_same_deeds() -> void:
	assert_array(RiverGen.generate(3, 3, 5).deeds).is_equal(RiverGen.generate(3, 3, 5).deeds)


func test_a_jam_breaks_only_when_the_crew_pulls_together() -> void:
	var sim: LegSim = _leg(2, 1)
	var jam: Vector3 = _deed(sim, Deeds.Kind.JAM)
	_put(sim, jam.z - 8.0)
	var apart: Array[SimEvent] = _row(sim, 240, 16)
	assert_int(_count(apart, SimEvent.Type.HEAVE)).is_equal(0)
	assert_float(sim.boat.position.y).is_less(jam.z)
	var together: Array[SimEvent] = _row(sim, 34 * 4)
	assert_int(_count(together, SimEvent.Type.HEAVE)).is_equal(DeedSim.heaves(2, false, false))
	assert_int(_count(together, SimEvent.Type.DEED)).is_equal(1)
	assert_int(sim.deeds.count).is_equal(1)
	_row(sim, 60)
	assert_float(sim.boat.position.y).is_greater(jam.z)


func test_a_jam_gives_way_to_a_crew_that_never_finds_a_beat() -> void:
	var sim: LegSim = _leg(2, 1)
	var jam: Vector3 = _deed(sim, Deeds.Kind.JAM)
	_put(sim, jam.z - 6.0)
	var hull: float = sim.boat.hull
	var seen: Array[SimEvent] = _row(sim, DeedSim.JAM_TICKS + 200, 16)
	assert_float(sim.boat.position.y).is_greater(jam.z)
	assert_int(_count(seen, SimEvent.Type.DEED)).is_equal(0)
	assert_float(sim.boat.hull).is_greater(hull - 15.0)


func test_a_big_crew_needs_more_strokes_and_the_first_leg_fewer() -> void:
	assert_int(DeedSim.heaves(4, false, false)).is_greater(DeedSim.heaves(2, false, false))
	assert_int(DeedSim.heaves(2, false, true)).is_less(DeedSim.heaves(2, false, false))
	assert_int(DeedSim.heaves(2, true, true)).is_greater(0)


func test_the_boat_hangs_over_the_edge_until_everybody_is_at_the_bow() -> void:
	var sim: LegSim = _leg(3, 1)
	var brink: Vector3 = _deed(sim, Deeds.Kind.BRINK)
	_put(sim, brink.z - 5.0)
	_row(sim, 120)
	assert_bool(sim.deeds.hanging).is_true()
	assert_int(sim.boat.air_ticks).is_equal(0)
	assert_float(sim.boat.position.y).is_equal_approx(brink.z, 0.1)
	sim.crew.members[0].state = CrewMember.State.STANDING
	sim.crew.members[0].position = Vector2(0.4, 2.6)
	_row(sim, 40)
	assert_bool(sim.deeds.hanging).is_true()
	sim.crew.members[1].state = CrewMember.State.STANDING
	sim.crew.members[1].position = Vector2(-0.4, 2.6)
	var seen: Array[SimEvent] = _row(sim, 40)
	assert_int(_count(seen, SimEvent.Type.FALLS)).is_equal(1)
	assert_int(_count(seen, SimEvent.Type.DEED)).is_greater(0)
	assert_bool(sim.deeds.hanging).is_false()


func test_the_brink_lets_go_of_a_crew_that_only_sits_there() -> void:
	var sim: LegSim = _leg(3, 1)
	_put(sim, _deed(sim, Deeds.Kind.BRINK).z - 3.0)
	var seen: Array[SimEvent] = []
	var inputs: Array[PlayerInput] = _idle(sim)
	for tick: int in DeedSim.BRINK_TICKS + 200:
		sim.step(inputs)
		seen.append_array(sim.events)
	assert_int(_count(seen, SimEvent.Type.FALLS)).is_equal(1)
	assert_int(_count(seen, SimEvent.Type.DEED)).is_equal(0)


func test_every_deed_pays() -> void:
	var result: LegResult = LegResult.new()
	result.deeds = 3
	assert_int(result.total()).is_equal(3 * Deeds.PAY)
	assert_int(LegResult.from_dict(result.to_dict()).deeds).is_equal(3)
