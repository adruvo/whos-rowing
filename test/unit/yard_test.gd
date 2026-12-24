extends GdUnitTestSuite
## What the boatyard sells to whom, and that no part takes a rule away.


func test_the_pump_takes_only_half_of_a_leak() -> void:
	var levels: PackedFloat32Array = PackedFloat32Array()
	for parts: Dictionary in [{}, {"pump": 1}]:
		var spec: BoatSpec = BoatSpec.from_upgrades(parts, 1)
		var leg: LegSim = LegSim.new(SimFixtures.straight(), spec, 1, [0], SimRng.new(1))
		leg.difficulty = DifficultyDefs.Level.TIDE + 2
		leg.phase = LegSim.Phase.RIVER
		var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
		for tick: int in LegSim.TICKS_PER_SECOND * 10:
			leg.step(inputs)
		levels.append(leg.bilge.level)
	assert_float(levels[0]).is_greater(0.05)
	assert_float(levels[1]).is_equal_approx(levels[0] * 0.5, 0.01)


func test_a_full_boat_buys_no_spare_oar() -> void:
	for players: int in [1, 2, 3, 4]:
		var voyage: VoyageSim = VoyageSim.create(0, players, 5)
		voyage.phase = VoyageSim.Phase.SHOP
		voyage.coins = 9999
		var bought: int = 0
		while voyage.buy("spare_oar").is_empty():
			bought += 1
		assert_int(bought).is_equal(4 - maxi(players, 2))
		assert_int(voyage.spec_for(players).seat_count).is_equal(4)
		var why: String = "SHOP_OWNED" if players <= 2 else "SHOP_NO_SEAT"
		assert_str(voyage.blocked_reason("spare_oar")).is_equal(why)
	assert_bool(Array(ShopCatalog.picks({}, 9999, 0.0, 0, 0)).has("spare_oar")).is_false()


func test_the_yard_recommends_jobs_before_numbers() -> void:
	var first: PackedStringArray = ShopCatalog.picks({}, 9999, 0.0, 0)
	for number: String in ["high_rails", "grippy_deck", "hull_plates", "big_blades", "keel"]:
		assert_array(first).not_contains([number])


func test_the_zoo_has_every_kind_that_does_something() -> void:
	for type: int in CrateDefs.count():
		var lives: bool = CrateDefs.nature(type) != CrateDefs.Nature.PLAIN
		assert_bool(DailyDefs.ZOO.has(CrateDefs.IDS[type])).is_equal(lives)
