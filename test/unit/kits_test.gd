extends GdUnitTestSuite
## The six kits: KitDefs, KitRules and what they are worth to an old voyage.


func _leg(kits: Dictionary, players: int = 2, types: PackedInt32Array = [0, 3]) -> LegSim:
	var spec: BoatSpec = BoatSpec.from_upgrades(kits, players)
	var river: River = SimFixtures.straight(600.0, 24.0)
	var leg: LegSim = LegSim.new(river, spec, players, types, SimRng.new(1))
	for index: int in types.size():
		leg.cargo.place_on_deck(leg.cargo.crates[index], CargoSim.deck_slot(index))
	leg.crew.seat_all(leg.cargo)
	return leg


func _on_river(leg: LegSim) -> LegSim:
	SimFixtures.cast_off(leg, SimFixtures.inputs(leg.crew.members.size()))
	return leg


func _beats(leg: LegSim, beat: KitRules.Beat) -> int:
	var found: int = 0
	for event: SimEvent in leg.events:
		found += 1 if event.type == SimEvent.Type.KIT and roundi(event.value) == beat else 0
	return found


func test_the_tables_line_up() -> void:
	assert_int(KitDefs.PARTS.size()).is_equal(KitDefs.count())
	assert_int(KitDefs.Kit.size()).is_equal(KitDefs.count())
	assert_int(KitDefs.COSTS.size()).is_equal(KitDefs.STEPS)
	assert_int(KitDefs.OLD_COSTS.size()).is_equal(KitDefs.PART_IDS.size())
	assert_int(KitDefs.OLD_KITS.size()).is_equal(KitDefs.PART_IDS.size())
	for parts: Array in KitDefs.PARTS:
		assert_int(parts.size()).is_equal(KitDefs.STEPS)
		for step: Array in parts:
			for part: String in step:
				assert_bool(KitDefs.PART_IDS.has(part)).override_failure_message(part).is_true()


func test_a_voyage_has_two_different_kits() -> void:
	assert_array(Array(KitDefs.pair([]))).is_equal(Array(KitDefs.FIRST))
	assert_array(Array(KitDefs.pair(["circus", "circus"]))).is_equal(["circus", "tinker"])
	assert_array(Array(KitDefs.pair(["nothing", "racer", "fisher"]))).is_equal(["racer", "fisher"])
	var voyage: VoyageSim = VoyageSim.create(0, 2, 5, 0, 0, 1, -1, true, ["racer", "circus"])
	assert_array(Array(KitDefs.packed(voyage.upgrades))).is_equal(["racer", "circus"])
	assert_bool(voyage.leg.spec.has_drum).is_true()
	# The daily river brings its own, the same for everybody.
	var seen: Dictionary[String, bool] = {}
	for day: int in range(20500, 20560):
		var kits: PackedStringArray = KitDefs.of_day(day)
		assert_array(Array(KitDefs.pair(kits))).is_equal(Array(kits))
		seen[",".join(kits)] = true
	assert_int(seen.size()).is_greater(9)


func test_an_old_voyage_keeps_its_worth() -> void:
	var old: Dictionary = {"pump": 1, "hull_plates": 2, "perch": 1, "horn": 1, "spare_oar": 1}
	var worth: Dictionary = KitDefs.from_old(old)
	var upgrades: Dictionary = worth["upgrades"]
	assert_int(KitDefs.step_of(upgrades, "tinker")).is_equal(2)
	assert_int(Loose.number(upgrades, "spare_oar")).is_equal(1)
	assert_int(KitDefs.packed(upgrades).size()).is_equal(KitDefs.PACKED)
	# Everything that was paid is there: in steps or in coins.
	var total: int = Loose.number(worth, "coins")
	for id: String in KitDefs.packed(upgrades):
		for step: int in KitDefs.step_of(upgrades, id):
			total += KitDefs.cost(step + 1)
	var paid: int = 0
	for index: int in KitDefs.PART_IDS.size():
		if KitDefs.PART_IDS[index] != "spare_oar":
			paid += KitDefs.OLD_COSTS[index] * Loose.number(old, KitDefs.PART_IDS[index])
	assert_int(total).is_equal(paid)
	var saved: Dictionary = {"seed": 4, "leg": 1, "river": "mellow", "coins": 10, "upgrades": old}
	var voyage: VoyageSim = VoyageSim.from_dict(saved)
	assert_int(voyage.level("tinker")).is_equal(2)
	assert_int(voyage.coins).is_equal(10 + Loose.number(worth, "coins"))
	# Saved again it is a new one and nothing is counted twice.
	var again: VoyageSim = VoyageSim.from_dict(voyage.to_dict())
	assert_int(again.coins).is_equal(voyage.coins)
	assert_dict(again.upgrades).is_equal(voyage.upgrades)
	# An icebreaker of old is a part, not a kit that was packed.
	var ice: Dictionary = KitDefs.from_old({"icebreaker": 1})["upgrades"]
	assert_int(KitDefs.packed(ice).size()).is_equal(KitDefs.PACKED)


func test_racer_makes_one_with_both_oars_as_good_as_two() -> void:
	for step: int in [1, 3]:
		var leg: LegSim = _on_river(_leg({"racer": step}))
		leg.crew.members[1].state = CrewMember.State.STANDING
		var pull: float = 1.0 if step == 3 else DoubleOar.PULL
		assert_bool(leg.kits.is_one_two()).is_equal(step == 3)
		assert_float(DoubleOar.strength(leg, 0)).is_equal(pull)


func test_tinker_mends_a_dry_boat_and_gives_a_broken_one_its_chance() -> void:
	var leg: LegSim = _on_river(_leg({"tinker": 3}))
	leg.boat.hull = 50.0
	leg.kits.tar(leg)
	assert_float(leg.boat.hull).is_equal(50.0 + KitRules.TAR)
	leg.boat.hull = 0.0
	leg.step(SimFixtures.inputs(2))
	assert_int(leg.phase).is_equal(LegSim.Phase.RIVER)
	assert_int(_beats(leg, KitRules.Beat.SINKING)).is_equal(1)
	assert_int(KitRules.seconds_left(leg.kits.packed())).is_greater(10)
	leg.bilge.level = 0.1
	leg.step(SimFixtures.inputs(2))
	assert_int(_beats(leg, KitRules.Beat.SAVED)).is_equal(1)
	assert_float(leg.boat.hull).is_greater(20.0)
	# Once a leg.
	leg.boat.hull = 0.0
	leg.step(SimFixtures.inputs(2))
	assert_int(leg.phase).is_equal(LegSim.Phase.DONE)


func test_tinker_goes_down_when_nobody_pumps() -> void:
	var leg: LegSim = _on_river(_leg({"tinker": 3}))
	leg.boat.hull = 0.0
	for tick: int in KitRules.CHANCE_TICKS + 5:
		leg.bilge.level = 1.0
		leg.step(SimFixtures.inputs(2))
	assert_int(leg.phase).is_equal(LegSim.Phase.DONE)
	assert_int(leg.outcome).is_equal(LegResult.Outcome.SUNK)


func test_fisher_nets_crates_and_the_first_ones_pay_twice() -> void:
	var leg: LegSim = _on_river(_leg({"fisher": 3}))
	var crate: CrateState = leg.cargo.crates[0]
	crate.zone = CrateState.Zone.WATER
	crate.position = leg.boat.to_world(Vector2(1.0, 4.0))
	leg.step(SimFixtures.inputs(2))
	assert_int(crate.zone).is_equal(CrateState.Zone.WATER)
	leg.crew.members[0].state = CrewMember.State.STANDING
	leg.crew.members[0].position = Station.POLE_AT
	crate.position = leg.boat.to_world(Vector2(1.0, 4.0))
	leg.step(SimFixtures.inputs(2))
	assert_int(crate.zone).is_equal(CrateState.Zone.DECK)
	leg.step(SimFixtures.inputs(2))
	assert_int(leg.kits.golden).is_equal(1 << crate.id)
	assert_int(leg.kits.treasures()).is_equal(1)
	assert_int(leg.kits.extra(leg)).is_equal(CrateDefs.payout(crate.type, crate.condition))


func test_a_fast_iron_bow_goes_through_a_rock() -> void:
	for step: int in [2, 3]:
		var leg: LegSim = _leg({"icebreaker": step})
		leg.river.rocks = PackedVector3Array([Vector3(0.0, 40.0, 1.5)])
		_on_river(leg)
		leg.boat.position = Vector2(0.0, 33.0)
		leg.boat.velocity = Vector2(0.0, 5.0)
		var breaks: int = 0
		for tick: int in 60:
			leg.step(SimFixtures.inputs(2))
			for event: SimEvent in leg.events:
				breaks += 1 if event.type == SimEvent.Type.ROCK_BREAK else 0
		assert_int(breaks).is_equal(1 if step == 3 else 0)
		assert_int(leg.boat.broken.size()).is_equal(breaks)


func test_the_circus_brings_animals_that_pay_and_kick() -> void:
	var goat: int = CrateDefs.index_of("goat")
	var types: PackedInt32Array = [0, 0, 0]
	KitRules.new([0, 0, 0, 0, 1, 0]).bring(types, SimRng.new(3))
	assert_bool(ErrandDefs.is_animal(types[2]) and ErrandDefs.is_animal(types[1])).is_true()
	assert_bool(ErrandDefs.is_animal(types[0])).is_false()
	var leg: LegSim = _on_river(_leg({"circus": 3}, 2, [goat, 0]))
	assert_int(leg.kits.extra(leg)).is_equal(0)
	assert_bool(leg.spec.has_jugglers and leg.spec.has_horn).is_true()
	assert_bool(KitRules.can_hop(leg.kits.packed())).is_true()
	var speed: float = leg.boat.velocity.y
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	inputs[1].press_honk()
	leg.step(inputs)
	assert_float(leg.boat.velocity.y).is_greater(speed + KitRules.HOP * 0.5)
	assert_int(_beats(leg, KitRules.Beat.HOP)).is_equal(1)
	assert_bool(KitRules.can_hop(leg.kits.packed())).is_false()
	inputs[1].press_honk()
	leg.step(inputs)
	assert_int(_beats(leg, KitRules.Beat.HOP)).is_equal(0)


func test_an_animal_in_the_river_paddles_after_the_boat() -> void:
	var goat: int = CrateDefs.index_of("goat")
	var leg: LegSim = _on_river(_leg({"circus": 1}, 2, [goat, 0]))
	for index: int in 2:
		var crate: CrateState = leg.cargo.crates[index]
		crate.zone = CrateState.Zone.WATER
		crate.position = leg.boat.position - leg.boat.forward() * 8.0
	for tick: int in 60:
		leg.step(SimFixtures.inputs(2))
	var goat_gap: float = leg.cargo.crates[0].position.distance_to(leg.boat.position)
	var crate_gap: float = leg.cargo.crates[1].position.distance_to(leg.boat.position)
	assert_float(goat_gap).is_less(crate_gap - 1.0)


func test_smugglers_keep_the_dearest_below_and_dry() -> void:
	var dear: int = 0
	for type: int in CrateDefs.count():
		dear = type if CrateDefs.VALUES[type] > CrateDefs.VALUES[dear] else dear
	var leg: LegSim = _on_river(_leg({"smuggler": 3}, 2, [0, dear, 0, 0]))
	assert_int(leg.cargo.crates[1].zone).is_equal(CrateState.Zone.HOLD)
	assert_int(leg.cargo.count_in(CrateState.Zone.HOLD)).is_equal(2)
	assert_int(leg.cargo.aboard_count()).is_equal(4)
	var hot: int = leg.kits.extra(leg)
	assert_int(hot).is_greater_equal(CrateDefs.payout(dear, 1.0))
	leg.bilge.level = 0.9
	leg.step(SimFixtures.inputs(2))
	assert_int(_beats(leg, KitRules.Beat.RUINED)).is_equal(2)
	assert_int(leg.kits.extra(leg)).is_less(hot)


func test_kits_and_places_are_heard_and_read() -> void:
	var world: WorldView = auto_free(WorldView.new())
	add_child(world)
	var hud: Hud = auto_free(Hud.new())
	add_child(hud)
	world._river = SimFixtures.straight()
	world.scenery.break_rock(5)
	for beat: KitRules.Beat in KitRules.Beat.values():
		assert_bool(KitFeedback.BEATS.has(beat)).is_true()
		var event: SimEvent = SimEvent.create(SimEvent.Type.KIT, 0, float(beat), Vector2.ZERO)
		assert_bool(KitFeedback.handle(event, world, hud)).is_true()
	var other: SimEvent = SimEvent.create(SimEvent.Type.SYNC, 0, 1.0, Vector2.ZERO)
	assert_bool(KitFeedback.handle(other, world, hud)).is_false()
