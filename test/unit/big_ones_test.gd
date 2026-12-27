extends GdUnitTestSuite
## The four big ones that end the chapters of the season (docs/season.md): what beats them, what
## does not, how they travel and who goes on with them.

const TICKS: int = LegSim.TICKS_PER_SECOND
const KINDS: Dictionary[String, int] = {
	"wedding": TroubleDefs.Kind.WEDDING,
	"regatta": TroubleDefs.Kind.REGATTA,
	"bell": TroubleDefs.Kind.BELL,
	"lunch": TroubleDefs.Kind.LUNCH,
}


## The last leg of a stage with everybody seated in the middle of the river at y, and its big one.
func _leg(id: String, y: float, players: int = 2) -> VoyageSim:
	var voyage: VoyageSim = VoyageSim.on_stage(StageDefs.index_of(id), players, 4242)
	voyage.fault.is_on = false
	voyage.leg_index += 1
	voyage.start_leg()
	var leg: LegSim = voyage.leg
	leg.river.rocks = PackedVector3Array()
	for crate: CrateState in leg.cargo.crates:
		if crate.id < 6:
			crate.type = 0
			leg.cargo.place_on_deck(crate, CargoSim.deck_slot(crate.id))
	leg.crew.seat_all(leg.cargo)
	leg.phase = LegSim.Phase.RIVER
	leg.boat.put_at(leg.river, Vector2(leg.river.center_at(y), y))
	for index: int in leg.river.troubles.size():
		if roundi(leg.river.troubles[index].x) == KINDS[id]:
			leg.troubles.start(leg, leg.river.troubles[index])
	leg.river.troubles = PackedVector4Array()
	return voyage


func _big(leg: LegSim) -> Trouble:
	return leg.troubles.active[0]


func _step(leg: LegSim, ticks: int = 1) -> void:
	var inputs: Array[PlayerInput] = []
	for slot: int in leg.player_count():
		inputs.append(PlayerInput.new())
	for tick: int in ticks:
		leg.step(inputs)


func test_only_the_pump_puts_the_cake_out() -> void:
	var leg: LegSim = _leg("wedding", 40.0).leg
	var cake: TroubleWedding = _big(leg)
	_step(leg, 200)
	assert_int(cake.now.count).is_greater(0)
	cake.honked(leg, 0)
	cake.poled(leg, 0)
	assert_int(cake.now.count).is_greater(0)
	var burnt: float = cake.now.progress
	for stroke: int in 10:
		StationTrouble.hose(leg, 1)
	assert_int(cake.now.count).is_equal(0)
	_step(leg, 60)
	assert_float(cake.now.progress).is_equal(burnt)


func test_a_cake_nobody_looks_after_is_lost() -> void:
	var leg: LegSim = _leg("wedding", 40.0).leg
	for tick: int in 120 * TICKS:
		leg.boat.position.y = 60.0
		_step(leg)
		if _big(leg).now.is_over():
			break
	assert_int(_big(leg).now.phase).is_equal(TroubleRecord.Phase.WON)
	assert_bool(StageRules.is_big_beaten(leg)).is_false()


func test_the_guests_want_chords_from_everybody() -> void:
	var leg: LegSim = _leg("wedding", 40.0).leg
	_step(leg, TroubleWedding.INTRO + 2)
	leg.boat.position.y = StageRules.gate_y(leg.river) - BoatSpec.HALF_LENGTH - 1.0
	var song: Trouble = _big(leg)
	_step(leg, 2)
	assert_int(song.now.phase).is_equal(TroubleRecord.Phase.BUSY)
	# One voice alone is no chord.
	_until_all(leg)
	song.honked(leg, 0)
	_step(leg, TroubleWedding.TOGETHER + 4)
	assert_int(song.now.count).is_equal(0)
	for chord: int in TroubleWedding.CHORDS:
		_until_all(leg)
		song.honked(leg, 0)
		song.honked(leg, 1)
	assert_int(song.now.phase).is_equal(TroubleRecord.Phase.PLEASED)
	_step(leg)
	assert_bool(StageRules.is_big_beaten(leg)).is_true()


func _until_all(leg: LegSim) -> void:
	for tick: int in 90:
		if _big(leg).now.who == TroubleWedding.ALL:
			return
		_step(leg)
	fail("no chord was asked for")


func test_only_the_pole_takes_the_hook_off() -> void:
	var leg: LegSim = _leg("regatta", 40.0).leg
	var tub: TroubleRegatta = _big(leg)
	for tick: int in 40 * TICKS:
		tub.now.place = leg.boat.to_world(Vector2(5.0, -3.0))
		_step(leg)
		if tub.now.phase == TroubleRecord.Phase.BUSY:
			break
	assert_int(tub.now.phase).is_equal(TroubleRecord.Phase.BUSY)
	_step(leg, 12 * TICKS)
	assert_int(tub.now.phase).is_equal(TroubleRecord.Phase.BUSY)
	for push: int in 3:
		assert_bool(StationTrouble.push(leg, 1, StationSim.pole_reach(leg.spec))).is_true()
	assert_int(tub.now.phase).is_equal(TroubleRecord.Phase.HERE)
	assert_bool(StationTrouble.push(leg, 1, StationSim.pole_reach(leg.spec))).is_false()


func test_the_regatta_is_won_at_the_line() -> void:
	var leg: LegSim = _leg("regatta", 60.0).leg
	assert_bool(StageRules.is_big_beaten(leg)).is_true()
	_big(leg).now.place.y = leg.river.finish_y() - 0.1
	_step(leg, 10)
	assert_int(_big(leg).now.phase).is_equal(TroubleRecord.Phase.WON)
	assert_bool(StageRules.is_big_beaten(leg)).is_false()


func test_a_ram_and_a_crate_daze_the_brothers() -> void:
	var leg: LegSim = _leg("regatta", 60.0).leg
	var tub: TroubleRegatta = _big(leg)
	_step(leg, 2)
	var before: Vector2 = tub.now.place
	leg.cargo.drop_in_water(leg.cargo.crates[0], before)
	leg.troubles.hit(leg, leg.cargo.crates[0], 0)
	assert_int(tub.now.count).is_greater(0)
	_step(leg, 20)
	assert_vector(tub.now.place).is_equal(before)


func test_the_bell_shuts_a_door_until_the_pole_opens_it() -> void:
	var leg: LegSim = _leg("bell", 30.0).leg
	var gate: Vector4 = leg.river.floe_gates[0]
	leg.boat.position.y = gate.x - BoatSpec.HALF_LENGTH - 12.0
	var bell: TroubleBell = _big(leg)
	bell._look(leg, leg.boat.position.y)
	_step(leg, 2)
	assert_int(bell.now.phase).is_equal(TroubleRecord.Phase.HERE)
	assert_int(leg.river.shut).is_equal(0)
	for tick: int in 400:
		assert_bool(leg.river.floe_open(0, float(tick))).is_false()
	leg.boat.position.y = gate.x - BoatSpec.HALF_LENGTH - 2.0
	for push: int in 3:
		assert_bool(StationTrouble.push(leg, 0, StationSim.pole_reach(leg.spec))).is_true()
	leg.boat.position.y = gate.x - BoatSpec.HALF_LENGTH - 6.0
	_step(leg, 60)
	assert_int(bell.now.phase).is_equal(TroubleRecord.Phase.BUSY)
	assert_bool(leg.river.floe_open(0, 0.0)).is_true()
	# A guest finds the same door shut from the picture alone.
	var there: River = RiverGen.generate(
		leg.river.river_index, leg.river.leg_index, leg.river.seed_value, leg.river.stage
	)
	bell.now.phase = TroubleRecord.Phase.HERE
	bell.now.way = 0.0
	TroubleBell.show(there, [bell.now] as Array[TroubleRecord])
	assert_int(there.shut).is_equal(0)
	TroubleBell.show(there, [] as Array[TroubleRecord])
	assert_int(there.shut).is_equal(-1)


func test_auntie_eats_what_she_ordered_and_nothing_else() -> void:
	var leg: LegSim = _leg("lunch", 60.0).leg
	var gate: float = StageRules.gate_y(leg.river)
	leg.boat.position = Vector2(leg.river.center_at(gate), gate - BoatSpec.HALF_LENGTH - 1.0)
	var aunt: TroubleLunch = _big(leg)
	_step(leg, 2)
	assert_int(aunt.now.phase).is_equal(TroubleRecord.Phase.HERE)
	for course: int in TroubleLunch.wanted(leg):
		for tick: int in 100:
			if aunt.now.goods >= 0:
				break
			_step(leg)
		var wanted: int = aunt.now.goods
		if course == 0:
			var other: CrateState = leg.cargo.crates[(wanted + 1) % 6]
			aunt.fed(leg, other, 0)
			assert_int(other.zone).is_equal(CrateState.Zone.WATER)
			assert_int(TroubleLunch.courses(aunt.now)).is_equal(0)
			for tick: int in 100:
				if aunt.now.goods >= 0:
					break
				_step(leg)
			wanted = aunt.now.goods
		aunt.fed(leg, leg.cargo.crates[wanted], 0)
		assert_int(leg.cargo.crates[wanted].zone).is_equal(CrateState.Zone.LOST)
	assert_int(aunt.now.phase).is_equal(TroubleRecord.Phase.PLEASED)
	# What she ate has arrived.
	assert_int(StageRules.arrived(leg)).is_equal(
		leg.cargo.aboard_count() + TroubleLunch.wanted(leg)
	)
	assert_int(StageRules.lunch_pay(leg)).is_greater(0)


func test_who_lets_her_wait_twice_gets_no_lunch() -> void:
	var leg: LegSim = _leg("lunch", 60.0).leg
	var gate: float = StageRules.gate_y(leg.river)
	leg.boat.position = Vector2(leg.river.center_at(gate), gate - BoatSpec.HALF_LENGTH - 1.0)
	for tick: int in 90 * TICKS:
		_step(leg)
		if _big(leg).now.is_over():
			break
	assert_int(_big(leg).now.phase).is_equal(TroubleRecord.Phase.WON)
	assert_int(leg.troubles.broken).is_greater(0)


func test_nothing_else_than_the_pump_or_the_pole_helps_and_the_pilots_know() -> void:
	for id: String in ["wedding", "bell"]:
		var voyage: VoyageSim = _leg(id, 40.0, 4)
		var pilots: Array[AutoPilot] = []
		for slot: int in 4:
			pilots.append(AutoPilot.new(slot, 3))
		var jobs: Dictionary[int, bool] = {}
		var inputs: Array[PlayerInput] = [null, null, null, null]
		for tick: int in 60 * TICKS:
			for slot: int in 4:
				inputs[slot] = pilots[slot].step(voyage.leg)
			voyage.leg.step(inputs)
			for member: CrewMember in voyage.leg.crew.members:
				jobs[member.job] = true
		assert_bool(jobs.has(Station.Job.PUMP if id == "wedding" else Station.Job.POLE)).is_true()


func test_a_new_captain_finds_the_big_one_where_it_was() -> void:
	for id: String in KINDS:
		var old: VoyageSim = _leg(id, 45.0)
		if id == "lunch":
			var gate: float = StageRules.gate_y(old.leg.river)
			old.leg.boat.position.y = gate - BoatSpec.HALF_LENGTH - 1.0
		_step(old.leg, 80)
		var picture: LegSnapshot = LegSnapshot.new()
		picture.capture(old.leg, [], 0)
		picture.leg = old.leg_index
		var seen: LegSnapshot = SnapshotCodec.decode(SnapshotCodec.encode(picture))
		assert_int(seen.troubles.size()).override_failure_message(id).is_equal(1)
		var voyage: VoyageSim = VoyageSim.handed_over(old.to_dict(), 2, 0, true, seen)
		assert_int(voyage.stage).is_equal(old.stage)
		assert_int(voyage.leg_index).is_equal(old.leg_index)
		assert_int(voyage.leg.troubles.active.size()).override_failure_message(id).is_equal(1)
		assert_int(_big(voyage.leg).now.kind).is_equal(KINDS[id])
		assert_int(_big(voyage.leg).now.phase).is_equal(_big(old.leg).now.phase)
		_step(voyage.leg, 60)
		assert_int(voyage.leg.troubles.active.size()).is_greater(0)
		_expect_a_line(voyage)


func _expect_a_line(voyage: VoyageSim) -> void:
	var picture: LegSnapshot = LegSnapshot.new()
	picture.capture(voyage.leg, [], 0)
	var text: String = SeasonNews.river_line(picture, voyage.stage)
	assert_str(text).not_contains("LINE_")
	assert_str(text).not_contains("{")
	for slot: int in voyage.player_count:
		var key: StringName = TroubleAdvice.key(picture, slot)
		assert_bool(key == TroubleAdvice.NOTHING or InputHints.glyph(key).length() > 0).is_true()
