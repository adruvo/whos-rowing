extends GdUnitTestSuite
## Islands and their arms (RiverFork, ForkGen) and what the arms ask (ArmSim).


func _with(arm: RiverFork.Arm) -> River:
	for river: int in range(1, RiverDefs.count()):
		for leg: int in range(1, RiverDefs.LEGS_PER_RIVER):
			for number: int in RiverDefs.fork_count(river, leg):
				var pair: Vector2i = ForkGen.arms_of(river, leg, number, 11)
				if pair.x == arm or pair.y == arm:
					return RiverGen.generate(river, leg, 11)
	return null


func _fork_of(river: River, arm: RiverFork.Arm) -> RiverFork:
	for fork: RiverFork in river.forks:
		if fork.side_of(arm) != 0:
			return fork
	return null


## A crew that sits in this arm, a little before y.
func _leg_in(arm: RiverFork.Arm, share: float, players: int = 2) -> LegSim:
	var river: River = _with(arm)
	var fork: RiverFork = _fork_of(river, arm)
	river.troubles.clear()
	var leg: LegSim = LegSim.new(
		river,
		BoatSpec.from_upgrades({}, players),
		players,
		PackedInt32Array([0, 3, 4]),
		SimRng.new(3)
	)
	for index: int in 3:
		leg.cargo.place_on_deck(leg.cargo.crates[index], CargoSim.deck_slot(index))
	leg.crew.seat_all(leg.cargo)
	SimFixtures.cast_off(leg, SimFixtures.inputs(players))
	river.wish = fork.side_of(arm)
	var y: float = lerpf(fork.start, fork.end, share)
	river.side = river.wish
	leg.boat.position = Vector2(river.lane_x_at(y), y)
	leg.boat.velocity = Vector2.ZERO
	leg.boat.heading = 0.0
	return leg


func test_every_leg_but_the_first_forks_and_the_pairs_change() -> void:
	for river: int in RiverDefs.count():
		var before: Vector2i = Vector2i.ZERO
		for leg: int in RiverDefs.LEGS_PER_RIVER:
			var made: River = RiverGen.generate(river, leg, 23)
			assert_int(made.forks.size()).is_equal(RiverDefs.fork_count(river, leg))
			for number: int in made.forks.size():
				var fork: RiverFork = made.forks[number]
				assert_int(fork.left).is_not_equal(fork.right)
				var pair: Vector2i = Vector2i(
					mini(fork.left, fork.right), maxi(fork.left, fork.right)
				)
				assert_vector(pair).is_not_equal(before)
				before = pair
				# Seen for a while before one has to know.
				assert_float(fork.start).is_greater(River.DOCK_Y + RiverFork.READ)
				assert_float(fork.end - fork.start).is_between(60.0, 150.0)
				assert_float(fork.end).is_less(made.finish_y())


func test_the_same_seed_gives_everybody_the_same_arms() -> void:
	var a: River = RiverGen.generate(3, 2, 99)
	var b: River = RiverGen.generate(3, 2, 99)
	assert_int(a.forks.size()).is_equal(2)
	for index: int in 2:
		assert_int(a.forks[index].left).is_equal(b.forks[index].left)
		assert_float(a.forks[index].start).is_equal(b.forks[index].start)
	assert_array(Array(a.finds)).is_equal(Array(b.finds))
	assert_array(Array(a.piers)).is_equal(Array(b.piers))


func test_both_arms_are_free_from_the_sign_to_the_end() -> void:
	for river_index: int in range(1, RiverDefs.count()):
		for seed_value: int in [5, 77]:
			var river: River = RiverGen.generate(river_index, 2, seed_value)
			for fork: RiverFork in river.forks:
				for side: int in [-1, 1]:
					_check_lane(river, fork, side)


func test_two_islands_have_open_water_between_them() -> void:
	for leg: int in RiverDefs.LEGS_PER_RIVER:
		for seed_value: int in range(70, 90):
			var river: River = RiverGen.generate(3, leg, seed_value)
			for index: int in range(1, river.forks.size()):
				var gap: float = river.forks[index].start - river.forks[index - 1].end
				assert_float(gap).is_greater(RiverFork.OUT + RiverFork.LEAD - 2.0)


func _check_lane(river: River, fork: RiverFork, side: int) -> void:
	river.wish = side
	var y: float = fork.start + 1.0
	while y < fork.end:
		river.side = side
		var x: float = river.lane_x_at(y)
		var edges: Vector2 = river.edges_at(Vector2(x, y))
		assert_int(river.side_at(Vector2(x, y))).is_equal(side)
		assert_float(minf(x - edges.x, edges.y - x)).is_greater(BoatSpec.HALF_WIDTH + 0.4)
		for rock: Vector3 in river.rocks:
			if absf(rock.y - y) < 1.0:
				var tip: bool = absf(rock.y - ForkGen.tip_of(river, fork).y) < 0.1
				var gap: float = absf(rock.x - river.lane_x_at(rock.y)) - rock.z
				if not tip:
					assert_float(gap).is_greater(BoatSpec.HALF_WIDTH)
		y += 2.0
	river.side = 0


func test_an_arm_has_its_own_water() -> void:
	var river: River = _with(RiverFork.Arm.SHORT_CUT)
	var fork: RiverFork = _fork_of(river, RiverFork.Arm.SHORT_CUT)
	var side: int = fork.side_of(RiverFork.Arm.SHORT_CUT)
	var y: float = (fork.start + fork.end) * 0.5
	river.wish = side
	river.side = side
	var fast: Vector2 = Vector2(river.lane_x_at(y), y)
	river.side = -side
	var slow: Vector2 = Vector2(river.lane_x_at(y), y)
	assert_float(river.speed_at(fast)).is_greater(river.speed_at(slow) + 1.5)
	river.notice(fast)
	assert_int(river.side).is_equal(side)
	assert_float(river.current_at(y)).is_equal_approx(river.speed_at(fast), 0.001)
	assert_int(river.arm_at(fast)).is_equal(RiverFork.Arm.SHORT_CUT)
	assert_str(RiverFork.picture_key(RiverFork.Arm.SHORT_CUT)).is_equal("ARM_SHORT_CUT")


func test_nobody_rows_through_the_island() -> void:
	var river: River = _with(RiverFork.Arm.MILL)
	var fork: RiverFork = river.forks[0]
	var y: float = (fork.start + fork.end) * 0.5
	var middle: float = ForkGen.tip_of(river, fork).x
	var left: Vector2 = river.edges_at(
		Vector2(river.center_at(y) - river.half_width_at(y) + 1.0, y)
	)
	var right: Vector2 = river.edges_at(
		Vector2(river.center_at(y) + river.half_width_at(y) - 1.0, y)
	)
	assert_float(left.y).is_less(right.x)
	assert_float(middle).is_not_equal(0.0)
	assert_bool(BoatCourse.is_blocked(river, Vector2((left.y + right.x) * 0.5, y))).is_true()


func test_a_call_decides_and_a_boat_that_leans_decides_too() -> void:
	var river: River = RiverGen.generate(3, 1, 11)
	var leg: LegSim = SimFixtures.leg_on_river(river, 2)
	SimFixtures.cast_off(leg, SimFixtures.inputs(2))
	leg.boat.position = Vector2(
		river.center_at(river.forks[0].start - 40.0), river.forks[0].start - 40.0
	)
	leg.hear(0, CallDefs.Call.LEFT)
	leg.step(SimFixtures.inputs(2))
	leg.step(SimFixtures.inputs(2))
	assert_int(river.wish).is_equal(-1)
	leg.hear(1, CallDefs.Call.RIGHT)
	leg.step(SimFixtures.inputs(2))
	assert_int(river.wish).is_equal(1)
	assert_float(river.lane_x_at(river.forks[0].start - 2.0)).is_greater(
		river.center_at(river.forks[0].start - 2.0)
	)


func test_the_miller_wakes_when_everybody_honks_at_once() -> void:
	var leg: LegSim = _leg_in(RiverFork.Arm.MILL, RiverFork.GATE_AT - 0.1)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	inputs[0].press_honk()
	leg.step(inputs)
	assert_int(leg.arms.awake).is_equal(0)
	for tick: int in ArmSim.CHORUS + 5:
		leg.step(inputs)
	inputs[1].press_honk()
	leg.step(inputs)
	assert_int(leg.arms.awake).is_equal(0)
	inputs[0].press_honk()
	leg.step(inputs)
	assert_int(leg.arms.awake).is_greater(0)
	for tick: int in 30:
		leg.step(inputs)
	assert_float(leg.arms.gate).is_greater(0.9)
	assert_bool(ArmSim.is_awake_in(leg.arms.packed())).is_true()
	assert_float(ArmSim.gate_in(leg.arms.packed())).is_greater(0.9)


func test_a_shut_gate_stops_the_boat_and_an_open_one_gives_a_sack() -> void:
	var leg: LegSim = _leg_in(RiverFork.Arm.MILL, RiverFork.GATE_AT - 0.06)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	var gate: float = leg.river.forks[0].gate_y()
	for fork: RiverFork in leg.river.forks:
		if fork.side_of(RiverFork.Arm.MILL) != 0:
			gate = fork.gate_y()
	for tick: int in 120:
		leg.boat.velocity = Vector2(0.0, 2.0)
		leg.step(inputs)
	assert_float(leg.boat.position.y + BoatSpec.HALF_LENGTH).is_less(gate + 0.3)
	inputs[0].press_honk()
	inputs[1].press_honk()
	var aboard: int = leg.cargo.aboard_count()
	for tick: int in 170:
		leg.boat.velocity = Vector2(0.0, 3.0)
		leg.step(inputs)
	assert_float(leg.boat.position.y).is_greater(gate)
	assert_int(leg.cargo.aboard_count()).is_equal(aboard + 1)


func test_the_cave_is_dark_until_somebody_stands_at_the_bow() -> void:
	var leg: LegSim = _leg_in(RiverFork.Arm.CAVE, 0.5)
	leg.step(SimFixtures.inputs(2))
	assert_bool(leg.river.is_dark(leg.boat.position)).is_true()
	assert_bool(ArmSim.is_blind(leg)).is_true()
	assert_bool(leg.sees(0)).is_false()
	leg.crew.members[1].state = CrewMember.State.STANDING
	leg.crew.members[1].position = ArmPilot.BOW
	assert_bool(ArmSim.is_blind(leg)).is_false()
	assert_bool(leg.sees(0)).is_true()


func test_smugglers_crates_can_be_taken_and_their_owners_come() -> void:
	var leg: LegSim = _leg_in(RiverFork.Arm.CREEK, 0.02)
	leg.step(SimFixtures.inputs(2))
	assert_object(leg.troubles.find(TroubleDefs.Kind.HADDOCK)).is_null()
	leg.boat.position.y = _fork_of(leg.river, RiverFork.Arm.CREEK).start + ArmSim.BROTHERS - 0.5
	for tick: int in 30:
		leg.boat.velocity = Vector2(0.0, 2.0)
		leg.step(SimFixtures.inputs(2))
	assert_int(leg.troubles.active.size()).is_equal(1)
	assert_float(leg.troubles.active[0].now.side()).is_equal(float(leg.river.side))
	assert_object(leg.troubles.find(TroubleDefs.Kind.HADDOCK)).is_not_null()
	var crate: CrateState = null
	for one: CrateState in leg.cargo.crates:
		if one.zone == CrateState.Zone.MOORED and one.arm == RiverFork.Arm.CREEK:
			crate = one
			break
	assert_object(crate).is_not_null()
	var member: CrewMember = leg.crew.members[1]
	member.state = CrewMember.State.STANDING
	member.position = Vector2(0.8, 0.0)
	member.facing = PI * 0.5
	assert_bool(CrewMotion.looks_out(member)).is_true()
	leg.boat.position = crate.position - Vector2(2.2, 0.0)
	leg.boat.heading = 0.0
	leg.boat.velocity = Vector2.ZERO
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	inputs[1].press_grab()
	leg.step(inputs)
	assert_int(member.held).is_equal(crate.id)
	assert_int(crate.zone).is_equal(CrateState.Zone.HELD)


func test_the_signpost_falls_once_when_the_boat_hits_it() -> void:
	var leg: LegSim = _leg_in(RiverFork.Arm.MILL, 0.1)
	var tip: Vector2 = ForkGen.tip_of(leg.river, leg.river.forks[0])
	leg.boat.position = tip - Vector2(0.0, BoatSpec.HALF_LENGTH + 2.4)
	leg.boat.velocity = Vector2(0.0, 3.0)
	var posts: int = 0
	for tick: int in 90:
		leg.step(SimFixtures.inputs(2))
		for event: SimEvent in leg.events:
			posts += 1 if event.type == SimEvent.Type.SIGNPOST else 0
	assert_int(posts).is_equal(1)
	assert_bool(ArmSim.is_fallen_in(leg.arms.packed(), 0)).is_true()
	assert_bool(ArmSim.is_fallen_in(leg.arms.packed(), 1)).is_false()


func test_a_crew_that_wants_coins_weighs_the_arms() -> void:
	var leg: LegSim = _leg_in(RiverFork.Arm.SHORT_CUT, 0.1)
	var fork: RiverFork = _fork_of(leg.river, RiverFork.Arm.SHORT_CUT)
	var side: int = fork.side_of(RiverFork.Arm.SHORT_CUT)
	var fresh: float = ArmPilot.worth(leg, fork, side)
	leg.boat.hull = leg.spec.hull_max * 0.2
	assert_float(ArmPilot.worth(leg, fork, side)).is_less(fresh)


func test_the_rock_of_the_cave_leaves_the_water_free() -> void:
	var river: River = _with(RiverFork.Arm.CAVE)
	var fork: RiverFork = _fork_of(river, RiverFork.Arm.CAVE)
	var side: int = fork.side_of(RiverFork.Arm.CAVE)
	var edges: Callable = func(one: RiverFork, y: float) -> Vector2:
		var half: float = river.half_width_at(y)
		return one.island(river.center_at(y) - half, river.center_at(y) + half)
	var tool: SurfaceTool = MeshKit.begin()
	CaveShell.walls(tool, river, fork, side, edges, Color.GRAY)
	var points: PackedVector3Array = MeshKit.commit(tool).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_int(CaveShell.BANDS.size()).is_equal(CaveShell.SHAPE.size() - 1)
	assert_int(CaveShell.spots(river, fork, side, edges).size()).is_greater(3)
	assert_int(points.size()).is_between(1000, 24000)
	for point: Vector3 in points:
		var over: float = point.y - RiverScenery.surface_height(river, -point.z)
		var bank: float = river.center_at(-point.z) + float(side) * river.half_width_at(-point.z)
		var inward: float = (bank - point.x) * float(side)
		var land: Vector2 = edges.call(fork, -point.z)
		var wide: float = absf(bank - (land.y if side > 0 else land.x))
		if over > 0.2 and over < 3.0:
			assert_bool(inward > 1.4 and inward < wide - 1.4).is_false()


func test_the_hands_of_a_bot_know_when_an_arm_is_over() -> void:
	var leg: LegSim = _leg_in(RiverFork.Arm.CAVE, 0.5)
	leg.step(SimFixtures.inputs(2))
	assert_int(leg.river.side).is_not_equal(0)
	leg.boat.position.y = _fork_of(leg.river, RiverFork.Arm.CAVE).end + 1.0
	# The river still says which side it was, but there is no arm to work on.
	var pilot: ArmPilot = ArmPilot.new(0, PlayerInput.new(), 5)
	assert_bool(pilot.act(leg, leg.crew.members[0])).is_false()
