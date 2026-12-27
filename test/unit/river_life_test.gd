extends GdUnitTestSuite
## Water in the boat, living cargo, fog, the ducks' orders, contracts and crews that
## change on the way: Bilge, CargoLife, Contract, LegSim and VoyageSim.

const NO_CARE: PackedVector2Array = []


func _leg(ids: Array[String], players: int = 1) -> LegSim:
	var types: PackedInt32Array = PackedInt32Array()
	for id: String in ids:
		types.append(CrateDefs.index_of(id))
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), players, types)
	SimFixtures.cast_off(leg, SimFixtures.inputs(players))
	return leg


func _life(leg: LegSim, seconds: float, carers: PackedVector2Array = NO_CARE) -> void:
	for tick: int in int(seconds * 30.0):
		CargoLife.step(leg.cargo, leg.boat, leg.bilge, carers, SimRng.new(tick))


func _count(leg: LegSim, type: int) -> int:
	var total: int = 0
	for event: SimEvent in leg.cargo.events + leg.events:
		total += 1 if event.type == type else 0
	return total


func test_water_makes_the_boat_heavy_and_slippery_until_it_is_bailed() -> void:
	var bilge: Bilge = Bilge.new()
	assert_bool(bilge.scoop()).is_false()
	assert_float(bilge.grip()).is_equal(1.0)
	bilge.add(0.5)
	assert_float(bilge.mass()).is_equal(Bilge.FULL_MASS * 0.5)
	assert_float(bilge.grip()).is_less(1.0)
	assert_float(bilge.damage()).is_equal(0.0)
	assert_bool(bilge.scoop()).is_true()
	assert_float(bilge.level).is_equal_approx(0.5 - Bilge.BUCKET, 0.0001)
	bilge.add(9.0)
	assert_float(bilge.level).is_equal(1.0)
	assert_float(bilge.damage()).is_greater(0.0)
	bilge.step()
	assert_float(bilge.level).is_less(1.0)


func test_a_standing_player_bails_with_the_oar_button() -> void:
	var leg: LegSim = _leg(["socks"], 2)
	leg.bilge.add(0.4)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	inputs[0].press_interact()
	leg.step(inputs)
	assert_int(leg.crew.members[0].state).is_equal(CrewMember.State.STANDING)
	inputs[0].row = 1.0
	# On the bench side of the pump, with nothing else in reach.
	leg.crew.members[0].position = Vector2(-1.0, -0.4)
	leg.cargo.crates[0].position = Vector2(0.6, 1.6)
	var buckets: int = 0
	for tick: int in 60:
		leg.step(inputs)
		buckets += _count(leg, SimEvent.Type.BAIL)
	assert_int(buckets).is_between(3, 5)
	assert_float(leg.bilge.level).is_less(0.2)


func test_a_bored_goat_hops_and_company_keeps_it_calm() -> void:
	var leg: LegSim = _leg(["goat"])
	var goat: CrateState = leg.cargo.crates[0]
	_life(leg, CargoLife.GOAT_SECONDS - 1.0)
	assert_int(_count(leg, SimEvent.Type.CRATE_HOP)).is_equal(0)
	assert_float(goat.stress).is_greater(0.8)
	_life(leg, 1.2)
	assert_int(_count(leg, SimEvent.Type.CRATE_HOP)).is_equal(1)
	assert_bool(goat.slide.length() > 0.5).is_true()
	goat.stress = 0.9
	_life(leg, 2.0, PackedVector2Array([goat.position + Vector2(0.5, 0.0)]))
	assert_float(goat.stress).is_equal(0.0)


func test_shaken_soda_blows_and_lifting_it_lets_the_gas_out() -> void:
	var leg: LegSim = _leg(["soda", "ducks"])
	var soda: CrateState = leg.cargo.crates[0]
	CargoLife.knocked(soda, 0.1)
	assert_float(soda.stress).is_equal(0.0)
	CargoLife.knocked(soda, 1.8)
	assert_float(soda.stress).is_between(0.3, 0.9)
	assert_bool(CargoLife.handled(soda)).is_true()
	assert_float(soda.stress).is_equal(0.0)
	for knock: int in 8:
		CargoLife.knocked(soda, 1.5)
	var speed: float = leg.boat.velocity.length()
	_life(leg, 0.1)
	assert_int(_count(leg, SimEvent.Type.CRATE_BLAST)).is_equal(1)
	assert_float(leg.boat.velocity.length()).is_greater(speed + 1.0)
	assert_float(soda.condition).is_equal(CrateDefs.CONDITION_FLOOR)


func test_ice_melts_into_the_boat_and_faster_in_the_river() -> void:
	var leg: LegSim = _leg(["ice"])
	var ice: CrateState = leg.cargo.crates[0]
	_life(leg, 26.0)
	assert_float(ice.condition).is_equal_approx(0.9, 0.01)
	assert_float(leg.bilge.level).is_greater(0.01)
	leg.cargo.drop_in_water(ice, leg.boat.position)
	_life(leg, 26.0)
	assert_float(ice.condition).is_equal_approx(0.5, 0.02)


func test_an_egg_wants_company_or_soup() -> void:
	var leg: LegSim = _leg(["egg"])
	var egg: CrateState = leg.cargo.crates[0]
	_life(leg, CargoLife.EGG_SECONDS + 1.0)
	assert_int(_count(leg, SimEvent.Type.CRATE_COLD)).is_equal(1)
	assert_float(egg.condition).is_equal(0.75)
	_life(leg, 3.0, PackedVector2Array([egg.position]))
	assert_float(egg.stress).is_equal(0.0)
	var warm: LegSim = _leg(["egg", "soup"])
	warm.cargo.crates[1].position = warm.cargo.crates[0].position + Vector2(0.8, 0.0)
	_life(warm, CargoLife.EGG_SECONDS + 5.0)
	assert_float(warm.cargo.crates[0].condition).is_equal(1.0)


func test_ducks_do_what_they_are_told() -> void:
	var leg: LegSim = _leg(["socks"])
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	assert_bool(leg.is_duck_at(1)).is_true()
	var start: float = leg.boat.heading
	leg.hear(0, CallDefs.Call.LEFT)
	assert_int(leg.last_call).is_equal(CallDefs.Call.LEFT)
	for tick: int in 40:
		leg.step(inputs)
	assert_float(leg.boat.heading).is_less(start - 0.02)
	leg.bilge.add(0.5)
	leg.hear(0, CallDefs.Call.BAIL)
	assert_bool(leg.is_duck_bailing(1)).is_true()
	for tick: int in 60:
		leg.step(inputs)
	assert_float(leg.bilge.level).is_less(0.4)
	leg.hear(0, CallDefs.Call.ROW)
	assert_bool(leg.is_duck_bailing(1)).is_false()
	# Chatter is no order, and nobody else gives any.
	leg.hear(0, CallDefs.Call.NICE)
	leg.hear(9, CallDefs.Call.LEFT)
	assert_int(leg.last_call).is_equal(CallDefs.Call.ROW)


func test_one_seat_sees_in_the_fog_and_it_goes_around() -> void:
	var river: River = SimFixtures.straight(400.0, 11.0, 2.0)
	river.fogs = PackedVector2Array([Vector2(40.0, 70.0), Vector2(100.0, 130.0)])
	var leg: LegSim = SimFixtures.leg_on_river(river, 2)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	SimFixtures.cast_off(leg, inputs)
	assert_int(leg.wisp_seat).is_equal(-1)
	assert_bool(leg.sees(0) and leg.sees(1)).is_true()
	var holders: Array[int] = []
	for tick: int in 3000:
		leg.step(inputs)
		if leg.wisp_seat >= 0 and (holders.is_empty() or _count(leg, SimEvent.Type.WISP) > 0):
			holders.append(leg.wisp_seat)
			assert_bool(leg.is_foggy()).is_true()
			assert_bool(leg.sees(leg.wisp_seat)).is_true()
			assert_bool(leg.sees(1 - leg.wisp_seat)).is_false()
		if holders.size() == 2 and not leg.is_foggy():
			break
	assert_int(holders.size()).is_equal(2)
	assert_int(holders[0]).is_not_equal(holders[1])


func test_the_wisp_leaves_a_player_who_drops_out() -> void:
	var river: River = SimFixtures.straight(400.0, 11.0, 2.0)
	river.fogs = PackedVector2Array([Vector2(30.0, 200.0)])
	var leg: LegSim = SimFixtures.leg_on_river(river, 2)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	SimFixtures.cast_off(leg, inputs)
	while not leg.is_foggy():
		leg.step(inputs)
	var holder: int = leg.wisp_seat
	leg.set_away(holder, true)
	leg.step(inputs)
	assert_int(leg.wisp_seat).is_equal(1 - holder)


func test_fog_gates_always_leave_a_way_through() -> void:
	for seed_value: int in 6:
		for leg: int in 4:
			var river: River = RiverGen.generate(1, leg, seed_value)
			assert_int(river.fogs.size()).is_greater(0)
			for bank: Vector2 in river.fogs:
				assert_int(river.fog_at((bank.x + bank.y) * 0.5)).is_greater_equal(0)
			for rock: Vector3 in river.rocks:
				if river.fog_at(rock.y) >= 0:
					var gap: float = absf(rock.x - river.lane_x_at(rock.y)) - rock.z
					assert_float(gap).is_greater(BoatSpec.HALF_WIDTH + 0.5)


func test_a_dropped_rower_is_replaced_at_once_and_can_come_back() -> void:
	var leg: LegSim = _leg(["china", "socks"], 2)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	assert_bool(leg.is_duck_at(1)).is_false()
	leg.set_away(1, true)
	assert_bool(leg.is_duck_at(1)).is_true()
	assert_int(leg.crew.members[1].state).is_equal(CrewMember.State.AWAY)
	assert_int(leg.crew.active_count()).is_equal(1)
	for tick: int in 30:
		leg.step(inputs)
	leg.set_away(1, false)
	assert_int(leg.crew.members[1].state).is_equal(CrewMember.State.SEATED)
	assert_bool(leg.is_duck_at(1)).is_false()


func test_whoever_drops_out_lets_go_of_the_crate() -> void:
	var leg: LegSim = _leg(["china"], 2)
	var member: CrewMember = leg.crew.members[1]
	member.state = CrewMember.State.STANDING
	leg.cargo.pick_up(leg.cargo.crates[0], 1)
	member.held = 0
	leg.set_away(1, true)
	assert_int(member.held).is_equal(-1)
	assert_int(leg.cargo.crates[0].zone).is_not_equal(CrateState.Zone.HELD)


func test_a_late_friend_gets_an_oar_in_the_middle_of_a_leg() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 1, 3)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	for tick: int in 10:
		voyage.step(inputs)
	var seats: int = voyage.leg.oars.size()
	assert_int(voyage.add_player()).is_equal(1)
	assert_int(voyage.add_player()).is_equal(2)
	assert_int(voyage.add_player()).is_equal(3)
	assert_int(voyage.add_player()).is_equal(-1)
	assert_int(voyage.player_count).is_equal(4)
	assert_int(voyage.leg.oars.size()).is_greater_equal(seats)
	inputs = SimFixtures.inputs(4)
	for tick: int in 60:
		voyage.step(inputs)
	for slot: int in 4:
		assert_int(voyage.leg.seat_owner[slot]).is_equal(slot)
	assert_int(voyage.leg.crew.members.size()).is_equal(4)


func test_nobody_waits_in_the_boatyard_for_a_lost_rower() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 3, 3)
	voyage.phase = VoyageSim.Phase.RESULT
	voyage.set_ready(0)
	voyage.set_ready(1)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.RESULT)
	voyage.set_away(2, true)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.SHOP)
	voyage.set_ready(0)
	voyage.set_ready(1)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.LEG)
	assert_bool(voyage.leg.is_duck_at(2)).is_true()


func _finished(id: String, ids: Array[String]) -> LegSim:
	var leg: LegSim = _leg(ids)
	leg.contract = id
	assert_int(leg.contract_state()).is_equal(Contract.State.OPEN)
	leg.phase = LegSim.Phase.DONE
	leg.outcome = LegResult.Outcome.DELIVERED
	return leg


func test_contracts_are_kept_or_lost_by_what_happened() -> void:
	assert_int(Contract.state("", _leg(["socks"]))).is_equal(Contract.State.NONE)
	var fragile: LegSim = _finished("fragile", ["china", "china"])
	assert_int(Contract.state("fragile", fragile)).is_equal(Contract.State.DONE)
	assert_int(Contract.pay("fragile", fragile)).is_equal(ContractDefs.reward("fragile"))
	fragile.cracks = 1
	assert_int(Contract.pay("fragile", fragile)).is_equal(0)
	var express: LegSim = _finished("express", ["socks"])
	express.river_ticks = express.par_ticks()
	assert_int(express.contract_state()).is_equal(Contract.State.FAILED)
	var full: LegSim = _finished("full_load", ["socks", "ducks"])
	assert_int(full.contract_state()).is_equal(Contract.State.DONE)
	full.cargo.crates[0].zone = CrateState.Zone.LOST
	assert_int(full.contract_state()).is_equal(Contract.State.FAILED)
	var zoo: LegSim = _finished("zoo", ["goat", "goat", "goat"])
	zoo.cargo.crates[0].zone = CrateState.Zone.LOST
	assert_int(zoo.contract_state()).is_equal(Contract.State.DONE)
	zoo.cargo.crates[1].zone = CrateState.Zone.LOST
	assert_int(zoo.contract_state()).is_equal(Contract.State.FAILED)
	var icebox: LegSim = _finished("icebox", ["ice", "ice"])
	icebox.cargo.crates[0].condition = 0.3
	assert_int(icebox.contract_state()).is_equal(Contract.State.FAILED)
	var tower: LegSim = _finished("tower", ["socks", "socks", "socks"])
	assert_int(tower.contract_state()).is_equal(Contract.State.FAILED)
	tower.cargo.crates[2].level = 2
	assert_int(tower.contract_state()).is_equal(Contract.State.DONE)
	var sunk: LegSim = _finished("dry", ["socks"])
	assert_int(sunk.contract_state()).is_equal(Contract.State.DONE)
	sunk.outcome = LegResult.Outcome.SUNK
	assert_int(sunk.contract_state()).is_equal(Contract.State.FAILED)


func test_a_contract_is_chosen_in_the_yard_and_brings_its_cargo() -> void:
	var voyage: VoyageSim = VoyageSim.new(1, 1, 3)
	assert_str(voyage.choose_contract("zoo")).is_equal("SHOP_CLOSED")
	voyage.phase = VoyageSim.Phase.SHOP
	voyage.offers = PackedStringArray(["zoo", "dry"])
	assert_str(voyage.choose_contract("tower")).is_equal("SHOP_UNKNOWN")
	assert_str(voyage.choose_contract("dry")).is_empty()
	assert_str(voyage.choose_contract("dry")).is_empty()
	assert_str(voyage.contract).is_empty()
	voyage.choose_contract("zoo")
	voyage.set_ready(0)
	assert_str(voyage.leg.contract).is_equal("zoo")
	var goats: int = 0
	for crate: CrateState in voyage.leg.cargo.crates:
		goats += 1 if crate.type == CrateDefs.index_of("goat") else 0
	assert_int(goats).is_greater_equal(3)


func test_snapshots_carry_the_new_things_over_the_wire() -> void:
	var leg: LegSim = _leg(["goat", "soda"], 2)
	leg.bilge.add(0.5)
	leg.contract = "dry"
	leg.wisp_seat = 1
	leg.cargo.crates[1].stress = 0.6
	leg.crew.members[0].state = CrewMember.State.STANDING
	leg.crew.members[0].job = Station.Job.CARGO
	leg.crew.members[0].position = leg.cargo.crates[0].position + Vector2(0.4, 0.0)
	leg.kits.golden = 2
	leg.kits.is_chance_used = true
	leg.set_away(1, true)
	var none: Array[SimEvent] = []
	var sent: LegSnapshot = LegSnapshot.new()
	sent.capture(leg, none, 0)
	var got: LegSnapshot = SnapshotCodec.decode(SnapshotCodec.encode(sent))
	assert_float(got.water).is_equal_approx(sent.water, 0.03)
	assert_int(got.contract).is_equal(Contract.State.OPEN)
	assert_int(got.wisp_seat).is_equal(1)
	assert_bool(got.sees(1)).is_true()
	assert_bool(got.sees(0)).is_false()
	assert_float(got.crate_stress[1]).is_equal_approx(0.6, 0.08)
	assert_int(got.player_job[0]).is_equal(Station.Job.CARGO)
	assert_int(got.golden).is_equal(2)
	assert_bool(got.kit_bits & 32 != 0).is_true()
	assert_int(got.player_state[1]).is_equal(CrewMember.State.AWAY)
	assert_int(got.oar_owner[1]).is_equal(-1)
