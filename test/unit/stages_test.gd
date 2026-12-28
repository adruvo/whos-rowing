extends GdUnitTestSuite
## A voyage on a stage of the season: its legs, its cargo, its seals, and how it is saved, handed
## over and lost.


func _voyage(id: String, players: int = 2) -> VoyageSim:
	return VoyageSim.on_stage(StageDefs.index_of(id), players, 4242)


## Every crate aboard and the boat at the line, but for the last `left` of them.
func _arrive(voyage: VoyageSim, left: int = 0) -> void:
	var leg: LegSim = voyage.leg
	leg.crew.seat_all(leg.cargo)
	leg.phase = LegSim.Phase.RIVER
	var many: int = leg.cargo.crates.size() - left
	for crate: CrateState in leg.cargo.crates:
		if crate.arm != 0 or crate.id >= many:
			crate.zone = CrateState.Zone.LOST
		elif crate.zone == CrateState.Zone.DOCK:
			crate.zone = CrateState.Zone.DECK
	var y: float = leg.river.finish_y() + 0.5
	leg.boat.put_at(leg.river, Vector2(leg.river.center_at(y), y))
	leg.river.troubles = PackedVector4Array()
	var inputs: Array[PlayerInput] = []
	for slot: int in voyage.player_count:
		inputs.append(PlayerInput.new())
	voyage.step(inputs)


func _to_the_next_leg(voyage: VoyageSim) -> void:
	for phase: int in 2:
		for slot: int in voyage.player_count:
			voyage.set_ready(slot)


func test_a_stage_is_two_legs_of_its_river() -> void:
	for stage: int in StageDefs.count():
		var voyage: VoyageSim = VoyageSim.on_stage(stage, 4, 99)
		voyage.fault.is_on = false
		assert_int(voyage.river_index).is_equal(StageDefs.river(stage))
		assert_int(voyage.leg_index).is_equal(StageDefs.first_leg(stage))
		assert_str(voyage.contract).is_equal(StageDefs.wish(stage))
		assert_int(voyage.leg.river.stage).is_equal(stage)
		var state: Dictionary = VoyageState.build(voyage, [], [])
		assert_vector(VoyageState.leg_of(state)).is_equal(Vector2i(1, 2))
		assert_str(VoyageState.title_key(state)).is_equal(StageDefs.name_key(stage))
		# Every machine makes the same river from the state.
		assert_array(VoyageState.river(state).troubles).is_equal(voyage.leg.river.troubles)
		_arrive(voyage)
		assert_int(voyage.phase).is_equal(VoyageSim.Phase.RESULT)
		_to_the_next_leg(voyage)
		assert_int(voyage.phase).is_equal(VoyageSim.Phase.LEG)
		assert_bool(voyage.is_last_leg()).is_true()
		var big: int = StageDefs.big_kind(stage, voyage.leg_index)
		var kinds: PackedInt32Array = PackedInt32Array()
		for place: Vector4 in voyage.leg.river.troubles:
			kinds.append(roundi(place.x))
		assert_int(kinds.count(big) if big else 1).is_equal(1)


func test_less_than_half_of_the_crates_is_a_lost_stage_and_no_lost_voyage() -> void:
	var voyage: VoyageSim = _voyage("post", 4)
	voyage.fault.is_on = false
	var all: int = voyage.leg.cargo.from_dock()
	var needed: int = StageDefs.needed(voyage.stage, all)
	assert_int(needed).is_equal(ceili(float(all) * 0.5))
	_arrive(voyage, voyage.leg.cargo.crates.size() - needed + 1)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.ENDED)
	assert_bool(voyage.won).is_false()
	assert_int(voyage.seals).is_equal(0)
	var state: Dictionary = VoyageState.build(voyage, [], [])
	assert_str(SeasonNews.lost(state, voyage.last_result)).contains(str(needed))
	var long: VoyageSim = VoyageSim.new(2, 4, 4242)
	long.fault.is_on = false
	_arrive(long, long.leg.cargo.crates.size() - 1)
	assert_int(long.phase).is_equal(VoyageSim.Phase.RESULT)


func test_the_seals_come_from_either_leg() -> void:
	var voyage: VoyageSim = _voyage("parcels")
	voyage.fault.is_on = false
	voyage.leg.spun = TAU * 1.1
	_arrive(voyage)
	assert_int(voyage.seals).is_equal(StageDefs.WISH | StageDefs.FOLLY)
	_to_the_next_leg(voyage)
	voyage.leg.crew.members[0].swims = 2
	_arrive(voyage)
	assert_bool(voyage.won).is_true()
	assert_int(voyage.seals).is_equal(7)


func test_a_stage_is_saved_and_goes_on() -> void:
	var voyage: VoyageSim = _voyage("vet")
	voyage.fault.is_on = false
	_arrive(voyage)
	voyage.seals = StageDefs.WISH
	var there: VoyageSim = VoyageSim.from_dict(voyage.to_dict(), 2)
	assert_int(there.stage).is_equal(voyage.stage)
	assert_int(there.seals).is_equal(StageDefs.WISH)
	assert_int(there.phase).is_equal(VoyageSim.Phase.SHOP)
	assert_str(there.contract).is_equal("zoo")
	assert_array(there.offers).is_empty()
	assert_bool(KitDefs.packed(there.upgrades).has("circus")).is_true()
	_to_the_next_leg(there)
	assert_bool(there.is_last_leg()).is_true()
	# From the first leg it starts again there, not on the first leg of the river.
	var early: VoyageSim = VoyageSim.from_dict(_voyage("bell").to_dict(), 2)
	assert_int(early.leg_index).is_equal(2)
	assert_int(early.phase).is_equal(VoyageSim.Phase.LEG)
	var strange: Dictionary = voyage.to_dict()
	strange["stage"] = "nowhere"
	assert_int(VoyageSim.from_dict(strange, 2).stage).is_equal(StageDefs.NONE)
	assert_str(VoyageChoice.saved_line(voyage.to_dict())).contains(tr("STAGE_VET"))


func test_everybody_aboard_gets_the_seals() -> void:
	var before: Dictionary = Save.data.duplicate(true)
	Save.data = SaveMigrations.defaults()
	var voyage: VoyageSim = _voyage("bell")
	voyage.phase = VoyageSim.Phase.ENDED
	voyage.won = true
	voyage.seals = StageDefs.ARRIVED | StageDefs.FOLLY
	var keeper: VoyageKeeper = VoyageKeeper.new(true)
	keeper.conclude(VoyageState.build(voyage, [], []))
	assert_int(keeper.new_seals).is_equal(StageDefs.ARRIVED | StageDefs.FOLLY)
	var saved: Dictionary = SaveProfile.season(Save.data)
	assert_int(Season.seals(saved, 8)).is_equal(StageDefs.ARRIVED | StageDefs.FOLLY)
	assert_bool(Season.is_open(saved, 9)).is_true()
	assert_bool(Season.is_open(saved, 1)).is_false()
	Save.data = before


func test_follies_are_told_from_the_leg() -> void:
	var leg: LegSim = _voyage("wedding").leg
	for id: String in StageDefs.FOLLIES:
		assert_int(Folly.state(id, leg)).is_equal(Contract.State.OPEN)
	leg.honks = Folly.HONKS
	leg.bumps = Folly.KNOCKS - 1
	leg.crabs = Folly.CRABS
	leg.crew.members[1].state = CrewMember.State.SWIMMING
	leg.phase = LegSim.Phase.DONE
	leg.outcome = LegResult.Outcome.DELIVERED
	assert_int(Folly.state("concert", leg)).is_equal(Contract.State.DONE)
	assert_int(Folly.state("pinball", leg)).is_equal(Contract.State.FAILED)
	assert_int(Folly.state("crabs", leg)).is_equal(Contract.State.DONE)
	assert_int(Folly.state("swimmer", leg)).is_equal(Contract.State.DONE)
	leg.outcome = LegResult.Outcome.SUNK
	assert_int(Folly.state("concert", leg)).is_equal(Contract.State.FAILED)


func test_the_rules_change_the_river() -> void:
	var post: River = _voyage("post").leg.river
	var usual: River = RiverGen.generate(post.river_index, post.leg_index, post.seed_value)
	assert_int(post.piers.size()).is_greater(usual.piers.size())
	var pairs: VoyageSim = _voyage("pairs")
	var second: int = 0
	for place: Vector4 in pairs.leg.river.troubles:
		second += 1 if place.w > 0.5 else 0
	assert_int(second * 2).is_equal(pairs.leg.river.troubles.size())
	var night: River = _voyage("night").leg.river
	assert_bool(night.is_dark(Vector2(night.center_at(200.0), 200.0))).is_true()
	assert_bool(usual.is_dark(Vector2(usual.center_at(60.0), 60.0))).is_false()
	for crate: CrateState in _voyage("king").leg.cargo.crates:
		assert_bool(crate.arm != 0 or CrateDefs.IDS[crate.type] in ["ice", "fish"]).is_true()


func test_a_horn_wakes_the_freight() -> void:
	var leg: LegSim = _voyage("hush").leg
	leg.phase = LegSim.Phase.RIVER
	for crate: CrateState in leg.cargo.crates:
		crate.zone = CrateState.Zone.DECK
	StageRules.step(leg)
	assert_float(leg.cargo.crates[0].condition).is_equal(1.0)
	leg.events.append(SimEvent.create(SimEvent.Type.HONK, 0, 0.0, Vector2.ZERO))
	StageRules.step(leg)
	assert_float(leg.cargo.crates[0].condition).is_less(1.0)


func test_the_first_three_stages_count_no_crates_and_the_fourth_does() -> void:
	for stage: int in StageDefs.count():
		var is_easy: bool = stage < StageDefs.COUNTED_FROM
		assert_bool(StageDefs.is_easy(stage)).is_equal(is_easy)
		# The regatta is a bet about who is first: seven tenths of the usual half.
		var usual: int = 3 if stage == StageDefs.IDS.find("regatta") else 4
		assert_int(StageDefs.needed(stage, 8)).is_equal(1 if is_easy else usual)
		assert_str(StageCard.arrive_key(stage)).is_not_empty()
	assert_int(StageDefs.needed(StageDefs.NONE, 8)).is_equal(1)
	var guests: PackedVector4Array = PackedVector4Array([Vector4.ONE, Vector4.ONE, Vector4.ONE])
	assert_int(StageRules.thin_out(0, 0, guests).size()).is_equal(1)
	assert_int(StageRules.thin_out(0, 1, guests).size()).is_equal(StageRules.EASY_GUESTS)
	assert_int(StageRules.thin_out(4, 0, guests).size()).is_equal(3)
	var voyage: VoyageSim = _voyage("parcels", 4)
	voyage.fault.is_on = false
	_arrive(voyage, voyage.leg.cargo.crates.size() - 1)
	assert_int(voyage.phase).is_equal(VoyageSim.Phase.RESULT)


func test_white_water_takes_two_crates_at_most_from_a_new_crew() -> void:
	for id: String in ["parcels", "post"]:
		var leg: LegSim = _voyage(id, 4).leg
		leg.crew.seat_all(leg.cargo)
		leg.phase = LegSim.Phase.RIVER
		var types: PackedInt32Array = PackedInt32Array()
		types.resize(8)
		leg.cargo.setup(types)
		for crate: CrateState in leg.cargo.crates:
			leg.cargo.place_on_deck(crate, CargoSim.deck_slot(crate.id))
		leg.river.current.fill(StationSim.WILD + 1.0)
		leg.cargo.is_merciful = false
		for knock: int in 40:
			var side: Vector2 = Vector2(9.0 if knock % 2 == 0 else -9.0, 0.0)
			leg.cargo.step(leg.boat, leg.river, leg.spec, side, 0.0, 0.0)
			for crate: CrateState in leg.cargo.crates:
				# Nobody falls back aboard, and nobody drifts away meanwhile.
				crate.level = 0 if crate.zone == CrateState.Zone.DECK else crate.level
		var left: int = leg.cargo.aboard_count()
		assert_int(left).is_equal(6 if id == "parcels" else 1)


func test_the_last_scene_has_the_river_to_itself() -> void:
	for id: String in ["wedding", "lunch"]:
		var stage: int = StageDefs.index_of(id)
		for seed_value: int in 12:
			var last: int = StageDefs.last_leg(stage)
			var river: River = RiverGen.generate(StageDefs.river(stage), last, seed_value, stage)
			var gate: float = StageRules.gate_y(river)
			assert_float(river.finish_y() - gate).is_equal_approx(StageRules.GATE, 0.1)
			for fork: RiverFork in river.forks:
				assert_float(gate - fork.end).is_greater(12.0)


func test_somebody_alone_brings_a_quarter_and_the_last_three_are_tied_down() -> void:
	var bell: int = StageDefs.index_of("bell")
	assert_int(StageDefs.needed(bell, 8, 1)).is_equal(2)
	assert_int(StageDefs.needed(bell, 8, 2)).is_equal(4)
	var alone: VoyageSim = _voyage("bell", 1)
	assert_int(alone.leg.cargo.tied).is_equal(StageRules.TIED_ALONE)
	assert_int(_voyage("bell", 2).leg.cargo.tied).is_equal(1)
	alone.fault.is_on = false
	var crates: int = alone.leg.cargo.crates.size()
	_arrive(alone, crates - StageDefs.needed(bell, crates, 1))
	assert_int(alone.phase).is_equal(VoyageSim.Phase.RESULT)
