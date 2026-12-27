extends GdUnitTestSuite
## What the boatyard sells to whom, and that no part takes a rule away.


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
	# What hangs there: the kits aboard, a repair and a spare oar. Nothing is hidden behind a button.
	var wall: PackedStringArray = ShopCatalog.offers({"smuggler": 2, "racer": 1, "spare_oar": 1})
	assert_array(Array(wall)).is_equal(["racer", "smuggler", "repair", "spare_oar"])


func test_the_zoo_has_every_kind_that_does_something() -> void:
	for type: int in CrateDefs.count():
		var lives: bool = CrateDefs.nature(type) != CrateDefs.Nature.PLAIN
		assert_bool(DailyDefs.ZOO.has(CrateDefs.IDS[type])).is_equal(lives)


func test_repair_and_hull_plates_change_the_hull() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 1, 11)
	voyage.phase = VoyageSim.Phase.SHOP
	voyage.upgrades = {"tinker": 1, "racer": 1}
	voyage.coins = 1000
	voyage.hull = 30.0
	assert_float(voyage.hull_now()).is_equal(30.0)
	assert_str(voyage.buy("repair")).is_equal("")
	assert_float(voyage.hull_now()).is_equal(80.0)
	assert_str(voyage.buy("repair")).is_equal("")
	assert_float(voyage.hull_now()).is_equal(100.0)
	assert_str(voyage.buy("repair")).is_equal("SHOP_NOT_NEEDED")
	voyage.hull = 60.0
	assert_str(voyage.buy("tinker")).is_equal("")
	assert_float(voyage.hull_max()).is_equal(140.0)
	assert_float(voyage.hull_now()).is_equal(100.0)
	voyage.coins = 0
	assert_str(voyage.buy("racer")).is_equal("SHOP_TOO_EXPENSIVE")
	assert_str(voyage.buy("circus")).is_equal("SHOP_NOT_PACKED")
	assert_str(voyage.buy("nothing")).is_equal("SHOP_UNKNOWN")
	voyage.upgrades["racer"] = "broken"
	assert_int(voyage.level("racer")).is_equal(0)
