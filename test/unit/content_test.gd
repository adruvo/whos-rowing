extends GdUnitTestSuite
## Milestone 3 content: Icebell Inlet and Corkscrew Run, the racing shell and the raft, the
## add-ons, the new cargo and contracts, LegHazards and CosmeticDefs.


func _count(events: Array[SimEvent], type: int) -> int:
	var total: int = 0
	for event: SimEvent in events:
		total += 1 if event.type == type else 0
	return total


## A straight river with one floe door at y, open half of its period of 200 ticks. shut:
## the door never opens (LegSim sets the clock to its tick, so tests pick the phase).
func _floe_river(y: float = 120.0, shut: bool = false) -> River:
	var river: River = SimFixtures.straight(400.0, 9.5)
	if shut:
		river.floe_gates.append(Vector4(y, 0.0, 1.0e9, 0.75))
	else:
		river.floe_gates.append(Vector4(y, 0.0, 200.0, 0.0))
	return river


# Rivers


func test_the_two_new_rivers_bring_their_own_rule() -> void:
	var floes: int = RiverDefs.IDS.find("floes")
	var whirls: int = RiverDefs.IDS.find("whirls")
	assert_int(floes).is_equal(4)
	assert_int(whirls).is_equal(5)
	for leg: int in 4:
		var ice: River = RiverGen.generate(floes, leg, 11)
		var swirl: River = RiverGen.generate(whirls, leg, 11)
		assert_int(ice.floe_gates.size()).is_greater(0)
		assert_int(swirl.whirls.size()).is_greater(0)
		for gate: Vector4 in ice.floe_gates:
			assert_float(gate.x).is_between(0.0, ice.length)
			assert_float(absf(gate.y)).is_less(ice.half_width_at(gate.x))
		for whirl: Vector4 in swirl.whirls:
			assert_float(absf(whirl.x - swirl.center_at(whirl.y))).is_less(
				swirl.half_width_at(whirl.y)
			)
	var again: River = RiverGen.generate(floes, 2, 11)
	assert_bool(again.floe_gates == RiverGen.generate(floes, 2, 11).floe_gates).is_true()
	assert_int(RiverGen.generate(0, 0, 11).floe_gates.size()).is_equal(0)


func test_a_floe_door_shuts_and_opens_again() -> void:
	var river: River = _floe_river()
	var open: int = 0
	var shut: int = 0
	for tick: int in 200:
		if river.floe_open(0, float(tick)):
			open += 1
		else:
			shut += 1
	assert_int(open).is_greater(40)
	assert_int(shut).is_greater(40)
	river.clock = 50.0
	assert_float(river.floe_gap(0, 50.0)).is_equal(River.FLOE_GAP)
	var floes: PackedVector3Array = river.floes_near(120.0, 1.0)
	assert_int(floes.size()).is_greater(3)
	for floe: Vector3 in floes:
		assert_float(absf(floe.x)).is_greater_equal(River.FLOE_GAP + River.FLOE_RADIUS - 0.01)
		assert_float(absf(floe.x)).is_less(9.5 + River.FLOE_RADIUS)
	assert_int(river.floes_near(10.0, 4.0).size()).is_equal(0)
	assert_int(river.next_floe_gate(0.0)).is_equal(0)
	assert_int(river.next_floe_gate(121.0)).is_equal(1)
	# A shut door fills the river from bank to bank.
	assert_bool(BoatCourse.is_blocked(river, Vector2(0.0, 120.0), 100.0)).is_true()
	assert_bool(BoatCourse.is_blocked(river, Vector2(0.0, 120.0), 0.0)).is_false()


func test_a_whirlpool_turns_the_water_and_the_boat() -> void:
	var river: River = SimFixtures.straight()
	river.whirls.append(Vector4(0.0, 100.0, 5.0, 1.0))
	assert_float(river.swirl_at(Vector2(0.0, 100.0))).is_equal_approx(River.WHIRL_TURN, 0.001)
	assert_float(river.swirl_at(Vector2(0.0, 200.0))).is_equal(0.0)
	assert_int(river.whirl_at(Vector2(1.0, 101.0))).is_equal(0)
	assert_int(river.whirl_at(Vector2(9.0, 101.0))).is_equal(-1)
	var flow: Vector2 = river.water_velocity(Vector2(2.5, 100.0))
	assert_float(flow.length()).is_greater(0.5)
	var leg: LegSim = SimFixtures.leg_on_river(river)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	SimFixtures.cast_off(leg, inputs)
	leg.boat.position = Vector2(0.0, 100.0)
	leg.boat.velocity = Vector2.ZERO
	for tick: int in 30:
		leg.step(inputs)
	assert_float(leg.boat.turn_rate).is_greater(0.2)
	assert_str(GameHints.hazard_key(river, _snapshot_of(leg))).is_equal("HINT_WHIRL")


func _snapshot_of(leg: LegSim) -> LegSnapshot:
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.capture(leg, [], 0)
	return snapshot


func test_the_crew_waits_for_a_shut_floe_door() -> void:
	var river: River = _floe_river(60.0)
	var leg: LegSim = SimFixtures.leg_on_river(river, 2)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	SimFixtures.cast_off(leg, inputs)
	leg.boat.position = Vector2(0.0, 60.0 - BoatSpec.HALF_LENGTH - 12.0)
	leg.boat.velocity = Vector2(0.0, 4.0)
	# Three seconds away: at 60 the door is shut on arrival, at 116 it is open the whole way.
	river.clock = 60.0
	assert_bool(leg.floe_wait()).is_true()
	# For somebody alone the ice gives way: rowing on is quicker.
	leg.crew.members[1].state = CrewMember.State.AWAY
	assert_bool(leg.floe_wait()).is_false()
	leg.crew.members[1].state = CrewMember.State.SEATED
	river.clock = 116.0
	assert_bool(LegHazards.floe_wait(leg)).is_false()
	leg.boat.position.y = 0.0
	river.clock = 100.0
	assert_bool(leg.floe_wait()).is_false()
	assert_str(GameHints.hazard_key(river, _snapshot_of(leg))).is_equal("")


func test_hitting_a_floe_counts_once_and_the_icebreaker_cuts_through() -> void:
	var river: River = _floe_river(30.0, true)
	for breaker: int in 2:
		var spec: BoatSpec = BoatSpec.from_upgrades({"icebreaker": breaker}, 1)
		var leg: LegSim = LegSim.new(river, spec, 1, [0], SimRng.new(1))
		var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
		leg.cargo.place_on_deck(leg.cargo.crates[0], CargoSim.deck_slot(0))
		leg.crew.seat_all(leg.cargo)
		SimFixtures.cast_off(leg, inputs)
		leg.boat.position = Vector2(-5.5, 30.0 - BoatSpec.HALF_LENGTH - 0.5)
		leg.boat.velocity = Vector2(0.0, 3.0)
		var hull: float = leg.boat.hull
		assert_int(leg.phase).is_equal(LegSim.Phase.RIVER)
		var floes: int = 0
		for tick: int in 40:
			leg.step(inputs)
			floes += _count(leg.events, SimEvent.Type.FLOE)
		if breaker == 0:
			assert_int(leg.floe_hits).is_equal(floes)
			assert_int(floes).is_between(1, 3)
			assert_float(leg.boat.hull).is_less(hull)
		else:
			assert_float(leg.boat.hull).is_equal(hull)


## A door that closed on a boat used to shove it 4.6 m up the river in a quarter of a second:
## every floe pushed at every part of the hull. The guests could not even show that.
func test_a_door_that_shuts_on_a_boat_pushes_it_out_gently() -> void:
	var spec: BoatSpec = BoatSpec.from_upgrades({}, 1)
	var none: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var fastest: float = 0.0
	for turned: int in 6:
		for place: int in 7:
			var river: River = _floe_river(60.0)
			var boat: BoatSim = BoatSim.new()
			boat.position = Vector2(1.0, 57.0 + float(place))
			boat.heading = float(turned) * PI / 6.0
			for tick: int in 200:
				river.clock = 60.0 + float(tick)
				var from: Vector2 = boat.position
				boat.step(river, spec, none, none, 0.0)
				fastest = maxf(fastest, from.distance_to(boat.position) / BoatSim.DT)
	assert_float(fastest).is_less(9.0)


# Boats


func test_the_two_new_hulls_row_differently() -> void:
	var shell: int = HullDefs.index_of("shell")
	var raft: int = HullDefs.index_of("raft")
	assert_int(HullDefs.count()).is_equal(5)
	assert_float(BoatSpec.from_upgrades({}, 1, shell).roll_kick).is_greater(0.0)
	assert_float(BoatSpec.from_upgrades({}, 1, 0).roll_kick).is_equal(0.0)
	var plain: BoatSpec = BoatSpec.from_upgrades({}, 1, 0)
	var logs: BoatSpec = BoatSpec.from_upgrades({}, 1, raft)
	assert_float(logs.drag_sideways).is_less(plain.drag_sideways)
	assert_float(logs.rail_speed).is_less(plain.rail_speed)
	assert_bool(HullDefs.is_unlocked("shell", {"synced_strokes": 300}, true)).is_true()
	assert_bool(HullDefs.is_unlocked("raft", {"swims": 14}, true)).is_false()


func test_unanswered_strokes_rock_the_shell_and_answered_ones_steady_it() -> void:
	var spec: BoatSpec = BoatSpec.from_upgrades({}, 2, HullDefs.index_of("shell"))
	var leg: LegSim = LegSim.new(SimFixtures.straight(), spec, 2, [0], SimRng.new(1))
	leg.oars[0].depth = 1.0
	LegHazards.rock(leg, 0, false)
	var once: float = leg.boat.roll
	assert_float(absf(once)).is_equal_approx(spec.roll_kick, 0.001)
	LegHazards.rock(leg, 0, true)
	assert_float(absf(leg.boat.roll)).is_less(absf(once))
	var dinghy: LegSim = LegSim.new(
		SimFixtures.straight(), BoatSpec.from_upgrades({}, 2), 2, [0], SimRng.new(1)
	)
	LegHazards.rock(dinghy, 0, false)
	assert_float(dinghy.boat.roll).is_equal(0.0)


func test_a_tipped_shell_throws_whoever_stands_and_the_top_crates_overboard() -> void:
	var spec: BoatSpec = BoatSpec.from_upgrades({}, 1, HullDefs.index_of("shell"))
	var leg: LegSim = LegSim.new(SimFixtures.straight(), spec, 1, [0, 3, 1], SimRng.new(1))
	leg.cargo.place_on_deck(leg.cargo.crates[0], Vector2(0.0, 1.0))
	leg.cargo.place_on_deck(leg.cargo.crates[1], Vector2(0.0, 1.0))
	leg.cargo.place_on_deck(leg.cargo.crates[2], Vector2(0.0, -1.5))
	var member: CrewMember = leg.crew.members[0]
	member.state = CrewMember.State.STANDING
	leg.boat.roll = 1.1
	LegHazards.after_boat(leg)
	assert_int(leg.tips).is_equal(1)
	assert_int(member.state).is_equal(CrewMember.State.SWIMMING)
	assert_int(leg.cargo.count_in(CrateState.Zone.WATER)).is_equal(1)
	assert_float(leg.boat.roll).is_equal_approx(LegHazards.TIP_SETTLE, 0.001)
	assert_float(leg.bilge.level).is_greater(0.0)
	assert_int(_count(leg.events, SimEvent.Type.TIP)).is_equal(1)
	assert_int(Loose.number(leg.tally(), "tips")).is_equal(1)


# Add-ons


func test_every_add_on_switches_on_its_rule() -> void:
	var levels: Dictionary = {}
	for id: String in ["pump", "perch", "bumpers", "tiller", "boathook", "drum"]:
		levels[id] = 1
	levels["ladder"] = 1
	levels["icebreaker"] = 1
	var spec: BoatSpec = BoatSpec.from_upgrades(levels, 1)
	for flag: bool in [
		spec.has_pump,
		spec.has_perch,
		spec.has_bumpers,
		spec.has_tiller,
		spec.has_hook,
		spec.has_drum,
		spec.has_ladder,
		spec.has_icebreaker,
	]:
		assert_bool(flag).is_true()
	var bare: BoatSpec = BoatSpec.from_upgrades({}, 1)
	assert_bool(bare.has_pump or bare.has_tiller or bare.has_ladder).is_false()
	var leg: LegSim = LegSim.new(SimFixtures.straight(), spec, 1, [0], SimRng.new(1))
	assert_bool(leg.crew.has_ladder).is_true()
	assert_bool(leg.crew.has_hook).is_true()
	assert_int(ShopCatalog.count()).is_equal(18)


func test_the_pump_empties_the_boat_slowly() -> void:
	var spec: BoatSpec = BoatSpec.from_upgrades({"pump": 1}, 1)
	var leg: LegSim = LegSim.new(SimFixtures.straight(), spec, 1, [0], SimRng.new(1))
	leg.bilge.level = 0.5
	for tick: int in LegSim.TICKS_PER_SECOND * 2:
		LegHazards.after_boat(leg)
	assert_float(leg.bilge.level).is_equal_approx(0.5 - LegHazards.PUMP_PER_SECOND * 2.0, 0.002)


func test_the_tiller_steers_only_for_somebody_standing_at_the_stern() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight())
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	var member: CrewMember = leg.crew.members[0]
	member.state = CrewMember.State.STANDING
	member.position = Vector2(0.0, -CrewSim.DECK_Y + 0.5)
	inputs[0].back = 1.0
	inputs[0].move = Vector2(1.0, 0.0)
	assert_float(leg.crew.helm(inputs)).is_equal(1.0)
	inputs[0].back = 0.0
	assert_float(leg.crew.helm(inputs)).is_equal(0.0)
	inputs[0].back = 1.0
	member.position = Vector2(0.0, 0.0)
	assert_float(leg.crew.helm(inputs)).is_equal(0.0)


func test_the_perch_lets_whoever_stands_at_the_bow_see() -> void:
	var spec: BoatSpec = BoatSpec.from_upgrades({"perch": 1}, 1)
	var leg: LegSim = LegSim.new(SimFixtures.straight(), spec, 1, [0], SimRng.new(1))
	var member: CrewMember = leg.crew.members[0]
	member.state = CrewMember.State.STANDING
	member.position = Vector2(0.0, CrewSim.DECK_Y - 0.4)
	assert_bool(leg.perched(0)).is_true()
	assert_bool(leg.perched(5)).is_false()
	member.position = Vector2.ZERO
	assert_bool(leg.perched(0)).is_false()
	member.position = Vector2(0.0, CrewSim.DECK_Y - 0.4)
	leg.spec = BoatSpec.from_upgrades({}, 1)
	assert_bool(leg.perched(0)).is_false()


func test_the_yard_offers_the_perch_only_for_fog_and_the_icebreaker_only_for_ice() -> void:
	var murmur: int = RiverDefs.IDS.find("murmur")
	var floes: int = RiverDefs.IDS.find("floes")
	assert_bool(ShopCatalog.suits("perch", murmur)).is_true()
	assert_bool(ShopCatalog.suits("perch", 0)).is_false()
	assert_bool(ShopCatalog.suits("icebreaker", floes)).is_true()
	assert_bool(ShopCatalog.suits("icebreaker", murmur)).is_false()
	assert_bool(ShopCatalog.suits("pump", 0)).is_true()
	assert_bool(ShopCatalog.suits("perch", -1)).is_true()
	assert_bool(Array(ShopCatalog.picks({}, 9999, 0.0, 0)).has("perch")).is_false()


func test_the_drum_beats_and_the_crew_waits_at_a_shut_door() -> void:
	var duck: RowBot = RowBot.new(1)
	duck.drum = true
	var strokes: int = 0
	for tick: int in RowBot.DRUM_BEAT * 3:
		duck.drum_tick = tick
		var pull: float = duck.decide(
			false, false, 0.0, SimRng.new(1), tick % RowBot.DRUM_BEAT == 0
		)
		strokes += 1 if pull > 0.0 and tick % RowBot.DRUM_BEAT == 0 else 0
	assert_int(strokes).is_equal(3)
	var river: River = _floe_river(70.0, true)
	var leg: LegSim = SimFixtures.leg_on_river(river, 2, [0])
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	SimFixtures.cast_off(leg, inputs)
	var pilots: Array[AutoPilot] = [AutoPilot.new(0, 3), AutoPilot.new(1, 3)]
	for tick: int in 1200:
		for slot: int in 2:
			inputs[slot] = pilots[slot].step(leg)
		leg.step(inputs)
	# The door never opens: the crew rows up to it and keeps the boat in front of it.
	assert_float(leg.boat.position.y).is_between(70.0 - LegHazards.FLOE_LOOK - 6.0, 70.0)
	assert_int(leg.floe_hits).is_equal(0)


# Cargo


func test_fish_gasp_in_a_dry_boat_and_flour_soaks_in_a_wet_one() -> void:
	var fish: int = CrateDefs.index_of("fish")
	var flour: int = CrateDefs.index_of("flour")
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), 1, [fish, flour])
	var rng: SimRng = SimRng.new(1)
	var none: PackedVector2Array = PackedVector2Array()
	for tick: int in roundi(CargoLife.FISH_SECONDS * 30.0) + 2:
		CargoLife.step(leg.cargo, leg.boat, leg.bilge, none, rng)
	assert_float(leg.cargo.crates[0].condition).is_less(1.0)
	assert_float(leg.cargo.crates[1].condition).is_equal(1.0)
	assert_int(_count(leg.cargo.events, SimEvent.Type.CRATE_GASP)).is_equal(1)
	leg.cargo.events.clear()
	leg.cargo.crates[0].condition = 1.0
	leg.bilge.level = 0.6
	for tick: int in 90:
		CargoLife.step(leg.cargo, leg.boat, leg.bilge, none, rng)
	assert_float(leg.cargo.crates[0].condition).is_equal(1.0)
	assert_float(leg.cargo.crates[1].condition).is_less(1.0)
	assert_int(_count(leg.cargo.events, SimEvent.Type.CRATE_SOGGY)).is_greater(0)


func test_the_parrot_repeats_the_last_call_unless_somebody_minds_it() -> void:
	var parrot: int = CrateDefs.index_of("parrot")
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), 1, [parrot])
	var rng: SimRng = SimRng.new(1)
	var heard: int = -1
	var minded: PackedVector2Array = [leg.cargo.crates[0].position]
	for tick: int in roundi(CargoLife.PARROT_SECONDS * 30.0) + 2:
		heard = maxi(heard, CargoLife.step(leg.cargo, leg.boat, leg.bilge, minded, rng, 2))
	assert_int(heard).is_equal(-1)
	var alone: PackedVector2Array = PackedVector2Array()
	for tick: int in roundi(CargoLife.PARROT_SECONDS * 30.0) + 2:
		heard = maxi(heard, CargoLife.step(leg.cargo, leg.boat, leg.bilge, alone, rng, 2))
	assert_int(heard).is_equal(2)
	assert_int(_count(leg.cargo.events, SimEvent.Type.PARROT)).is_equal(1)


func test_hens_flap_in_a_spinning_boat_and_honey_holds_its_neighbours() -> void:
	var hens: int = CrateDefs.index_of("hens")
	var honey: int = CrateDefs.index_of("honey")
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), 1, [hens, honey, 0])
	var rng: SimRng = SimRng.new(1)
	leg.boat.turn_rate = 1.5
	for tick: int in 60:
		CargoLife.step(leg.cargo, leg.boat, leg.bilge, PackedVector2Array(), rng)
	assert_int(_count(leg.cargo.events, SimEvent.Type.CRATE_FLAP)).is_greater(0)
	var ducks: CrateState = leg.cargo.crates[2]
	ducks.position = leg.cargo.crates[1].position + Vector2(0.6, 0.0)
	assert_float(CargoLife.stickiness(leg.cargo, ducks)).is_equal(CargoLife.HONEY_GRIP)
	ducks.position = leg.cargo.crates[1].position + Vector2(3.0, 0.0)
	assert_float(CargoLife.stickiness(leg.cargo, ducks)).is_equal(1.0)
	assert_float(CargoLife.stickiness(leg.cargo, leg.cargo.crates[1])).is_equal(1.0)


# Contracts


func test_new_contracts_are_lost_and_met_by_what_the_crew_did() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight())
	leg.phase = LegSim.Phase.RIVER
	for id: String in ["forward_only", "clean_blades", "lookout", "floe_free"]:
		assert_int(Contract.state(id, leg)).is_equal(Contract.State.OPEN)
	leg.back_strokes = 1
	leg.crabs = 1
	leg.lookout_kept = false
	leg.floe_hits = 1
	for id: String in ["forward_only", "clean_blades", "lookout", "floe_free"]:
		assert_int(Contract.state(id, leg)).is_equal(Contract.State.FAILED)
	var done: LegSim = SimFixtures.leg_on_river(SimFixtures.straight())
	done.phase = LegSim.Phase.DONE
	done.outcome = LegResult.Outcome.DELIVERED
	assert_int(Contract.state("pirouette", done)).is_equal(Contract.State.FAILED)
	done.spun = -TAU - 0.1
	assert_int(Contract.state("pirouette", done)).is_equal(Contract.State.DONE)
	assert_int(Contract.state("wet_feet", done)).is_equal(Contract.State.FAILED)
	done.bilge.level = Contract.WET_FEET
	assert_int(Contract.state("wet_feet", done)).is_equal(Contract.State.DONE)
	assert_int(Contract.state("stern_first", done)).is_equal(Contract.State.FAILED)
	done.stern_seen = true
	assert_int(Contract.state("stern_first", done)).is_equal(Contract.State.DONE)
	assert_bool(ContractDefs.fits("floe_free", 0, 1)).is_false()
	assert_bool(ContractDefs.fits("floe_free", RiverDefs.IDS.find("floes"), 1)).is_true()


func test_stern_first_counts_backwards_anywhere_on_the_last_stretch() -> void:
	var river: River = SimFixtures.straight(200.0)
	var leg: LegSim = SimFixtures.leg_on_river(river)
	leg.boat.heading = PI
	leg.boat.position = Vector2(0.0, 100.0)
	LegHazards.watch_contracts(leg)
	assert_bool(leg.stern_seen).is_false()
	leg.boat.position = Vector2(0.0, river.finish_y() - LegHazards.STERN_STRETCH + 1.0)
	LegHazards.watch_contracts(leg)
	assert_bool(leg.stern_seen).is_true()


# Net and save


func test_the_roll_of_the_shell_crosses_the_wire_and_is_clamped() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight())
	leg.boat.roll = -0.42
	var snapshot: LegSnapshot = _snapshot_of(leg)
	var back: LegSnapshot = SnapshotCodec.decode(SnapshotCodec.encode(snapshot))
	assert_float(back.roll).is_equal_approx(-0.42, 0.011)
	snapshot.roll = 9.0
	back = SnapshotCodec.decode(SnapshotCodec.encode(snapshot))
	assert_float(back.roll).is_equal_approx(1.27, 0.001)
	assert_int(NetWire.PROTOCOL).is_greater_equal(5)


func test_the_guest_sees_the_paint_and_the_pennant() -> void:
	var voyage: VoyageSim = VoyageSim.new(1, 2, 5)
	var state: Dictionary = VoyageState.build(voyage, [], [], "frost", "duck")
	assert_str(VoyageState.text(state, "paint")).is_equal("frost")
	assert_str(VoyageState.text(state, "pennant")).is_equal("duck")
	var plain: Dictionary = VoyageState.build(voyage, [], [])
	assert_str(VoyageState.text(plain, "paint")).is_equal("classic")
	var data: Dictionary = {}
	SaveProfile.set_paint(data, "mint")
	SaveProfile.set_pennant(data, "nonsense")
	assert_str(SaveProfile.paint(data)).is_equal("mint")
	assert_str(SaveProfile.pennant(data)).is_equal("none")


# Cosmetics


func test_forty_cosmetics_are_earned_by_play() -> void:
	assert_int(CosmeticDefs.total()).is_equal(43)
	assert_int(CosmeticDefs.count(CosmeticDefs.Kind.HAT)).is_equal(HatDefs.count())
	var fresh: Dictionary = {}
	var paints: PackedStringArray = CosmeticDefs.unlocked(CosmeticDefs.Kind.PAINT, fresh, true)
	assert_array(Array(paints)).contains(["classic"])
	assert_array(Array(CosmeticDefs.unlocked(CosmeticDefs.Kind.PENNANT, fresh, true))).is_equal(
		["none"]
	)
	assert_str(CosmeticDefs.name_key(CosmeticDefs.Kind.PAINT, "mint")).is_equal("PAINT_MINT")
	assert_str(CosmeticDefs.name_key(CosmeticDefs.Kind.PENNANT, "duck")).is_equal("PENNANT_DUCK")
	assert_str(CosmeticDefs.paint_or_default("gold")).is_equal("classic")
	var own: PackedColorArray = CosmeticDefs.paint_colors("classic", Color.RED, Color.BLUE)
	assert_array(Array(own)).is_equal([Color.RED, Color.BLUE])
	assert_bool(CosmeticDefs.paint_colors("mint", Color.RED, Color.BLUE)[0] != Color.RED).is_true()
	var later: Dictionary = {"voyages_won": 2}
	var news: Array[Dictionary] = CosmeticDefs.fresh(fresh, later, true)
	var found: bool = false
	for item: Dictionary in news:
		found = found or item["id"] == "stripes"
	assert_bool(found).is_true()
	var goal: Dictionary = CosmeticDefs.next_goal({"voyages_won": 1}, true)
	assert_bool(goal.has("kind") and goal.has("now")).is_true()
	for kind: int in [CosmeticDefs.Kind.PAINT, CosmeticDefs.Kind.PENNANT]:
		var only: Dictionary = CosmeticDefs.next_goal({"voyages_won": 1}, true, kind)
		assert_int(Loose.number(only, "kind")).is_equal(kind)
	var look: Dictionary = VoyageChoice.closest_look({"voyages_won": 1}, true)
	assert_bool(Loose.number(look, "kind") != CosmeticDefs.Kind.HAT).is_true()
	assert_bool(VoyageChoice.closest_look({}, false).is_empty()).is_true()


func test_every_paint_draws_a_pattern_on_the_hull() -> void:
	assert_int(CosmeticDefs.PAINT_PATTERNS.size()).is_equal(CosmeticDefs.PAINTS.size())
	assert_str(CosmeticDefs.paint_pattern("classic")).is_equal("plain")
	assert_str(CosmeticDefs.paint_pattern("storm")).is_equal("zigzag")
	assert_str(CosmeticDefs.paint_pattern("nonsense")).is_equal("plain")
	for paint: String in CosmeticDefs.PAINTS:
		var pattern: String = CosmeticDefs.paint_pattern(paint)
		assert_bool(BoatLivery.PATTERNS.has(pattern)).override_failure_message(pattern).is_true()


func test_the_demo_never_points_at_a_full_game_cosmetic() -> void:
	var stats: Dictionary = {}
	for kind: int in CosmeticDefs.Kind.size():
		var which: CosmeticDefs.Kind = kind as CosmeticDefs.Kind
		var list: PackedStringArray = CosmeticDefs.ids(which)
		for index: int in list.size():
			stats[CosmeticDefs.stat_of(which, index)] = 0
	for step: int in 30:
		var goal: Dictionary = CosmeticDefs.next_goal(stats, false)
		if goal.is_empty():
			break
		var kind: CosmeticDefs.Kind = goal["kind"]
		var id: String = goal["id"]
		assert_bool(CosmeticDefs.needs_full_game(kind, id)).is_false()
		stats[goal["stat"]] = goal["goal"]


func test_a_duck_takes_the_free_tiller_and_steers_to_the_lane() -> void:
	var spec: BoatSpec = BoatSpec.from_upgrades({"tiller": 1}, 1)
	var leg: LegSim = LegSim.new(SimFixtures.straight(), spec, 1, [0, 3], SimRng.new(1))
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	leg.boat.position.x = 3.0
	var hint: float = leg.steer_hint()
	assert_float(absf(hint)).is_greater(0.0)
	var helm: float = LegHazards.helm(leg, inputs)
	assert_float(helm).is_equal_approx(clampf(hint, -1.0, 1.0) * LegHazards.DUCK_TILLER, 0.001)
	# A person at the stern has the tiller; the duck lets go.
	var member: CrewMember = leg.crew.members[0]
	member.state = CrewMember.State.STANDING
	member.position = Vector2(0.0, -CrewSim.DECK_Y + 0.5)
	assert_float(LegHazards.helm(leg, inputs)).is_equal(0.0)
	leg.spec = BoatSpec.from_upgrades({}, 1)
	member.position = Vector2.ZERO
	assert_float(LegHazards.helm(leg, inputs)).is_equal(0.0)


func test_a_duck_in_the_perch_knows_the_way_through_fog() -> void:
	var plain: LegSim = SimFixtures.leg_on_river(SimFixtures.straight())
	assert_bool(LegHazards.ducks_see(plain, false)).is_false()
	assert_bool(LegHazards.ducks_see(plain, true)).is_true()
	var spec: BoatSpec = BoatSpec.from_upgrades({"perch": 1}, 1)
	var leg: LegSim = LegSim.new(SimFixtures.straight(), spec, 1, [0, 3], SimRng.new(1))
	assert_bool(LegHazards.ducks_see(leg, false)).is_true()
	assert_bool(leg.sees_any_duck()).is_true()


## With a drum aboard the pilots start their strokes on the drum beat only, all together.
func test_pilots_row_to_the_drum() -> void:
	var spec: BoatSpec = BoatSpec.from_upgrades({"drum": 1}, 2)
	var leg: LegSim = LegSim.new(SimFixtures.straight(), spec, 2, [0, 0], SimRng.new(1))
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	SimFixtures.cast_off(leg, inputs)
	var pilots: Array[AutoPilot] = [AutoPilot.new(0, 3), AutoPilot.new(1, 9)]
	var was: Array[bool] = [false, false]
	var starts: int = 0
	for tick: int in RowBot.DRUM_BEAT * 8:
		for slot: int in 2:
			inputs[slot] = pilots[slot].step(leg)
			var rowing: bool = inputs[slot].row > 0.0
			if rowing and not was[slot]:
				starts += 1
				# The pilot picks the stroke on the beat, the blade goes in on the next tick.
				assert_int(leg.tick % RowBot.DRUM_BEAT).is_equal(1)
			was[slot] = rowing
		leg.step(inputs)
	assert_int(starts).is_greater(4)


## The doors of a stretch open one after the other: a boat at the wave speed meets every door
## at the same moment of its beat.
func test_floe_doors_open_as_a_green_wave() -> void:
	var river: River = RiverGen.generate(RiverDefs.index_of("floes"), 3, 21)
	var first: Vector4 = river.floe_gates[0]
	var second: Vector4 = river.floe_gates[1]
	assert_float(second.z).is_equal(first.z)
	var travel: float = (
		(second.x - first.x) / RiverGen.FLOE_WAVE_SPEED * float(LegSim.TICKS_PER_SECOND)
	)
	for start: float in [0.0, 90.0, 200.0]:
		var at_first: float = river.floe_gap(0, start)
		assert_float(river.floe_gap(1, start + travel)).is_equal_approx(at_first, 0.01)


func test_the_water_draws_toward_the_door_ahead() -> void:
	var river: River = _floe_river(120.0)
	var left: Vector2 = river.water_velocity(Vector2(-4.0, 110.0))
	var right: Vector2 = river.water_velocity(Vector2(4.0, 110.0))
	assert_float(left.x).is_greater(0.1)
	assert_float(right.x).is_less(-0.1)
	assert_float(river.water_velocity(Vector2(-4.0, 125.0)).x).is_equal_approx(0.0, 0.001)
	assert_float(river.water_velocity(Vector2(-4.0, 60.0)).x).is_equal_approx(0.0, 0.001)


func test_every_pennant_has_its_two_colors() -> void:
	assert_int(BoatModel.PENNANT_PAINTS.size()).is_equal(CosmeticDefs.PENNANTS.size() * 2)
