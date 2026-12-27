extends GdUnitTestSuite
## What fills the quiet water and gets a boat going again: BankPush, Ducklings, DockHand, and
## what is only there to be looked at (BankActs, RiverGuests, DucklingRow, GullGuest).

const FRAME: float = 1.0 / 30.0


## A boat with its nose against the left bank of a straight river, nobody rows.
func _stuck_on_the_bank() -> LegSim:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(400.0, 9.0, 0.4))
	SimFixtures.cast_off(leg, SimFixtures.inputs(1))
	leg.boat.position = Vector2(-6.4, 80.0)
	leg.boat.heading = -1.2
	leg.boat.velocity = Vector2(-0.6, 0.0)
	return leg


func test_a_boat_on_the_bank_leans_and_one_stroke_pushes_it_off() -> void:
	var leg: LegSim = _stuck_on_the_bank()
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	leg.boat.velocity = Vector2(-1.0, 0.0)
	var river: River = leg.river
	var push: BankPush = BankPush.new()
	for tick: int in 40:
		leg.boat.position.x = -river.half_width_at(80.0) + 1.0
		leg.boat.position.y = 80.0
		leg.boat.step(river, leg.spec, PackedFloat32Array(), PackedFloat32Array(), 0.0)
		push.step(leg.boat)
	assert_bool(push.is_leaning()).is_true()
	assert_bool(push.stroke(leg.boat, river)).is_true()
	assert_float(leg.boat.velocity.x).is_equal_approx(BankPush.OUT, 0.1)
	assert_float(leg.boat.velocity.y).is_greater(0.3)
	assert_float(leg.boat.turn_rate).is_greater(1.0)
	# One stroke, one push.
	assert_bool(push.stroke(leg.boat, river)).is_false()
	inputs[0].row = 1.0
	leg.step(inputs)
	assert_float(leg.boat.position.x).is_greater(-8.0)


func test_nobody_pushes_in_open_water() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight())
	SimFixtures.cast_off(leg, SimFixtures.inputs(1))
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	for tick: int in 200:
		inputs[0].row = 1.0 if tick % 26 < 12 else 0.0
		leg.step(inputs)
		for event: SimEvent in leg.events:
			assert_int(event.type).is_not_equal(SimEvent.Type.SHOVE)


## Crews that only hammer the button used to hang on a bank for up to fifteen seconds.
func test_no_crew_hangs_on_a_bank_for_long() -> void:
	for style: int in [AutoPilot.Style.CHAOS, AutoPilot.Style.MASH]:
		for run: int in 3:
			var voyage: VoyageSim = VoyageSim.new(0, 1, 500 + run)
			var leg: LegSim = voyage.leg
			var pilot: AutoPilot = AutoPilot.new(0, 500 + run, 0.15)
			pilot.style = style as AutoPilot.Style
			var at: Vector2 = Vector2.INF
			var held: int = 0
			while not leg.is_done():
				leg.step([pilot.step(leg)])
				if leg.phase != LegSim.Phase.RIVER or leg.boat.position.distance_to(at) > 2.0:
					at = leg.boat.position
					held = 0
				held += 1
				(
					assert_int(held)
					. override_failure_message("%d/%d held at %s" % [style, run, at])
					. is_less(8 * LegSim.TICKS_PER_SECOND)
				)


func test_ducklings_sit_in_free_water_beside_the_lane() -> void:
	var total: int = 0
	for river_index: int in RiverDefs.count():
		for leg: int in RiverDefs.LEGS_PER_RIVER:
			var river: River = RiverGen.generate(river_index, leg, 77)
			total += river.ducklings.size()
			assert_int(river.ducklings.size()).is_less_equal(Ducklings.MOST)
			for spot: Vector2 in river.ducklings:
				assert_bool(Ducklings.is_open(river, spot.y)).is_true()
				var out: float = absf(spot.x - river.center_at(spot.y))
				assert_float(out).is_less(river.half_width_at(spot.y) - 2.0)
				for rock: Vector3 in river.rocks:
					var apart: float = spot.distance_to(Vector2(rock.x, rock.y))
					assert_float(apart).is_greater(rock.z + 2.0)
	assert_int(total).is_greater(60)


func test_a_duckling_joins_pays_and_is_told_once() -> void:
	var river: River = SimFixtures.straight()
	river.ducklings = PackedVector2Array([Vector2(3.0, 90.0), Vector2(-7.0, 200.0)])
	var leg: LegSim = SimFixtures.leg_on_river(river)
	SimFixtures.cast_off(leg, SimFixtures.inputs(1))
	leg.boat.position = Vector2(0.5, 88.0)
	var told: int = 0
	for tick: int in 30:
		leg.step(SimFixtures.inputs(1))
		for event: SimEvent in leg.events:
			told += 1 if event.type == SimEvent.Type.DUCKLING else 0
	assert_int(told).is_equal(1)
	assert_int(leg.ducklings).is_equal(1)
	assert_that(Ducklings.ahead(river, 90.5, leg.ducklings, 150.0)).is_equal(Vector2(-7.0, 200.0))
	assert_that(Ducklings.ahead(river, 90.5, leg.ducklings, 20.0)).is_equal(Vector2.INF)
	leg.boat.position.y = river.finish_y() + 0.5
	leg.step(SimFixtures.inputs(1))
	var result: LegResult = leg.result()
	assert_int(result.ducklings).is_equal(1)
	assert_int(result.duckling_pay()).is_equal(Ducklings.PAY)
	assert_int(LegResult.from_dict(result.to_dict()).total()).is_equal(result.total())
	assert_int(LegResult.from_dict({"ducklings": 5000}).ducklings).is_equal(Ducklings.MOST)


func test_a_hard_knock_scares_the_last_duckling_away_for_good() -> void:
	var river: River = SimFixtures.straight()
	river.ducklings = PackedVector2Array([Vector2(3.0, 40.0), Vector2(3.0, 90.0)])
	river.rocks = PackedVector3Array([Vector3(0.0, 93.0, 1.2)])
	var leg: LegSim = SimFixtures.leg_on_river(river)
	SimFixtures.cast_off(leg, SimFixtures.inputs(1))
	leg.ducklings = 0b11
	leg.boat.position = Vector2(0.2, 88.0)
	leg.boat.velocity = Vector2(0.0, 5.0)
	var lost: int = 0
	for tick: int in 60:
		leg.step(SimFixtures.inputs(1))
		for event: SimEvent in leg.events:
			lost += 1 if event.type == SimEvent.Type.DUCKLING_LOST else 0
	assert_int(lost).is_equal(1)
	assert_int(leg.ducklings).is_equal(1)
	assert_int(leg.scared).is_equal(2)


func test_ducks_help_with_the_loading_and_people_do_it_alone() -> void:
	for players: int in [1, 4]:
		var voyage: VoyageSim = VoyageSim.new(0, players, 3)
		var inputs: Array[PlayerInput] = SimFixtures.inputs(players)
		var thrown: int = 0
		for tick: int in 14 * LegSim.TICKS_PER_SECOND:
			voyage.leg.step(inputs)
			for event: SimEvent in voyage.leg.events:
				thrown += 1 if event.type == SimEvent.Type.DUCK_LOAD else 0
		assert_int(thrown).is_equal(voyage.leg.cargo.aboard_count())
		if players == 4:
			assert_int(thrown).is_equal(0)
		else:
			var all: int = voyage.leg.cargo.crates.size()
			assert_int(thrown).is_equal(mini(all, DockHand.ENOUGH))


func test_the_first_leg_never_empties_the_boat_with_one_knock() -> void:
	for merciful: bool in [true, false]:
		var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), 1, [0, 0, 0, 0, 0, 0])
		leg.cargo.is_merciful = merciful
		for index: int in 6:
			leg.cargo.place_on_deck(leg.cargo.crates[index], CargoSim.deck_slot(index))
		for tick: int in 40:
			var knock: Vector2 = Vector2(9.0, 0.0) if tick == 0 else Vector2.ZERO
			leg.cargo.step(leg.boat, leg.river, leg.spec, knock, 0.0, 0.0)
		assert_int(leg.cargo.aboard_count()).is_equal(3 if merciful else 1)


func test_a_crate_flies_aboard_from_the_edge_of_the_dock() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 4, 3)
	var leg: LegSim = voyage.leg
	var member: CrewMember = leg.crew.members[0]
	var inputs: Array[PlayerInput] = SimFixtures.inputs(4)
	leg.step(inputs)
	member.position = leg.cargo.crates[0].position
	inputs[0].press_grab()
	leg.step(inputs)
	assert_int(member.held).is_equal(0)
	member.position = Vector2(-CrewSim.DECK_X - 0.6, 0.0)
	member.facing = PI * 0.5
	inputs[0].press_grab()
	leg.step(inputs)
	assert_int(member.held).is_equal(-1)
	assert_int(leg.cargo.crates[0].zone).is_equal(CrateState.Zone.DECK)
	# And from there one press is enough to sit down.
	inputs[0].press_interact()
	leg.step(inputs)
	assert_int(member.state).is_equal(CrewMember.State.SEATED)


func test_the_wire_carries_ducklings_and_the_lean() -> void:
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.resize(2, 1, 2)
	snapshot.ducklings = 0b100000000101
	snapshot.leaning = true
	var back: LegSnapshot = SnapshotCodec.decode(SnapshotCodec.encode(snapshot))
	assert_int(back.ducklings).is_equal(snapshot.ducklings)
	assert_bool(back.leaning).is_true()
	snapshot.leaning = false
	snapshot.ducklings = 1 << 20
	back = SnapshotCodec.decode(SnapshotCodec.encode(snapshot))
	assert_bool(back.leaning).is_false()
	assert_int(back.ducklings).is_equal(0)


func test_every_quiet_stretch_has_a_scene_and_it_is_the_same_for_everybody() -> void:
	for river_index: int in RiverDefs.count():
		var river: River = RiverGen.generate(river_index, 0, 12)
		var plan: PackedVector3Array = ActPlan.of(river).duplicate()
		# An island or a pier is a scene of its own, and no other one stands in its light.
		var others: int = river.forks.size() + river.piers.size()
		assert_int(plan.size() + others).is_greater(3)
		ActPlan.of(RiverGen.generate(river_index, 1, 12))
		assert_that(ActPlan.of(RiverGen.generate(river_index, 0, 12))).is_equal(plan)
		for act: Vector3 in plan:
			assert_bool(BankLife.is_open(river, act.y, 5.0)).is_true()
			assert_bool(ActPlan.is_stage(river, act.z, 3.0, act.y)).is_true()
			assert_bool(ActPlan.is_stage(river, act.z, 20.0, act.y)).is_false()


func test_scenes_begin_when_the_boat_comes_and_splash() -> void:
	var river: River = RiverGen.generate(0, 0, 12)
	var scenery: RiverScenery = auto_free(RiverScenery.new())
	add_child(scenery)
	scenery.build(river)
	var acts: BankActs = scenery.acts
	assert_int(acts.act_count()).is_equal(ActPlan.of(river).size())
	var splashes: Array[Vector2] = []
	acts.splashed.connect(func(at: Vector2, _size: float) -> void: splashes.append(at))
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.phase = LegSim.Phase.RIVER
	snapshot.boat_velocity = Vector2(0.0, 4.0)
	var y: float = 10.0
	while y < river.finish_y():
		y += 4.0 * FRAME
		snapshot.boat_position = Vector2(river.center_at(y), y)
		acts.update(snapshot, RiverScenery.to_world(river, snapshot.boat_position), FRAME)
	assert_int(acts.begun()).is_equal(acts.act_count())
	assert_int(splashes.size()).is_greater(0)


func test_every_figure_has_a_body() -> void:
	for id: String in [
		"villager",
		"arm",
		"legs",
		"rod",
		"boot",
		"stump",
		"goose",
		"wing",
		"plank",
		"cow",
		"cow_head",
		"bear",
		"paw",
		"penguin",
		"frog",
		"lily",
		"drift"
	]:
		var part: MeshInstance3D = auto_free(ActFigures.part(id))
		assert_int(part.mesh.get_surface_count()).override_failure_message(id).is_equal(1)


func test_ducklings_swim_behind_the_boat() -> void:
	var river: River = RiverGen.generate(0, 0, 12)
	river.ducklings = PackedVector2Array([Vector2(river.center_at(60.0) + 5.0, 60.0)])
	var guests: RiverGuests = auto_free(RiverGuests.new())
	add_child(guests)
	var row: DucklingRow = guests.ducklings
	row.build(river)
	assert_int(row.count()).is_equal(1)
	var bird: Node3D = row.get_child(0)
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.phase = LegSim.Phase.RIVER
	for step: int in 500:
		var y: float = 50.0 + float(step) * 0.12
		snapshot.boat_position = Vector2(river.center_at(y), y)
		snapshot.ducklings = 1 if y > 60.0 else 0
		row.update(snapshot, FRAME)
	assert_bool(bird.visible).is_true()
	var behind: float = snapshot.boat_position.y + bird.position.z
	assert_float(behind).is_between(2.0, 6.0)


func test_a_gull_lands_on_a_head_and_leaves_at_a_knock() -> void:
	var rower: CharacterModel = auto_free(CharacterModel.new())
	add_child(rower)
	rower.build(0, "", false)
	var gull: GullGuest = auto_free(GullGuest.new())
	add_child(gull)
	var crew: Array[CharacterModel] = [rower]
	for step: int in 40 * 30:
		gull.update(crew, true, FRAME)
		if gull.state == GullGuest.State.SITTING:
			break
	assert_int(gull.state).is_equal(GullGuest.State.SITTING)
	assert_bool(gull.visible).is_true()
	gull.startle()
	for step: int in 90:
		gull.update(crew, false, FRAME)
	assert_int(gull.state).is_equal(GullGuest.State.AWAY)
	assert_bool(gull.visible).is_false()


## Ticks a crew that rows straight at a shut floe door needs to get behind it.
func _through_the_ice(players: int) -> int:
	var river: River = SimFixtures.straight(400.0, 9.5, 1.2)
	river.floe_gates.append(Vector4(60.0, 0.0, 1.0e9, 0.75))
	var leg: LegSim = SimFixtures.leg_on_river(river, players)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(players)
	SimFixtures.cast_off(leg, inputs)
	leg.boat.position = Vector2(0.0, 45.0)
	for tick: int in 60 * LegSim.TICKS_PER_SECOND:
		for input: PlayerInput in inputs:
			input.row = 1.0 if tick % 30 < 17 else 0.0
		leg.step(inputs)
		if leg.boat.position.y > 66.0:
			return tick
	return -1


## Nobody is there to call stop to: the ice gives way to somebody alone, a crew has to wait.
func test_the_ice_gives_way_to_somebody_alone() -> void:
	assert_int(_through_the_ice(1)).is_between(1, 12 * LegSim.TICKS_PER_SECOND)
	assert_int(_through_the_ice(2)).is_equal(-1)


## The current takes a slow boat along, but only when one person is aboard. Dead water takes nobody.
func test_the_current_helps_only_somebody_alone() -> void:
	var speeds: PackedFloat32Array = PackedFloat32Array()
	for case: Vector2 in [Vector2(1, 1.0), Vector2(2, 1.0), Vector2(1, 0.0)]:
		var players: int = int(case.x)
		var river: River = SimFixtures.straight(400.0, 9.5, case.y)
		var leg: LegSim = SimFixtures.leg_on_river(river, players)
		assert_bool(leg.is_lone()).is_equal(players == 1)
		leg.boat.lone = leg.is_lone()
		leg.boat.position = Vector2(0.0, 60.0)
		for tick: int in 150:
			var none: PackedFloat32Array = PackedFloat32Array()
			leg.boat.step(leg.river, leg.spec, none, none, 0.0)
		speeds.append(leg.boat.velocity.y)
	assert_float(speeds[0]).is_greater(speeds[1] + 0.4)
	assert_float(speeds[2]).is_equal_approx(0.0, 0.01)


## Alone and with a bad crew of ducks: on every river the boat makes way again within seconds.
func test_a_boat_with_one_person_never_crawls_for_long() -> void:
	for river: int in RiverDefs.count():
		for style: int in [AutoPilot.Style.NORMAL, AutoPilot.Style.MASH]:
			var voyage: VoyageSim = VoyageSim.new(river, 1, 503)
			voyage.leg_index = 2
			voyage.start_leg()
			var leg: LegSim = voyage.leg
			var pilot: AutoPilot = AutoPilot.new(0, 503, 0.15)
			pilot.style = style as AutoPilot.Style
			var way: PackedFloat32Array = PackedFloat32Array()
			var crawl: int = 0
			var longest: int = 0
			while not leg.is_done():
				leg.step([pilot.step(leg)])
				way.append(leg.boat.position.y)
				var now: int = way.size() - 1
				var is_slow: bool = now >= 150 and way[now] - way[now - 150] < 7.5
				is_slow = is_slow and leg.phase == LegSim.Phase.RIVER
				is_slow = is_slow and leg.river_ticks > 150
				crawl = crawl + 1 if is_slow else 0
				longest = maxi(longest, crawl)
			(
				assert_int(longest)
				. override_failure_message("river %d, %d: %d ticks" % [river, style, longest])
				. is_less(8 * LegSim.TICKS_PER_SECOND)
			)


func test_ice_is_shouldered_aside_in_the_picture() -> void:
	var hull: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
	var away: Vector2 = RiverHazards.shouldered(Vector2(9.0, 0.0), 1.6, hull)
	assert_vector(away).is_equal(Vector2(9.0, 0.0))
	var left: Vector2 = RiverHazards.shouldered(Vector2(-1.0, 0.5), 1.6, hull)
	assert_float(left.length()).is_equal_approx(1.6 + BoatSim.HULL_RADIUS, 0.001)
	assert_float(left.x).is_less(-2.0)
