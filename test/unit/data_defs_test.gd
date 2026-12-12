extends GdUnitTestSuite
## Game data tables: crates, rivers, the boatyard catalog and hats.


func test_crate_tables_have_one_entry_per_type() -> void:
	var count: int = CrateDefs.count()
	assert_int(count).is_equal(8)
	assert_int(CrateDefs.VALUES.size()).is_equal(count)
	assert_int(CrateDefs.FRAGILE.size()).is_equal(count)
	assert_int(CrateDefs.MASS.size()).is_equal(count)
	assert_int(CrateDefs.GRIP.size()).is_equal(count)
	assert_int(CrateDefs.WEIGHTS.size()).is_equal(count)
	assert_int(CrateDefs.COLORS.size()).is_equal(count)
	assert_str(CrateDefs.label_key(0)).is_equal("CRATE_DUCKS")


func test_crate_payout_drops_with_condition_but_keeps_a_floor() -> void:
	var china: int = CrateDefs.IDS.find("china")
	assert_bool(CrateDefs.is_fragile(china)).is_true()
	assert_bool(CrateDefs.is_fragile(CrateDefs.IDS.find("anvils"))).is_false()
	assert_int(CrateDefs.payout(china, 1.0)).is_equal(CrateDefs.VALUES[china])
	assert_int(CrateDefs.payout(china, 0.5)).is_less(CrateDefs.VALUES[china])
	assert_int(CrateDefs.payout(china, -3.0)).is_equal(0)
	assert_int(CrateDefs.payout(99, 1.0)).is_equal(CrateDefs.VALUES[CrateDefs.count() - 1])
	assert_int(CrateDefs.payout(china, 7.0)).is_equal(CrateDefs.VALUES[china])


func test_rivers_have_four_legs_and_the_demo_is_the_first_river() -> void:
	assert_int(RiverDefs.count()).is_equal(3)
	for river: int in RiverDefs.count():
		assert_int(RiverDefs.leg_count(river)).is_equal(4)
		for leg: int in RiverDefs.leg_count(river):
			var plan: PackedInt32Array = RiverDefs.leg_plan(river, leg)
			assert_int(plan.size()).is_greater(5)
			assert_int(plan.size() % 2).is_equal(0)
			for index: int in range(0, plan.size(), 2):
				assert_int(plan[index]).is_between(0, RiverDefs.Seg.size() - 1)
				assert_int(plan[index + 1]).is_between(30, 200)
	assert_bool(RiverDefs.is_in_demo(0)).is_true()
	assert_bool(RiverDefs.is_in_demo(1)).is_false()
	assert_str(RiverDefs.name_key(2)).is_equal("RIVER_THUNDER")
	assert_int(RiverDefs.DEMO_LEGS).is_equal(2)


func test_river_plans_clamp_bad_indices() -> void:
	assert_array(Array(RiverDefs.leg_plan(99, 99))).is_equal(Array(RiverDefs.leg_plan(2, 3)))
	assert_array(Array(RiverDefs.leg_plan(-1, -1))).is_equal(Array(RiverDefs.leg_plan(0, 0)))
	assert_int(RiverDefs.leg_count(99)).is_equal(4)


func test_first_leg_is_calm_and_later_rivers_have_falls() -> void:
	var first: PackedInt32Array = RiverDefs.leg_plan(0, 0)
	assert_bool(_kinds(first).has(RiverDefs.Seg.FALLS)).is_false()
	assert_bool(_kinds(first).has(RiverDefs.Seg.GORGE)).is_false()
	var has_falls: bool = false
	for leg: int in 4:
		has_falls = has_falls or _kinds(RiverDefs.leg_plan(2, leg)).has(RiverDefs.Seg.FALLS)
	assert_bool(has_falls).is_true()


func _kinds(plan: PackedInt32Array) -> PackedInt32Array:
	var kinds: PackedInt32Array = PackedInt32Array()
	for index: int in range(0, plan.size(), 2):
		kinds.append(plan[index])
	return kinds


func test_crate_count_grows_with_legs_and_players() -> void:
	assert_int(RiverDefs.crate_count(0, 1)).is_equal(5)
	assert_int(RiverDefs.crate_count(3, 1)).is_greater(RiverDefs.crate_count(0, 1))
	assert_int(RiverDefs.crate_count(0, 4)).is_greater(RiverDefs.crate_count(0, 1))
	assert_int(RiverDefs.crate_count(9, 4)).is_less_equal(CargoSim.DOCK_ROWS * 2)


func test_shop_catalog_lookups() -> void:
	assert_int(ShopCatalog.count()).is_equal(10)
	assert_int(ShopCatalog.COSTS.size()).is_equal(ShopCatalog.count())
	assert_int(ShopCatalog.MAX_LEVELS.size()).is_equal(ShopCatalog.count())
	assert_int(ShopCatalog.index_of("keel")).is_greater_equal(0)
	assert_int(ShopCatalog.index_of("nothing")).is_equal(-1)
	assert_int(ShopCatalog.cost("horn")).is_equal(25)
	assert_int(ShopCatalog.cost("nothing")).is_equal(0)
	assert_int(ShopCatalog.max_level("repair")).is_equal(0)
	assert_int(ShopCatalog.max_level("nothing")).is_equal(0)
	assert_str(ShopCatalog.name_key("big_blades")).is_equal("SHOP_BIG_BLADES")
	assert_str(ShopCatalog.description_key("keel")).is_equal("SHOP_KEEL_DESC")


func test_shop_blocked_reasons() -> void:
	assert_str(ShopCatalog.blocked_reason("nothing", 0, 999, 0.0)).is_equal("SHOP_UNKNOWN")
	assert_str(ShopCatalog.blocked_reason("repair", 0, 999, 0.0)).is_equal("SHOP_NOT_NEEDED")
	assert_str(ShopCatalog.blocked_reason("repair", 5, 999, 30.0)).is_equal("")
	assert_str(ShopCatalog.blocked_reason("keel", 1, 999, 0.0)).is_equal("SHOP_OWNED")
	assert_str(ShopCatalog.blocked_reason("keel", 0, 10, 0.0)).is_equal("SHOP_TOO_EXPENSIVE")
	assert_str(ShopCatalog.blocked_reason("keel", 0, ShopCatalog.cost("keel"), 0.0)).is_equal("")


func test_hats_unlock_from_stats_and_pirate_needs_the_full_game() -> void:
	var fresh: Dictionary = {}
	assert_array(Array(HatDefs.unlocked(fresh, true))).is_equal(["none", "captain", "bucket"])
	assert_bool(HatDefs.is_unlocked("duck", {"crates_delivered": 11}, true)).is_false()
	assert_bool(HatDefs.is_unlocked("duck", {"crates_delivered": 12}, true)).is_true()
	assert_bool(HatDefs.is_unlocked("cone", {"swims": 8.0}, true)).is_true()
	assert_bool(HatDefs.is_unlocked("chef", {"synced_strokes": "many"}, true)).is_false()
	assert_bool(HatDefs.is_unlocked("crown", {"voyages_won": 1}, false)).is_true()
	assert_bool(HatDefs.is_unlocked("pirate", {"voyages_won": 3}, false)).is_false()
	assert_bool(HatDefs.is_unlocked("pirate", {"voyages_won": 3}, true)).is_true()
	assert_bool(HatDefs.is_unlocked("sombrero", {}, true)).is_false()
	assert_int(HatDefs.count()).is_equal(8)
	assert_int(HatDefs.index_of("duck")).is_equal(3)
	assert_int(HatDefs.index_of("sombrero")).is_equal(0)
	assert_str(HatDefs.name_key("cone")).is_equal("HAT_CONE")
