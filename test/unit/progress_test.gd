extends GdUnitTestSuite
## Reasons to come back: HullDefs, DifficultyDefs, DailyDefs, AchievementDefs, the new
## contracts, the voyage tally and the profile that keeps it.

const NONE: PackedFloat32Array = [0.0, 0.0]
const DAY: int = 20437


func _boat(river: River) -> BoatSim:
	var boat: BoatSim = BoatSim.new()
	boat.position = Vector2(river.center_at(100.0), 100.0)
	return boat


func _run(
	boat: BoatSim,
	river: River,
	spec: BoatSpec,
	forces: PackedFloat32Array,
	ticks: int,
	braces: PackedFloat32Array = NONE
) -> void:
	for tick: int in ticks:
		boat.step(river, spec, forces, braces, 0.0)


func _finish(leg: LegSim) -> void:
	leg.phase = LegSim.Phase.DONE
	leg.outcome = LegResult.Outcome.DELIVERED


# Hulls


func test_hull_tables_line_up_and_unlock_from_stats() -> void:
	var size: int = HullDefs.count()
	for table: int in [
		HullDefs.INERTIA.size(),
		HullDefs.TURN_DRAG.size(),
		HullDefs.SIDE_DRAG.size(),
		HullDefs.FORWARD_DRAG.size(),
		HullDefs.OAR_FORCE.size(),
		HullDefs.BRACE.size(),
		HullDefs.DAMAGE.size(),
		HullDefs.GRIP.size(),
		HullDefs.MASS.size(),
		HullDefs.HULL.size(),
		HullDefs.UNLOCK_STATS.size(),
		HullDefs.UNLOCK_VALUES.size(),
	]:
		assert_int(table).is_equal(size)
	assert_int(HullDefs.index_of("nonsense")).is_equal(0)
	assert_str(HullDefs.id_at(99)).is_equal("raft")
	assert_array(Array(HullDefs.unlocked({}, true))).is_equal(["dinghy"])
	var stats: Dictionary = {"voyages_won": 1, "contracts_done": 4}
	assert_array(Array(HullDefs.unlocked(stats, true))).is_equal(["dinghy", "tub", "barge"])
	stats["synced_strokes"] = 300
	stats["swims"] = 15
	assert_int(HullDefs.unlocked(stats, true).size()).is_equal(5)
	# The demo rows the dinghy only.
	assert_array(Array(HullDefs.unlocked(stats, false))).is_equal(["dinghy"])


func test_a_single_stroke_spins_the_tub_and_hardly_turns_the_barge() -> void:
	var river: River = SimFixtures.straight()
	var turned: PackedFloat32Array = PackedFloat32Array()
	for hull: int in HullDefs.count():
		var boat: BoatSim = _boat(river)
		_run(boat, river, BoatSpec.from_upgrades({}, 1, hull), [1.0, 0.0], 30)
		turned.append(absf(boat.heading))
	assert_float(turned[1]).is_greater(turned[0] * 1.5)
	assert_float(turned[2]).is_less(turned[0] * 0.75)


func test_the_barge_steers_by_holding_an_oar_in_the_water() -> void:
	var river: River = SimFixtures.straight()
	var spec_plain: BoatSpec = BoatSpec.from_upgrades({}, 1, 0)
	var spec_barge: BoatSpec = BoatSpec.from_upgrades({}, 1, 2)
	var dinghy: BoatSim = _boat(river)
	var barge: BoatSim = _boat(river)
	# Both glide forward, then the left blade goes in and stays there.
	dinghy.velocity = Vector2(0.0, 3.0)
	barge.velocity = Vector2(0.0, 3.0)
	_run(dinghy, river, spec_plain, NONE, 30, [1.0, 0.0])
	_run(barge, river, spec_barge, NONE, 30, [1.0, 0.0])
	# A brace turns the barge nearly as much as the dinghy, a stroke does not.
	assert_float(absf(barge.heading)).is_greater(absf(dinghy.heading) * 0.7)
	var dinghy_stroke: BoatSim = _boat(river)
	var barge_stroke: BoatSim = _boat(river)
	_run(dinghy_stroke, river, spec_plain, [1.0, 0.0], 30)
	_run(barge_stroke, river, spec_barge, [1.0, 0.0], 30)
	var barge_ratio: float = absf(barge.heading) / absf(barge_stroke.heading)
	var dinghy_ratio: float = absf(dinghy.heading) / absf(dinghy_stroke.heading)
	assert_float(barge_ratio).is_greater(dinghy_ratio * 1.4)


func test_a_rock_hurts_the_tub_less_and_the_barge_carries_more_hull() -> void:
	var tub: BoatSpec = BoatSpec.from_upgrades({}, 1, 1)
	var barge: BoatSpec = BoatSpec.from_upgrades({}, 1, 2)
	assert_float(tub.damage_scale).is_less(1.0)
	assert_float(barge.hull_max).is_greater(BoatSpec.BASE_HULL)
	var river: River = SimFixtures.straight()
	river.rocks.append(Vector3(0.0, 108.0, 1.0))
	var hits: PackedFloat32Array = PackedFloat32Array()
	for spec: BoatSpec in [BoatSpec.from_upgrades({}, 1, 0), tub]:
		var boat: BoatSim = _boat(river)
		boat.position.x = 0.0
		boat.velocity = Vector2(0.0, 6.0)
		_run(boat, river, spec, NONE, 60)
		hits.append(spec.hull_max - boat.hull)
	assert_float(hits[0]).is_greater(0.0)
	assert_float(hits[1]).is_less(hits[0])


# Difficulty


func test_difficulty_tables_and_what_each_step_changes() -> void:
	for table: int in [
		DifficultyDefs.DAMAGE.size(),
		DifficultyDefs.YARD_HULL.size(),
		DifficultyDefs.OFF_BEAT.size(),
		DifficultyDefs.ARROWS.size(),
		DifficultyDefs.DUCKS_GUIDE.size(),
		DifficultyDefs.RAIL_BONUS.size(),
		DifficultyDefs.BONUS_PERCENT.size(),
		DifficultyDefs.DOCK_SECONDS.size(),
		DifficultyDefs.LEAK.size(),
		DifficultyDefs.ALIVE.size(),
	]:
		assert_int(table).is_equal(DifficultyDefs.count())
	assert_int(DifficultyDefs.index_of("wild")).is_equal(DifficultyDefs.Level.WILD)
	assert_int(DifficultyDefs.index_of("?")).is_equal(DifficultyDefs.Level.NORMAL)
	assert_bool(DifficultyDefs.has_arrows(DifficultyDefs.Level.WILD)).is_false()
	assert_bool(DifficultyDefs.ducks_guide(DifficultyDefs.Level.GENTLE)).is_true()
	assert_int(DifficultyDefs.bonus(DifficultyDefs.Level.WILD, 200)).is_equal(50)
	assert_int(DifficultyDefs.bonus(DifficultyDefs.Level.NORMAL, 200)).is_equal(0)
	var gentle: BoatSpec = BoatSpec.from_upgrades({}, 1, 0, DifficultyDefs.Level.GENTLE)
	var wild: BoatSpec = BoatSpec.from_upgrades({}, 1, 0, DifficultyDefs.Level.WILD)
	assert_float(gentle.damage_scale).is_less(wild.damage_scale)
	assert_float(gentle.rail_speed).is_greater(wild.rail_speed)
	assert_float(wild.off_beat).is_less(1.0)


func test_wild_strokes_out_of_rhythm_pull_weaker_and_in_rhythm_do_not() -> void:
	var river: River = SimFixtures.straight()
	var wild: BoatSpec = BoatSpec.from_upgrades({}, 2, 0, DifficultyDefs.Level.WILD)
	var leg: LegSim = LegSim.new(river, wild, 2, PackedInt32Array([0]), SimRng.new(1))
	leg.cargo.place_on_deck(leg.cargo.crates[0], CargoSim.deck_slot(0))
	leg.crew.seat_all(leg.cargo)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	SimFixtures.cast_off(leg, inputs)
	inputs[0].row = 1.0
	leg.step(inputs)
	assert_float(leg.oars[0].boost).is_equal_approx(wild.off_beat, 0.001)
	inputs[1].row = 1.0
	leg.step(inputs)
	assert_float(leg.oars[1].boost).is_greater(1.0)
	assert_float(leg.oars[0].boost).is_equal_approx(leg.oars[1].boost, 0.001)


func test_wild_pays_more_hides_the_arrows_and_patches_nothing() -> void:
	var wild: VoyageSim = VoyageSim.create(0, 1, 5, 0, 0, DifficultyDefs.Level.WILD)
	var gentle: VoyageSim = VoyageSim.create(0, 1, 5, 0, 0, DifficultyDefs.Level.GENTLE)
	assert_bool(wild.has_arrows()).is_false()
	assert_bool(gentle.has_arrows()).is_true()
	assert_int(wild.leg.difficulty).is_equal(DifficultyDefs.Level.WILD)
	for voyage: VoyageSim in [wild, gentle]:
		voyage.phase = VoyageSim.Phase.RESULT
		voyage.hull = 20.0
		voyage.set_ready(0)
	assert_float(wild.hull_now()).is_equal_approx(20.0, 0.01)
	assert_float(gentle.hull_now()).is_equal_approx(gentle.hull_max(), 0.01)
	_finish(wild.leg)
	wild.leg.cargo.place_on_deck(wild.leg.cargo.crates[0], CargoSim.deck_slot(0))
	var result: LegResult = wild.leg.result()
	assert_int(result.bonus_pay).is_greater(0)
	assert_int(result.total()).is_equal(
		(
			result.cargo_pay
			+ result.time_bonus
			+ result.sync_bonus
			+ result.dry_bonus
			+ result.contract_pay
			+ result.bonus_pay
		)
	)
	assert_int(LegResult.from_dict(result.to_dict()).bonus_pay).is_equal(result.bonus_pay)


func test_gentle_ducks_keep_their_heads() -> void:
	var river: River = SimFixtures.straight()
	var leg: LegSim = SimFixtures.leg_on_river(river, 1)
	leg.difficulty = DifficultyDefs.Level.GENTLE
	SimFixtures.cast_off(leg, SimFixtures.inputs(1))
	for tick: int in 10:
		leg.step(SimFixtures.inputs(1))
	assert_float(leg._bots[1].focus).is_greater_equal(LegSim.GUIDE_FOCUS)


# Daily river


func test_the_daily_river_is_the_same_for_everybody_on_a_day() -> void:
	assert_int(DailyDefs.day_of(0)).is_equal(0)
	assert_int(DailyDefs.day_of(DailyDefs.DAY_SECONDS * 3 + 5)).is_equal(3)
	assert_int(DailyDefs.seed_of(DAY)).is_equal(DailyDefs.seed_of(DAY))
	assert_int(DailyDefs.seed_of(DAY)).is_not_equal(DailyDefs.seed_of(DAY + 1))
	assert_int(DailyDefs.river_of(DAY, false)).is_equal(0)
	var rivers: Dictionary = {}
	var twists: Dictionary = {}
	for day: int in range(DAY, DAY + 60):
		rivers[DailyDefs.river_of(day, true)] = true
		twists[DailyDefs.twist_of(day)] = true
		assert_int(DailyDefs.seed_of(day)).is_greater_equal(0)
	assert_int(rivers.size()).is_equal(RiverDefs.count())
	assert_int(twists.size()).is_equal(DailyDefs.TWISTS.size())
	assert_str(DailyDefs.board(DAY)).contains(str(DAY))


func test_a_daily_voyage_ignores_the_boat_and_difficulty_and_follows_the_twist() -> void:
	var one: VoyageSim = VoyageSim.create(2, 1, 99, 0, 2, DifficultyDefs.Level.WILD, DAY)
	var two: VoyageSim = VoyageSim.create(0, 3, 1, 0, 1, DifficultyDefs.Level.GENTLE, DAY)
	assert_int(one.river_index).is_equal(DailyDefs.river_of(DAY, true))
	assert_int(one.seed_value).is_equal(two.seed_value)
	assert_int(one.leg_total).is_equal(DailyDefs.LEGS)
	assert_int(one.boat_type).is_equal(0)
	assert_int(one.difficulty).is_equal(DifficultyDefs.Level.NORMAL)
	assert_str(one.twist).is_equal(DailyDefs.twist_of(DAY))
	assert_bool(one.is_daily()).is_true()
	assert_bool(one.demo_capped).is_false()
	var demo: VoyageSim = VoyageSim.create(0, 1, 1, RiverDefs.DEMO_LEGS, 0, 1, DAY, false)
	assert_bool(demo.demo_capped).is_true()
	assert_int(demo.leg_total).is_equal(RiverDefs.DEMO_LEGS)
	for twist: String in ["zoo", "fragile", "heavy"]:
		var weights: PackedFloat32Array = DailyDefs.weights(twist)
		var voyage: VoyageSim = VoyageSim.create(0, 1, 7)
		voyage.twist = twist
		voyage.start_leg()
		for crate: CrateState in voyage.leg.cargo.crates:
			assert_float(weights[crate.type]).is_greater(0.0)
	assert_bool(DailyDefs.weights("blind").is_empty()).is_true()
	var blind: VoyageSim = VoyageSim.create(0, 1, 7)
	blind.twist = "blind"
	assert_bool(blind.has_arrows()).is_false()


func test_a_daily_voyage_saves_and_resumes_as_a_daily() -> void:
	var voyage: VoyageSim = VoyageSim.create(0, 1, 1, 0, 0, 1, DAY)
	voyage.add_tally({"crabs": 3, "best_streak": 5})
	var saved: Dictionary = voyage.to_dict()
	var back: VoyageSim = VoyageSim.from_dict(saved)
	assert_int(back.day).is_equal(DAY)
	assert_int(back.leg_total).is_equal(DailyDefs.LEGS)
	assert_str(back.twist).is_equal(voyage.twist)
	assert_int(Loose.number(back.tally, "crabs")).is_equal(3)
	var plain: VoyageSim = VoyageSim.create(1, 2, 5, 0, 2, DifficultyDefs.Level.WILD)
	var again: VoyageSim = VoyageSim.from_dict(plain.to_dict(), 2)
	assert_int(again.boat_type).is_equal(2)
	assert_int(again.difficulty).is_equal(DifficultyDefs.Level.WILD)
	assert_int(again.day).is_equal(-1)
	assert_str(again.twist).is_empty()
	var state: Dictionary = VoyageState.build(again, ["captain", "duck"], ["a", "b"])
	assert_int(VoyageState.number(state, "boat")).is_equal(2)
	assert_bool(VoyageState.flag(state, "arrows")).is_false()


# Tally and logbook


func test_the_tally_adds_up_and_keeps_the_best_streak() -> void:
	var voyage: VoyageSim = VoyageSim.create(0, 1, 3)
	voyage.add_tally({"crabs": 2, "best_streak": 6})
	voyage.add_tally({"crabs": 1, "best_streak": 4, 5: 1})
	assert_int(Loose.number(voyage.tally, "crabs")).is_equal(3)
	assert_int(Loose.number(voyage.tally, "best_streak")).is_equal(6)


func test_a_leg_counts_what_the_logbook_wants() -> void:
	var river: River = SimFixtures.straight()
	var leg: LegSim = SimFixtures.leg_on_river(river, 1, [CrateDefs.index_of("goat"), 0])
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	SimFixtures.cast_off(leg, inputs)
	inputs[0].honk = 1
	leg.step(inputs)
	leg.hear(0, CallDefs.Call.LEFT)
	_finish(leg)
	var tally: Dictionary = leg.tally()
	assert_int(Loose.number(tally, "legs_delivered")).is_equal(1)
	assert_int(Loose.number(tally, "honks")).is_equal(1)
	assert_int(Loose.number(tally, "calls")).is_equal(1)
	assert_int(Loose.number(tally, "delivered_goat")).is_equal(1)
	assert_int(Loose.number(tally, "full_loads")).is_equal(1)
	assert_int(Loose.number(tally, "clean_legs")).is_equal(1)


func test_achievement_tables_and_unlocks() -> void:
	assert_int(AchievementDefs.count()).is_equal(40)
	assert_int(AchievementDefs.STATS.size()).is_equal(AchievementDefs.count())
	assert_int(AchievementDefs.GOALS.size()).is_equal(AchievementDefs.count())
	var seen: Dictionary = {}
	for id: String in AchievementDefs.IDS:
		assert_bool(seen.has(id)).is_false()
		seen[id] = true
		assert_int(AchievementDefs.goal(id)).is_greater(0)
	assert_str(AchievementDefs.steam_name("first_leg")).is_equal("FIRST_LEG")
	assert_bool(AchievementDefs.is_unlocked("first_leg", {})).is_false()
	assert_bool(AchievementDefs.is_unlocked("first_leg", {"legs_delivered": 1})).is_true()
	assert_int(AchievementDefs.progress("crates_100", {"crates_delivered": 250})).is_equal(100)
	var fresh: PackedStringArray = AchievementDefs.fresh(
		{"legs_delivered": 1}, {"legs_delivered": 2, "voyages_won": 1}
	)
	assert_array(Array(fresh)).is_equal(["first_voyage"])
	# Every contract kind can be counted: the goal of the logbook entry is all of them.
	assert_int(AchievementDefs.goal("contract_kinds")).is_equal(ContractDefs.count())
	assert_int(AchievementDefs.goal("rivers_all")).is_equal(RiverDefs.count())


## The demo rows one river, two legs, the dinghy: the logbook knows what lies beyond it.
func test_the_logbook_knows_which_entries_only_the_full_game_can_earn() -> void:
	var full_only: Array = []
	for id: String in AchievementDefs.IDS:
		if AchievementDefs.needs_full_game(id):
			full_only.append(id)
	(
		assert_array(full_only)
		. contains_exactly_in_any_order(
			[
				"falls_10",
				"contract_kinds",
				"won_murmur",
				"won_gravel",
				"won_thunder",
				"rivers_all",
				"won_tub",
				"won_barge",
				"goats_10",
				"ice_10",
				"eggs_10",
			]
		)
	)
	assert_bool(AchievementDefs.needs_full_game("won_mellow")).is_false()
	assert_bool(AchievementDefs.needs_full_game("daily_7")).is_false()
	assert_bool(AchievementDefs.needs_full_game("nope")).is_false()


func test_profile_keeps_the_counters_and_counts_kinds_and_rivers() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	SaveProfile.add_stats(data, {"crabs": 2, "best_streak": 7, "contract_dry": 1, "won_mellow": 1})
	SaveProfile.add_stats(data, {"crabs": 3, "best_streak": 5, "contract_zoo": 2, "bad": -4})
	var stats: Dictionary = SaveProfile.stats(data)
	assert_int(Loose.number(stats, "crabs")).is_equal(5)
	assert_int(Loose.number(stats, "best_streak")).is_equal(7)
	assert_int(Loose.number(stats, "contract_kinds")).is_equal(2)
	assert_int(Loose.number(stats, "rivers_won")).is_equal(1)
	assert_int(Loose.number(stats, "bad")).is_equal(0)
	var facts: Dictionary = SaveProfile.voyage_facts(
		3, 1, DifficultyDefs.Level.WILD, true, true, 4, 900
	)
	assert_bool(facts.has("won_thunder")).is_false()
	assert_int(Loose.number(facts, "won_tub")).is_equal(1)
	assert_int(Loose.number(facts, "won_wild")).is_equal(1)
	assert_int(Loose.number(facts, "daily_done")).is_equal(1)
	assert_int(Loose.number(facts, "crew_of_four")).is_equal(1)
	var river: Dictionary = SaveProfile.voyage_facts(3, 0, 1, true, false, 1, 900)
	assert_int(Loose.number(river, "won_thunder")).is_equal(1)
	var lost: Dictionary = SaveProfile.voyage_facts(0, 0, 1, false, false, 1, 100)
	assert_bool(lost.has("won_mellow")).is_false()
	assert_int(Loose.number(lost, "best_voyage")).is_equal(100)


func test_profile_keeps_the_boat_the_difficulty_and_the_daily_best() -> void:
	var data: Dictionary = SaveMigrations.defaults()
	assert_str(SaveProfile.boat(data)).is_equal("dinghy")
	assert_int(SaveProfile.difficulty(data)).is_equal(DifficultyDefs.Level.NORMAL)
	SaveProfile.set_boat(data, "barge")
	SaveProfile.set_difficulty(data, DifficultyDefs.Level.GENTLE)
	assert_str(SaveProfile.boat(data)).is_equal("barge")
	assert_int(SaveProfile.difficulty(data)).is_equal(DifficultyDefs.Level.GENTLE)
	SaveProfile.set_boat(data, "spaceship")
	assert_str(SaveProfile.boat(data)).is_equal("dinghy")
	assert_int(SaveProfile.daily_best(data, DAY)).is_equal(0)
	assert_bool(SaveProfile.record_daily(data, DAY, 300)).is_true()
	assert_bool(SaveProfile.record_daily(data, DAY, 200)).is_false()
	assert_int(SaveProfile.daily_best(data, DAY)).is_equal(300)
	assert_int(SaveProfile.daily_tries(data, DAY)).is_equal(2)
	# A new day starts from nothing.
	assert_int(SaveProfile.daily_best(data, DAY + 1)).is_equal(0)
	assert_bool(SaveProfile.record_daily(data, DAY + 1, 50)).is_true()
	assert_int(SaveProfile.daily_tries(data, DAY + 1)).is_equal(1)


func test_v5_save_migrates_to_v6() -> void:
	var text: String = FileAccess.get_file_as_string("res://test/fixtures/saves/v5.json")
	var raw: Variant = JSON.parse_string(text)
	var data: Dictionary = raw
	var migrated: Dictionary = SaveMigrations.migrate(data)
	assert_int(SaveMigrations.version_of(migrated)).is_equal(SaveMigrations.CURRENT_VERSION)
	assert_str(SaveProfile.boat(migrated)).is_equal("dinghy")
	assert_bool(SaveProfile.counts(migrated).is_empty()).is_true()
	assert_int(Loose.number(SaveProfile.stats(migrated), "voyages_won")).is_equal(2)
	var v6_text: String = FileAccess.get_file_as_string("res://test/fixtures/saves/v6.json")
	var v6_raw: Variant = JSON.parse_string(v6_text)
	var v6_data: Dictionary = v6_raw
	var v6: Dictionary = SaveMigrations.migrate(v6_data)
	assert_str(SaveProfile.boat(v6)).is_equal("tub")
	assert_int(SaveProfile.difficulty(v6)).is_equal(DifficultyDefs.Level.WILD)
	assert_int(SaveProfile.daily_best(v6, 20437)).is_equal(540)
	assert_int(Loose.number(SaveProfile.stats(v6), "crabs")).is_equal(30)


# Contracts


func test_new_contract_tables_and_when_they_hang_on_the_board() -> void:
	assert_int(ContractDefs.count()).is_equal(25)
	for table: int in [
		ContractDefs.REWARDS.size(),
		ContractDefs.EXTRA_TYPES.size(),
		ContractDefs.EXTRA_COUNTS.size(),
		ContractDefs.FROM_LEG.size(),
	]:
		assert_int(table).is_equal(ContractDefs.count())
	assert_bool(ContractDefs.fits("stern_first", 0, 1)).is_false()
	assert_bool(ContractDefs.fits("stern_first", 0, 2)).is_true()
	assert_int(ContractDefs.extra_type("anvils")).is_equal(CrateDefs.index_of("anvils"))


func _contract_leg(id: String, players: int = 1) -> LegSim:
	var river: River = SimFixtures.straight()
	var leg: LegSim = SimFixtures.leg_on_river(river, players)
	leg.contract = id
	SimFixtures.cast_off(leg, SimFixtures.inputs(players))
	return leg


func test_quiet_fails_on_a_call_or_a_honk() -> void:
	var leg: LegSim = _contract_leg("quiet")
	assert_int(Contract.state("quiet", leg)).is_equal(Contract.State.OPEN)
	leg.hear(0, CallDefs.Call.ROW)
	assert_int(Contract.state("quiet", leg)).is_equal(Contract.State.FAILED)
	var honked: LegSim = _contract_leg("quiet")
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	inputs[0].honk = 1
	honked.step(inputs)
	assert_int(Contract.state("quiet", honked)).is_equal(Contract.State.FAILED)
	var silent: LegSim = _contract_leg("quiet")
	_finish(silent)
	assert_int(Contract.state("quiet", silent)).is_equal(Contract.State.DONE)


func test_stern_first_wants_the_bow_up_the_river_at_the_line() -> void:
	var leg: LegSim = _contract_leg("stern_first")
	_finish(leg)
	assert_int(Contract.state("stern_first", leg)).is_equal(Contract.State.FAILED)
	var turned: LegSim = _contract_leg("stern_first")
	turned.boat.heading = PI * 0.9
	_finish(turned)
	assert_int(Contract.state("stern_first", turned)).is_equal(Contract.State.DONE)


func test_no_scratch_fails_on_the_first_hit() -> void:
	var leg: LegSim = _contract_leg("no_scratch")
	assert_int(Contract.state("no_scratch", leg)).is_equal(Contract.State.OPEN)
	leg.boat.position.x = leg.river.half_width_at(leg.boat.position.y) - 1.0
	leg.boat.velocity = Vector2(8.0, 0.0)
	var inputs: Array[PlayerInput] = SimFixtures.inputs(1)
	for tick: int in 20:
		leg.step(inputs)
	assert_float(leg.hull_lost).is_greater(0.0)
	assert_int(Contract.state("no_scratch", leg)).is_equal(Contract.State.FAILED)


func test_polar_dip_fish_out_streak_scenic_and_anvils() -> void:
	var dip: LegSim = _contract_leg("polar_dip", 2)
	dip.crew.members[0].swims = 1
	_finish(dip)
	assert_int(Contract.state("polar_dip", dip)).is_equal(Contract.State.FAILED)
	dip.crew.members[1].swims = 2
	assert_int(Contract.state("polar_dip", dip)).is_equal(Contract.State.DONE)
	var fish: LegSim = _contract_leg("fish_out")
	fish.crew.fished = Contract.FISHED
	_finish(fish)
	assert_int(Contract.state("fish_out", fish)).is_equal(Contract.State.DONE)
	var streak: LegSim = _contract_leg("long_streak")
	streak.rhythm.best_streak = Contract.STREAK - 1
	_finish(streak)
	assert_int(Contract.state("long_streak", streak)).is_equal(Contract.State.FAILED)
	var scenic: LegSim = _contract_leg("scenic")
	_finish(scenic)
	assert_int(Contract.state("scenic", scenic)).is_equal(Contract.State.FAILED)
	scenic.river_ticks = scenic.par_ticks() * 2
	assert_int(Contract.state("scenic", scenic)).is_equal(Contract.State.DONE)
	var voyage: VoyageSim = VoyageSim.create(0, 1, 3)
	voyage.contract = "anvils"
	voyage.start_leg()
	var anvils: int = 0
	for crate: CrateState in voyage.leg.cargo.crates:
		anvils += 1 if crate.type == CrateDefs.index_of("anvils") else 0
	assert_int(anvils).is_greater_equal(Contract.ANVILS)
	assert_int(voyage.leg.contract_state()).is_equal(Contract.State.OPEN)
