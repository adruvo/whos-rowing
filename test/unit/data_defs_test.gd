extends GdUnitTestSuite
## Game data tables: crates, rivers, the boatyard catalog and hats.


func test_crate_tables_have_one_entry_per_type() -> void:
	var count: int = CrateDefs.count()
	assert_int(count).is_equal(18)
	assert_int(CrateDefs.VALUES.size()).is_equal(count)
	assert_int(CrateDefs.FRAGILE.size()).is_equal(count)
	assert_int(CrateDefs.MASS.size()).is_equal(count)
	assert_int(CrateDefs.GRIP.size()).is_equal(count)
	assert_int(CrateDefs.WEIGHTS.size()).is_equal(count)
	assert_int(CrateDefs.COLORS.size()).is_equal(count)
	assert_int(CrateDefs.NATURES.size()).is_equal(count)
	assert_int(CrateDefs.FROM_LEG.size()).is_equal(count)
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
	assert_int(RiverDefs.count()).is_equal(6)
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
	assert_str(RiverDefs.name_key(3)).is_equal("RIVER_THUNDER")
	assert_int(RiverDefs.DEMO_LEGS).is_equal(2)


func test_river_plans_clamp_bad_indices() -> void:
	var last: int = RiverDefs.count() - 1
	assert_array(Array(RiverDefs.leg_plan(99, 99))).is_equal(Array(RiverDefs.leg_plan(last, 3)))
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
	assert_int(ShopCatalog.count()).is_equal(KitDefs.count() + 2)
	assert_int(ShopCatalog.index_of("racer")).is_greater_equal(0)
	assert_int(ShopCatalog.index_of("nothing")).is_equal(-1)
	assert_int(ShopCatalog.cost("racer")).is_equal(0)
	assert_int(ShopCatalog.cost("racer", 1)).is_equal(150)
	assert_int(ShopCatalog.cost("racer", 2)).is_equal(280)
	assert_int(ShopCatalog.cost("racer", 3)).is_equal(0)
	assert_int(ShopCatalog.cost("nothing")).is_equal(0)
	assert_int(ShopCatalog.max_level("repair")).is_equal(0)
	assert_int(ShopCatalog.max_level("nothing")).is_equal(0)
	assert_str(ShopCatalog.name_key("racer")).is_equal("KIT_RACER")
	assert_str(ShopCatalog.description_key("racer", 1)).is_equal("KIT_RACER_2")
	assert_str(ShopCatalog.description_key("repair")).is_equal("SHOP_REPAIR_DESC")


func test_shop_blocked_reasons() -> void:
	assert_str(ShopCatalog.blocked_reason("nothing", 0, 999, 0.0)).is_equal("SHOP_UNKNOWN")
	assert_str(ShopCatalog.blocked_reason("repair", 0, 999, 0.0)).is_equal("SHOP_NOT_NEEDED")
	assert_str(ShopCatalog.blocked_reason("repair", 5, 999, 30.0)).is_equal("")
	assert_str(ShopCatalog.blocked_reason("racer", 3, 999, 0.0)).is_equal("SHOP_OWNED")
	assert_str(ShopCatalog.blocked_reason("racer", 0, 999, 0.0)).is_equal("SHOP_NOT_PACKED")
	assert_str(ShopCatalog.blocked_reason("racer", 1, 10, 0.0)).is_equal("SHOP_TOO_EXPENSIVE")
	assert_str(ShopCatalog.blocked_reason("racer", 1, ShopCatalog.cost("racer", 1), 0.0)).is_equal(
		""
	)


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
	assert_bool(HatDefs.is_unlocked("stetson", {}, true)).is_false()
	assert_int(HatDefs.count()).is_equal(24)
	assert_int(HatDefs.index_of("duck")).is_equal(3)
	assert_int(HatDefs.index_of("stetson")).is_equal(0)
	assert_str(HatDefs.name_key("cone")).is_equal("HAT_CONE")


func test_new_cargo_arrives_one_kind_at_a_time() -> void:
	var known: int = 8
	for at: int in 16:
		var weights: PackedFloat32Array = CrateDefs.weights(at / 4, at % 4)
		var now: int = 0
		for weight: float in weights:
			now += 1 if weight > 0.0 else 0
		assert_int(now).is_between(known, known + 2)
		known = now
	assert_int(known).is_equal(CrateDefs.count())
	assert_int(CrateDefs.nature(CrateDefs.index_of("goat"))).is_equal(CrateDefs.Nature.HOPS)
	assert_int(CrateDefs.nature(0)).is_equal(CrateDefs.Nature.PLAIN)


func test_only_the_murmur_has_fog_on_every_leg() -> void:
	var murmur: int = RiverDefs.index_of("murmur")
	assert_int(murmur).is_equal(1)
	for leg: int in 4:
		assert_bool(RiverDefs.has_segment(murmur, leg, RiverDefs.Seg.FOG)).is_true()
		assert_bool(RiverDefs.has_segment(0, leg, RiverDefs.Seg.FOG)).is_false()


func test_rivers_open_one_after_the_other() -> void:
	assert_array(Array(RiverDefs.unlocked(0, true))).is_equal([0])
	assert_array(Array(RiverDefs.unlocked(1, true))).is_equal([0, 1])
	assert_array(Array(RiverDefs.unlocked(50, true))).is_equal([0, 1, 2, 3, 4, 5])
	assert_array(Array(RiverDefs.unlocked(50, false))).is_equal([0])


func test_calls_have_a_place_a_sound_and_a_name() -> void:
	assert_int(CallDefs.PLACES.size()).is_equal(CallDefs.count())
	var sounds: Dictionary[StringName, AudioStream] = SfxSynth.game_sounds()
	for call: int in CallDefs.count():
		assert_bool(sounds.has(CallDefs.WHISTLES[call])).is_true()
		assert_int(CallDefs.at_direction(CallDefs.PLACES[call] * 0.8)).is_equal(call)
		assert_str(tr(CallDefs.name_key(call))).is_not_equal(CallDefs.name_key(call))
	assert_int(CallDefs.at_direction(Vector2(0.1, 0.1))).is_equal(-1)
	assert_bool(CallDefs.is_order(CallDefs.Call.BAIL)).is_true()
	assert_bool(CallDefs.is_order(CallDefs.Call.LOOK)).is_false()
	assert_bool(CallDefs.is_valid(CallDefs.count())).is_false()


func test_contract_tables_and_offers() -> void:
	assert_int(ContractDefs.count()).is_equal(25)
	assert_int(ContractDefs.REWARDS.size()).is_equal(25)
	assert_int(ContractDefs.EXTRA_TYPES.size()).is_equal(25)
	assert_int(ContractDefs.EXTRA_COUNTS.size()).is_equal(25)
	var seen: PackedStringArray = PackedStringArray()
	for seed_value: int in 40:
		for leg: int in range(1, 4):
			var offers: PackedStringArray = ContractDefs.offers(1, leg, seed_value)
			assert_int(offers.size()).is_equal(ContractDefs.OFFERS)
			assert_str(offers[0]).is_not_equal(offers[1])
			assert_array(Array(ContractDefs.offers(1, leg, seed_value))).is_equal(Array(offers))
			for id: String in offers:
				assert_bool(ContractDefs.fits(id, 1, leg)).is_true()
				if not seen.has(id):
					seen.append(id)
	assert_int(seen.size()).is_greater_equal(14)
	for id: String in ContractDefs.IDS:
		for key: String in [ContractDefs.name_key(id), ContractDefs.description_key(id)]:
			assert_str(tr(key)).is_not_equal(key)
	assert_int(ContractDefs.extra_type("zoo")).is_equal(CrateDefs.index_of("goat"))
	assert_int(ContractDefs.extra_type("dry")).is_equal(-1)
	assert_int(ContractDefs.reward("nothing")).is_equal(0)


func test_every_pennant_has_its_two_colors() -> void:
	assert_int(BoatModel.PENNANT_PAINTS.size()).is_equal(CosmeticDefs.PENNANTS.size() * 2)
