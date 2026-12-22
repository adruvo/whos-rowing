extends GdUnitTestSuite
## LegSim, LegScoring, LegResult, VoyageSim, AutoPilot and LegSnapshot.


func _row_both(leg: LegSim, held: Array[PlayerInput], ticks: int) -> void:
	# A steady stroke: hold for the pull, release for the recovery.
	var cycle: int = OarSim.PULL_TICKS + OarSim.RECOVER_TICKS + 3
	for tick: int in ticks:
		var pulling: bool = tick % cycle <= OarSim.PULL_TICKS
		for input: PlayerInput in held:
			input.row = 1.0 if pulling else 0.0
		leg.step(held)


func _play(voyage: VoyageSim, pilots: Array[AutoPilot], limit: int = 40000) -> int:
	var inputs: Array[PlayerInput] = SimFixtures.inputs(pilots.size())
	var ticks: int = 0
	while voyage.phase == VoyageSim.Phase.LEG and ticks < limit:
		for slot: int in pilots.size():
			inputs[slot] = pilots[slot].step(voyage.leg)
		voyage.step(inputs)
		ticks += 1
	return ticks


func _count(events: Array[SimEvent], type: int) -> int:
	var total: int = 0
	for event: SimEvent in events:
		total += 1 if event.type == type else 0
	return total


func _rhythm(synced: int, strokes: int) -> RhythmMeter:
	var meter: RhythmMeter = RhythmMeter.new([-1, 1])
	meter.synced_total = synced
	meter.strokes_total = strokes
	return meter


func test_sync_bonus_pays_for_the_share_of_strokes_in_time() -> void:
	assert_int(LegScoring.sync_bonus(5, 10)).is_equal(0)
	assert_int(LegScoring.sync_bonus(14, 100)).is_equal(0)
	assert_int(LegScoring.sync_bonus(50, 100)).is_equal(LegScoring.SYNC_BONUS_CAP)
	var half: int = LegScoring.sync_bonus(30, 100)
	assert_int(half).is_between(30, 60)
	# Rowing longer with the same rhythm does not pay more.
	assert_int(LegScoring.sync_bonus(300, 1000)).is_equal(half)


func test_scoring_pays_cargo_and_bonuses_only_for_a_delivery() -> void:
	var rhythm: RhythmMeter = _rhythm(30, 80)
	var bonus: int = LegScoring.sync_bonus(30, 80)
	var types: PackedInt32Array = [0, 1]
	var conditions: PackedFloat32Array = [1.0, 0.5]
	var result: LegResult = LegScoring.compute(
		LegResult.Outcome.DELIVERED, types, conditions, 3, 80.0, 100.0, rhythm, 0
	)
	assert_int(result.delivered).is_equal(2)
	assert_int(result.loaded).is_equal(3)
	assert_int(result.cargo_pay).is_equal(CrateDefs.VALUES[0] + CrateDefs.VALUES[1] / 2)
	assert_int(result.time_bonus).is_equal(30)
	assert_int(result.sync_bonus).is_equal(bonus)
	assert_int(result.dry_bonus).is_equal(LegScoring.DRY_BONUS)
	assert_int(result.total()).is_equal(result.cargo_pay + 30 + bonus + LegScoring.DRY_BONUS)
	assert_bool(result.is_success()).is_true()
	var sunk: LegResult = LegScoring.compute(
		LegResult.Outcome.SUNK, types, conditions, 3, 80.0, 100.0, rhythm, 0
	)
	assert_int(sunk.total()).is_equal(0)
	assert_bool(sunk.is_success()).is_false()
	assert_int(sunk.synced).is_equal(30)


func test_scoring_caps_bonuses_and_an_empty_boat_earns_nothing() -> void:
	var one: PackedInt32Array = [3]
	var fine: PackedFloat32Array = [1.0]
	var capped: LegResult = LegScoring.compute(
		LegResult.Outcome.DELIVERED, one, fine, 1, 0.0, 999.0, _rhythm(200, 400), 2
	)
	assert_int(capped.time_bonus).is_equal(LegScoring.TIME_BONUS_CAP)
	assert_int(capped.sync_bonus).is_equal(LegScoring.SYNC_BONUS_CAP)
	assert_int(capped.dry_bonus).is_equal(0)
	var late: LegResult = LegScoring.compute(
		LegResult.Outcome.DELIVERED, one, fine, 1, 500.0, 100.0, _rhythm(0, 0), 0
	)
	assert_int(late.time_bonus).is_equal(0)
	var empty: LegResult = LegScoring.compute(
		LegResult.Outcome.DELIVERED,
		PackedInt32Array(),
		PackedFloat32Array(),
		4,
		10.0,
		100.0,
		_rhythm(50, 100),
		0
	)
	assert_int(empty.total()).is_equal(0)
	assert_bool(empty.is_success()).is_false()
	assert_float(LegScoring.par_seconds(370.0)).is_equal_approx(100.0, 0.01)


func test_leg_result_round_trips_and_survives_garbage() -> void:
	var result: LegResult = LegResult.new()
	result.outcome = LegResult.Outcome.DELIVERED
	result.loaded = 5
	result.delivered = 4
	result.cargo_pay = 90
	result.time_bonus = 10
	result.sync_bonus = 20
	result.dry_bonus = 20
	result.seconds = 91.5
	result.synced = 33
	result.swims = 1
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(result.to_dict()))
	var back: LegResult = LegResult.from_dict(parsed)
	assert_int(back.outcome).is_equal(LegResult.Outcome.DELIVERED)
	assert_int(back.total()).is_equal(140)
	assert_int(back.delivered).is_equal(4)
	assert_int(back.swims).is_equal(1)
	assert_float(back.seconds).is_equal_approx(91.5, 0.001)
	var broken: LegResult = LegResult.from_dict({"outcome": "x", "loaded": [], "seconds": "long"})
	assert_int(broken.outcome).is_equal(LegResult.Outcome.NONE)
	assert_int(broken.total()).is_equal(0)


func test_leg_starts_at_the_dock_with_ducks_in_the_empty_seats() -> void:
	var river: River = RiverGen.generate(0, 0, 3)
	var leg: LegSim = LegSim.new(river, BoatSpec.from_upgrades({}, 1), 1, [0, 1, 2], SimRng.new(1))
	assert_int(leg.phase).is_equal(LegSim.Phase.DOCK)
	assert_int(leg.player_count()).is_equal(1)
	assert_array(Array(leg.seat_owner)).is_equal([0, -1])
	assert_vector(leg.boat.position).is_equal(LegSim.dock_position(river))
	assert_float(leg.progress()).is_equal(0.0)
	assert_bool(leg.is_done()).is_false()
	assert_int(leg.par_ticks()).is_greater(1500)
	var damaged: LegSim = LegSim.new(
		river, BoatSpec.from_upgrades({}, 1), 1, [0], SimRng.new(1), 250.0
	)
	assert_float(damaged.boat.hull).is_equal(BoatSpec.BASE_HULL)


func test_cast_off_needs_cargo_and_a_seated_crew_and_can_be_called_off() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight())
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	leg.step(inputs)
	assert_int(leg.cast_off_ticks).is_equal(LegSim.CAST_OFF_TICKS - 1)
	inputs[0].press_interact()
	leg.step(inputs)
	assert_int(leg.cast_off_ticks).is_equal(-1)
	assert_int(leg.phase).is_equal(LegSim.Phase.DOCK)
	inputs[0].press_interact()
	var cast: int = 0
	for tick: int in LegSim.CAST_OFF_TICKS + 2:
		leg.step(inputs)
		cast += _count(leg.events, SimEvent.Type.CAST_OFF)
	assert_int(cast).is_equal(1)
	assert_int(leg.phase).is_equal(LegSim.Phase.RIVER)
	assert_int(leg.loaded).is_equal(2)


func test_the_tide_leaves_without_you_and_the_dock_hand_helps() -> void:
	var river: River = SimFixtures.straight()
	var leg: LegSim = LegSim.new(
		river, BoatSpec.from_upgrades({}, 4), 4, [0, 1, 2, 3], SimRng.new(1)
	)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(4)
	for tick: int in LegSim.DOCK_SECONDS * LegSim.TICKS_PER_SECOND:
		leg.step(inputs)
	assert_int(leg.phase).is_equal(LegSim.Phase.RIVER)
	assert_int(leg.loaded).is_equal(LegSim.HELPER_CRATES)
	assert_bool(leg.crew.all_seated()).is_true()


func test_old_press_counters_are_not_read_as_presses_on_the_first_tick() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight())
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	inputs[0].interact = 7
	inputs[0].grab = 3
	inputs[0].honk = 9
	leg.step(inputs)
	assert_int(leg.crew.members[0].state).is_equal(CrewMember.State.SEATED)
	assert_int(leg.events.size()).is_equal(0)


func test_honk_is_a_shout_without_the_horn() -> void:
	var river: River = SimFixtures.straight()
	var plain: LegSim = SimFixtures.leg_on_river(river)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	plain.step(inputs)
	inputs[0].press_honk()
	plain.step(inputs)
	assert_int(_count(plain.events, SimEvent.Type.HONK)).is_equal(1)
	assert_float(plain.events[0].value).is_equal(0.0)
	var spec: BoatSpec = BoatSpec.from_upgrades({"horn": 1}, 1)
	var loud: LegSim = LegSim.new(river, spec, 1, [0], SimRng.new(1))
	var fresh: Array[PlayerInput] = SimFixtures.inputs(1)
	loud.step(fresh)
	fresh[0].press_honk()
	loud.step(fresh)
	assert_float(loud.events[0].value).is_equal(1.0)


func test_rowing_moves_the_boat_and_the_duck_rows_in_sync() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(600.0))
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	SimFixtures.cast_off(leg, inputs)
	var start: float = leg.boat.position.y
	var strokes: int = 0
	var syncs: int = 0
	var cycle: int = OarSim.PULL_TICKS + OarSim.RECOVER_TICKS + 3
	for tick: int in 300:
		inputs[0].row = 1.0 if tick % cycle <= OarSim.PULL_TICKS else 0.0
		leg.step(inputs)
		strokes += _count(leg.events, SimEvent.Type.STROKE)
		syncs += _count(leg.events, SimEvent.Type.SYNC)
	assert_float(leg.boat.position.y - start).is_greater(12.0)
	assert_int(strokes).is_greater_equal(18)
	assert_int(syncs).is_greater_equal(3)
	assert_int(leg.rhythm.synced_total).is_equal(syncs)
	assert_float(leg.progress()).is_greater(0.0)


func test_two_humans_out_of_rhythm_get_no_sync_and_go_slower() -> void:
	var distances: Array[float] = []
	var synced: Array[int] = []
	var cycle: int = OarSim.PULL_TICKS + OarSim.RECOVER_TICKS + 3
	for offset: int in [0, 14]:
		var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(900.0, 30.0), 2)
		var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
		SimFixtures.cast_off(leg, inputs)
		var start: Vector2 = leg.boat.position
		for tick: int in 360:
			inputs[0].row = 1.0 if tick % cycle <= OarSim.PULL_TICKS else 0.0
			inputs[1].row = 1.0 if (tick + offset) % cycle <= OarSim.PULL_TICKS else 0.0
			leg.step(inputs)
		distances.append(leg.boat.position.distance_to(start))
		synced.append(leg.rhythm.synced_total)
	assert_int(synced[0]).is_greater(8)
	assert_int(synced[1]).is_less(3)
	assert_float(distances[0]).is_greater(distances[1])


func test_mistimed_press_is_a_crab() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight())
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	SimFixtures.cast_off(leg, inputs)
	inputs[0].row = 1.0
	for tick: int in 8:
		leg.step(inputs)
	inputs[0].row = 0.0
	leg.step(inputs)
	leg.step(inputs)
	inputs[0].row = 1.0
	leg.step(inputs)
	assert_int(_count(leg.events, SimEvent.Type.CRAB)).is_equal(1)
	assert_int(leg.crabs).is_equal(1)


func test_a_standing_rower_does_not_row() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight())
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	SimFixtures.cast_off(leg, inputs)
	inputs[0].press_interact()
	leg.step(inputs)
	inputs[0].row = 1.0
	for tick: int in 20:
		leg.step(inputs)
	assert_int(leg.oars[0].phase).is_equal(OarSim.Phase.READY)


func test_reaching_the_finish_delivers_and_pays() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(140.0, 11.0, 2.0))
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	SimFixtures.cast_off(leg, inputs)
	_row_both(leg, inputs, 1500)
	assert_bool(leg.is_done()).is_true()
	assert_int(leg.outcome).is_equal(LegResult.Outcome.DELIVERED)
	var result: LegResult = leg.result()
	assert_int(result.delivered).is_equal(2)
	assert_int(result.cargo_pay).is_equal(CrateDefs.VALUES[0] + CrateDefs.VALUES[3])
	assert_int(result.dry_bonus).is_equal(LegScoring.DRY_BONUS)
	var tick: int = leg.tick
	leg.step(inputs)
	assert_int(leg.tick).is_equal(tick)
	assert_int(leg.events.size()).is_equal(0)


func test_a_broken_hull_sinks_and_dawdling_is_late() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight())
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	SimFixtures.cast_off(leg, inputs)
	leg.boat.hull = 0.0
	leg.step(inputs)
	assert_int(leg.outcome).is_equal(LegResult.Outcome.SUNK)
	assert_int(_count(leg.events, SimEvent.Type.SUNK)).is_equal(1)
	assert_int(leg.result().total()).is_equal(0)
	var slow: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(400.0, 11.0, 0.0))
	SimFixtures.cast_off(slow, inputs)
	for tick: int in int(float(slow.par_ticks()) * LegSim.LATE_FACTOR) + 5:
		slow.step(inputs)
	assert_int(slow.outcome).is_equal(LegResult.Outcome.LATE)


func test_low_bridge_takes_the_top_crate_and_whoever_stands() -> void:
	var river: River = SimFixtures.straight(400.0, 11.0, 2.0)
	river.bridges.append(30.0)
	var leg: LegSim = SimFixtures.leg_on_river(river, 1, [0, 0, 0])
	leg.cargo.place_on_deck(leg.cargo.crates[1], CargoSim.deck_slot(0))
	leg.cargo.place_on_deck(leg.cargo.crates[2], CargoSim.deck_slot(0))
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	SimFixtures.cast_off(leg, inputs)
	inputs[0].press_interact()
	var bonks: int = 0
	for tick: int in 400:
		leg.step(inputs)
		bonks += _count(leg.events, SimEvent.Type.BONK)
	assert_int(bonks).is_equal(1)
	assert_int(leg.cargo.aboard_count()).is_equal(2)
	assert_int(leg.crew.total_swims()).is_equal(1)


func test_waterfall_scatters_the_cargo() -> void:
	var river: River = SimFixtures.straight(400.0, 11.0, 3.0)
	river.falls.append(40.0)
	var leg: LegSim = SimFixtures.leg_on_river(river, 1, [1, 1, 1, 1])
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	SimFixtures.cast_off(leg, inputs)
	var falls: int = 0
	var lands: int = 0
	for tick: int in 500:
		leg.step(inputs)
		falls += _count(leg.events, SimEvent.Type.FALLS)
		lands += _count(leg.events, SimEvent.Type.LAND)
	assert_int(falls).is_equal(1)
	assert_int(lands).is_equal(1)
	# A straight landing shakes the cargo but breaks nothing.
	for crate: CrateState in leg.cargo.crates:
		assert_float(crate.condition).is_equal(1.0)
	# Going over sideways cracks the china.
	var sideways: LegSim = SimFixtures.leg_on_river(river, 1, [1, 1, 1, 1])
	SimFixtures.cast_off(sideways, inputs)
	var cracks: int = 0
	for tick: int in 500:
		if not sideways.boat.is_airborne() and sideways.boat.position.y < 40.0:
			sideways.boat.heading = PI * 0.5
			sideways.boat.turn_rate = 0.0
		sideways.step(inputs)
		cracks += _count(sideways.events, SimEvent.Type.CRATE_CRACK)
	assert_int(cracks).is_greater_equal(3)


func test_steer_hint_points_at_the_lane() -> void:
	var river: River = SimFixtures.straight()
	var leg: LegSim = SimFixtures.leg_on_river(river)
	leg.boat.position = Vector2(0.0, 100.0)
	assert_float(leg.steer_hint()).is_equal_approx(0.0, 0.001)
	leg.boat.position.x = -6.0
	assert_float(leg.steer_hint()).is_greater(0.3)
	leg.boat.position.x = 6.0
	assert_float(leg.steer_hint()).is_less(-0.3)
	leg.boat.position.x = 0.0
	leg.boat.heading = 0.6
	assert_float(leg.steer_hint()).is_equal(-1.0)


func test_autopilot_loads_sits_and_delivers_a_leg() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 1, 11)
	var pilot: AutoPilot = AutoPilot.new(0, 1, 0.0)
	var ticks: int = _play(voyage, [pilot])
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.RESULT)
	assert_int(voyage.last_result.loaded).is_equal(5)
	assert_int(voyage.last_result.delivered).is_greater_equal(3)
	assert_int(ticks).is_between(1500, 9000)
	assert_int(voyage.coins).is_equal(voyage.last_result.total())
	assert_int(voyage.coins).is_greater(60)


func test_autopilot_swims_back_after_a_fall() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(900.0, 11.0, 1.5))
	var pilot: AutoPilot = AutoPilot.new(0, 1, 0.0)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	for tick: int in 120:
		inputs[0] = pilot.step(leg)
		leg.step(inputs)
	assert_int(leg.phase).is_equal(LegSim.Phase.RIVER)
	var me: CrewMember = leg.crew.members[0]
	me.state = CrewMember.State.SWIMMING
	me.position = leg.boat.position + Vector2(6.0, -3.0)
	for tick: int in 400:
		inputs[0] = pilot.step(leg)
		leg.step(inputs)
	assert_int(me.state).is_equal(CrewMember.State.SEATED)


func test_voyage_is_deterministic_for_a_seed() -> void:
	var totals: Array[String] = []
	for run: int in 2:
		var voyage: VoyageSim = VoyageSim.new(1, 2, 31)
		var pilots: Array[AutoPilot] = [AutoPilot.new(0, 5, 0.2), AutoPilot.new(1, 5, 0.2)]
		_play(voyage, pilots)
		totals.append(
			(
				"%d %d %.4f %.4f %d"
				% [
					voyage.coins,
					voyage.leg.tick,
					voyage.leg.boat.position.x,
					voyage.leg.boat.hull,
					voyage.last_result.synced
				]
			)
		)
	assert_str(totals[0]).is_equal(totals[1])
	var other: VoyageSim = VoyageSim.new(1, 2, 32)
	_play(other, [AutoPilot.new(0, 5, 0.2), AutoPilot.new(1, 5, 0.2)])
	var different: String = "%d %d" % [other.coins, other.leg.tick]
	assert_bool(totals[0].begins_with(different)).is_false()


func test_voyage_walks_result_shop_next_leg_and_ends_won() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 1, 11, 2)
	assert_bool(voyage.demo_capped).is_true()
	assert_int(voyage.leg_total).is_equal(2)
	assert_str(voyage.buy("horn")).is_equal("SHOP_CLOSED")
	var pilot: AutoPilot = AutoPilot.new(0, 1, 0.0)
	_play(voyage, [pilot])
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.RESULT)
	voyage.set_ready(5)
	voyage.set_ready(-1)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.RESULT)
	voyage.set_ready(0)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.SHOP)
	var coins: int = voyage.coins
	assert_str(voyage.buy("horn")).is_equal("")
	assert_int(voyage.coins).is_equal(coins - ShopCatalog.cost("horn"))
	assert_str(voyage.buy("horn")).is_equal("SHOP_OWNED")
	assert_int(voyage.level("horn")).is_equal(1)
	voyage.set_ready(0)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.LEG)
	assert_int(voyage.leg_index).is_equal(1)
	assert_bool(voyage.leg.spec.has_horn).is_true()
	assert_bool(voyage.is_last_leg()).is_true()
	_play(voyage, [pilot])
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.ENDED)
	assert_bool(voyage.won).is_true()
	assert_int(voyage.earned).is_greater(voyage.coins)
	voyage.set_ready(0)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.ENDED)
	voyage.step(SimFixtures.inputs(1))


func test_voyage_ends_lost_when_the_boat_sinks() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 1, 11)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	while voyage.leg.phase == LegSim.Phase.DOCK:
		voyage.step(inputs)
	voyage.leg.boat.hull = 0.0
	voyage.step(inputs)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.ENDED)
	assert_bool(voyage.won).is_false()
	assert_int(voyage.last_result.outcome).is_equal(LegResult.Outcome.SUNK)


func test_crew_voyage_waits_for_everyone() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 3, 11)
	assert_int(voyage.leg.spec.seat_count).is_equal(3)
	voyage.phase = VoyageSim.Phase.RESULT
	voyage.set_ready(0)
	voyage.set_ready(0)
	voyage.set_ready(2)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.RESULT)
	voyage.set_ready(1)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.SHOP)
	assert_int(Array(voyage.ready).count(1)).is_equal(0)
	assert_int(VoyageSim.new(9, 9, 1).player_count).is_equal(BoatSpec.MAX_SEATS)
	assert_int(VoyageSim.new(9, 0, 1).river_index).is_equal(RiverDefs.count() - 1)


func test_repair_and_hull_plates_change_the_hull() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 1, 11)
	voyage.phase = VoyageSim.Phase.SHOP
	voyage.coins = 1000
	voyage.hull = 30.0
	assert_float(voyage.hull_now()).is_equal(30.0)
	assert_str(voyage.buy("repair")).is_equal("")
	assert_float(voyage.hull_now()).is_equal(80.0)
	assert_str(voyage.buy("repair")).is_equal("")
	assert_float(voyage.hull_now()).is_equal(100.0)
	assert_str(voyage.buy("repair")).is_equal("SHOP_NOT_NEEDED")
	voyage.hull = 60.0
	assert_str(voyage.buy("hull_plates")).is_equal("")
	assert_float(voyage.hull_max()).is_equal(140.0)
	assert_float(voyage.hull_now()).is_equal(100.0)
	voyage.coins = 0
	assert_str(voyage.buy("keel")).is_equal("SHOP_TOO_EXPENSIVE")
	assert_str(voyage.buy("nothing")).is_equal("SHOP_UNKNOWN")
	voyage.upgrades["keel"] = "broken"
	assert_int(voyage.level("keel")).is_equal(0)


func test_voyage_save_round_trip_resumes_in_the_shop() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 1, 11)
	_play(voyage, [AutoPilot.new(0, 1, 0.0)])
	voyage.set_ready(0)
	voyage.buy("horn")
	var text: String = JSON.stringify(voyage.to_dict())
	var parsed: Dictionary = JSON.parse_string(text)
	var back: VoyageSim = VoyageSim.from_dict(parsed)
	assert_int(back.phase).is_equal(VoyageSim.Phase.SHOP)
	assert_int(back.coins).is_equal(voyage.coins)
	assert_int(back.leg_index).is_equal(0)
	assert_int(back.level("horn")).is_equal(1)
	assert_float(back.hull_now()).is_equal_approx(voyage.hull_now(), 0.001)
	assert_int(back.earned).is_equal(voyage.earned)
	assert_int(back.last_result.total()).is_equal(voyage.last_result.total())
	back.set_ready(0)
	voyage.set_ready(0)
	assert_int(back.leg_index).is_equal(1)
	# The next leg is the same river and cargo as without the save.
	assert_array(Array(back.leg.river.center)).is_equal(Array(voyage.leg.river.center))
	assert_int(back.leg.cargo.crates.size()).is_equal(voyage.leg.cargo.crates.size())
	assert_int(back.leg.cargo.crates[2].type).is_equal(voyage.leg.cargo.crates[2].type)


func test_voyage_from_dict_rejects_unusable_data() -> void:
	assert_object(VoyageSim.from_dict({})).is_null()
	assert_object(VoyageSim.from_dict({"seed": 1})).is_null()
	assert_object(VoyageSim.from_dict({"seed": 1, "leg": 0, "river": "unknown"})).is_null()
	# Nothing to resume after the last leg, or after the demo's last leg.
	assert_object(VoyageSim.from_dict({"seed": 1, "leg": 3, "river": "mellow"})).is_null()
	assert_object(VoyageSim.from_dict({"seed": 1, "leg": 1, "river": "mellow"}, 1, 2)).is_null()
	var odd: VoyageSim = VoyageSim.from_dict(
		{
			"river": "murmur",
			"seed": 4.0,
			"leg": 1.0,
			"coins": -50,
			"hull": "x",
			"upgrades": {"keel": 99, "zz": 1}
		}
	)
	assert_int(odd.coins).is_equal(0)
	assert_int(odd.level("keel")).is_equal(9)
	assert_bool(odd.upgrades.has("zz")).is_false()
	assert_float(odd.hull_now()).is_equal(odd.hull_max())


func test_snapshot_captures_and_blends() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), 2, [0, 1, 2])
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	SimFixtures.cast_off(leg, inputs)
	var from: LegSnapshot = LegSnapshot.new()
	var events: Array[SimEvent] = [SimEvent.create(SimEvent.Type.BUMP, -1, 2.0, Vector2.ONE)]
	from.capture(leg, events, 7)
	assert_int(from.tick).is_equal(leg.tick)
	assert_int(from.phase).is_equal(LegSim.Phase.RIVER)
	assert_int(from.oar_phase.size()).is_equal(2)
	assert_int(from.player_state.size()).is_equal(2)
	assert_int(from.crate_zone.size()).is_equal(3)
	assert_int(from.aboard_count()).is_equal(3)
	assert_int(from.loaded).is_equal(3)
	assert_int(from.event_seq).is_equal(7)
	assert_int(from.events.size()).is_equal(1)
	assert_vector(from.player_world(0)).is_equal_approx(
		leg.boat.to_world(BoatSpec.seat_position(0)), Vector2(0.001, 0.001)
	)
	assert_vector(from.crate_world(1)).is_equal_approx(
		leg.boat.to_world(leg.cargo.crates[1].position), Vector2(0.001, 0.001)
	)
	inputs[0].row = 1.0
	inputs[1].row = 1.0
	for tick: int in 10:
		leg.step(inputs)
	leg.cargo.drop_in_water(leg.cargo.crates[2], leg.boat.position + Vector2(4.0, 0.0))
	var to: LegSnapshot = LegSnapshot.new()
	to.capture(leg, events, 8)
	assert_vector(to.crate_world(2)).is_equal_approx(
		leg.boat.position + Vector2(4.0, 0.0), Vector2(0.001, 0.001)
	)
	var mixed: LegSnapshot = LegSnapshot.new()
	mixed.blend(from, to, 0.5)
	assert_float(mixed.boat_position.y).is_equal_approx(
		(from.boat_position.y + to.boat_position.y) * 0.5, 0.0001
	)
	# The crate changed zone, so it jumps instead of sliding through the hull.
	assert_vector(mixed.crate_position[2]).is_equal(to.crate_position[2])
	assert_int(mixed.tick).is_equal(to.tick)
	mixed.blend(from, to, 9.0)
	assert_vector(mixed.boat_position).is_equal(to.boat_position)
	var other: LegSnapshot = LegSnapshot.new()
	mixed.blend(other, to, 0.5)
	assert_vector(mixed.boat_position).is_equal(to.boat_position)
	var copy: LegSnapshot = LegSnapshot.new()
	copy.copy_from(to)
	copy.boat_position = Vector2.ZERO
	copy.player_position[0] = Vector2(9.0, 9.0)
	assert_vector(to.player_position[0]).is_not_equal(Vector2(9.0, 9.0))
	assert_vector(copy.local_to_world(Vector2(1.0, 0.0))).is_equal_approx(
		copy.boat_right(), Vector2(0.001, 0.001)
	)
