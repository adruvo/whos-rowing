extends GdUnitTestSuite
## Who makes trouble on the river (docs/trouble.md): what each one does, both answers of the crew,
## and what happens when nobody does anything.

const TICK_LIMIT: int = 60 * 30

var _seen: Array[SimEvent] = []


func _leg(players: int, kind: int, twist: int = 0, mood: int = 1, river: int = 2) -> LegSim:
	_seen.clear()
	var made: River = RiverGen.generate(river, 1, 4242)
	made.rocks = PackedVector3Array()
	made.finds = PackedVector4Array()
	made.troubles = PackedVector4Array([Vector4(float(kind), float(twist), 70.0, 0.0)])
	var spec: BoatSpec = BoatSpec.from_upgrades({}, players)
	var types: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0, 0])
	var sim: LegSim = LegSim.new(made, spec, players, types, SimRng.new(7))
	for crate: CrateState in sim.cargo.crates:
		sim.cargo.place_on_deck(crate, CargoSim.deck_slot(crate.id))
	sim.crew.seat_all(sim.cargo)
	sim.phase = LegSim.Phase.RIVER
	sim.troubles.memory[kind] = mood
	var y: float = 69.0 if TroubleDefs.HAS_PLACE[kind] == 0 else 64.0
	if kind == TroubleDefs.Kind.TROLL:
		y = 66.0
	sim.boat.put_at(made, Vector2(made.center_at(y), y))
	return sim


func _idle(sim: LegSim) -> Array[PlayerInput]:
	var inputs: Array[PlayerInput] = []
	for slot: int in sim.player_count():
		inputs.append(PlayerInput.new())
	return inputs


func _step(sim: LegSim, inputs: Array[PlayerInput] = _idle(sim)) -> void:
	sim.step(inputs)
	_seen.append_array(sim.events)


## The one trouble of the leg.
func _trouble(sim: LegSim) -> Trouble:
	return sim.troubles.active[0] if not sim.troubles.active.is_empty() else null


## The boat drifts until the trouble is in this phase.
func _wait_for(sim: LegSim, phase: TroubleRecord.Phase, limit: int = TICK_LIMIT) -> Trouble:
	for tick: int in limit:
		_step(sim)
		var trouble: Trouble = _trouble(sim)
		if trouble != null and trouble.now.phase == phase:
			return trouble
	fail("%s never came" % str(TroubleRecord.Phase.keys()[phase]))
	return null


func _beats(beat: Trouble.Beat) -> Array[SimEvent]:
	var found: Array[SimEvent] = []
	for event: SimEvent in _seen:
		if event.type == SimEvent.Type.TROUBLE and Trouble.beat_of(event.value) == beat:
			found.append(event)
	return found


func _stand(sim: LegSim, slot: int, at: Vector2) -> CrewMember:
	var member: CrewMember = sim.crew.members[slot]
	member.state = CrewMember.State.STANDING
	member.position = at
	member.stun = 0
	return member


## Puts a crate of the deck into somebody's hands and over the rail.
func _throw(sim: LegSim, slot: int, crate: int = 5) -> void:
	_stand(sim, slot, Vector2(1.0, 0.0)).held = crate
	sim.cargo.crates[crate].zone = CrateState.Zone.HELD
	sim.cargo.crates[crate].holder = slot
	_step(sim)
	sim.crew.members[slot].held = -1
	sim.cargo.drop_in_water(sim.cargo.crates[crate], sim.boat.to_world(Vector2(2.6, 0.0)))
	_step(sim)


func _over(sim: LegSim) -> TroubleRecord.Phase:
	return (sim.troubles.diary[0] % 16) as TroubleRecord.Phase


func test_the_table_is_whole() -> void:
	var many: int = TroubleDefs.count()
	assert_int(TroubleDefs.Kind.size()).is_equal(many)
	for table: Variant in [TroubleDefs.FAMILIES, TroubleDefs.FROM_LEG, TroubleDefs.SECONDS]:
		assert_int(len(table)).is_equal(many)
	assert_int(TroubleDefs.AHEAD.size()).is_equal(many)
	assert_int(TroubleDefs.HAS_PLACE.size()).is_equal(many)
	assert_int(TroubleDefs.WEIGHTS.size()).is_equal(RiverDefs.count())
	for row: Array in TroubleDefs.WEIGHTS:
		assert_int(row.size()).is_equal(many)
	for kind: int in range(1, many):
		assert_object(TroubleSim.rules(kind)).is_not_null()
		assert_str(tr(TroubleDefs.name_key(kind))).is_not_equal(TroubleDefs.name_key(kind))
	assert_object(TroubleSim.rules(0)).is_null()
	assert_int(TroubleDefs.clamp_kind(99)).is_equal(0)


func test_what_an_event_says_survives_the_packing() -> void:
	for kind: int in range(1, TroubleDefs.count()):
		for beat: int in Trouble.Beat.size():
			var value: float = Trouble.pack(kind, beat as Trouble.Beat)
			assert_int(Trouble.kind_of(value)).is_equal(kind)
			assert_int(Trouble.beat_of(value)).is_equal(beat)
			assert_float(value).is_less(327.0)
	for who: int in range(-1, 5):
		for by: int in range(-1, 5):
			var packed: int = Trouble.pack_who(who, by)
			assert_int(Trouble.who_of(packed)).is_equal(who)
			assert_int(Trouble.by_of(packed)).is_equal(by)
			assert_int(packed).is_less(128)
	assert_int(Trouble.who_of(-1)).is_between(-1, 7)


func test_nobody_comes_twice_and_it_is_quiet_after_each() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.GOOSE)
	sim.river.troubles.append(Vector4(1.0, 0.0, 71.0, 0.0))
	_wait_for(sim, TroubleRecord.Phase.COMING)
	for tick: int in 200:
		_step(sim)
		assert_int(sim.troubles.active.size()).is_less_equal(1)
	sim.troubles.active[0].finish(sim, TroubleRecord.Phase.BEATEN)
	for tick: int in TroubleSim.QUIET - 5:
		_step(sim)
		assert_bool(sim.troubles.is_busy()).is_false()
	_wait_for(sim, TroubleRecord.Phase.HERE)
	assert_int(sim.troubles.diary.size()).is_equal(1)


func test_beavers_eat_a_crate_nobody_looks_after() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.BEAVERS)
	var before: int = sim.cargo.aboard_count()
	_wait_for(sim, TroubleRecord.Phase.WON)
	assert_int(sim.cargo.aboard_count()).is_equal(before - 1)
	assert_int(_beats(Trouble.Beat.WON).size()).is_equal(1)
	assert_int(sim.troubles.memory[TroubleDefs.Kind.BEAVERS]).is_equal(TroubleRecord.Mood.WON)


func test_beavers_at_the_plug_let_the_river_in() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.BEAVERS, TroubleRecord.VARIANT)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	assert_int(trouble.now.goods).is_equal(TroubleRecord.NOBODY)
	_wait_for(sim, TroubleRecord.Phase.WON)
	assert_float(sim.bilge.level).is_greater(TroubleBeavers.FLOOD)


func test_a_beaver_slaps_whoever_did_not_honk_first() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.BEAVERS)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	trouble.now.way = float(TroubleBeavers.Ears.OPEN)
	var many: int = trouble.now.count
	var member: CrewMember = _stand(sim, 1, TroubleBeavers.spot(trouble.now, 0))
	assert_bool(trouble.grabbed(sim, member)).is_true()
	assert_int(member.stun).is_greater(0)
	assert_int(trouble.now.count).is_equal(many)
	member.stun = 0
	trouble.honked(sim, 0)
	assert_int(roundi(trouble.now.way)).is_equal(TroubleBeavers.Ears.SHUT)
	for index: int in TroubleBeavers.SPOTS.size():
		if trouble.now.count & (1 << index) and not trouble.now.is_over():
			member.position = TroubleBeavers.spot(trouble.now, index)
			assert_bool(trouble.grabbed(sim, member)).is_true()
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.BEATEN)
	assert_int(trouble.hero).is_equal(1)


func test_beavers_who_know_the_crew_bring_ear_muffs() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.BEAVERS, 0, TroubleRecord.Mood.BEATEN)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	assert_int(roundi(trouble.now.way)).is_equal(TroubleBeavers.Ears.MUFFED)
	trouble.honked(sim, 0)
	assert_int(roundi(trouble.now.way)).is_equal(TroubleBeavers.Ears.MUFFED)


func test_a_waterfall_throws_beavers_out() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.BEAVERS)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	trouble.landed(sim)
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.BEATEN)


func test_the_goose_takes_a_bench_and_rows_backwards() -> void:
	var sim: LegSim = _leg(4, TroubleDefs.Kind.GOOSE)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	var seat: int = trouble.now.who
	assert_int(sim.crew.members[seat].state).is_equal(CrewMember.State.STANDING)
	assert_int(sim.crew.taken_seats).is_equal(1 << seat)
	var is_back: bool = false
	for tick: int in 200:
		_step(sim)
		is_back = is_back or sim.troubles.oar(seat) < 0.0
	assert_bool(is_back).is_true()
	assert_float(sim.troubles.oar((seat + 1) % 4)).is_equal(Trouble.FREE)
	# Nobody sits down on a goose.
	var member: CrewMember = _stand(sim, seat, BoatSpec.seat_position(seat) * 0.5)
	var inputs: Array[PlayerInput] = _idle(sim)
	inputs[seat].interact += 1
	_step(sim, inputs)
	assert_int(member.state).is_equal(CrewMember.State.STANDING)


func test_the_goose_bites_from_the_front_and_can_be_taken_from_behind() -> void:
	var sim: LegSim = _leg(4, TroubleDefs.Kind.GOOSE)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	var beak: Vector2 = Vector2(sin(trouble.now.way), cos(trouble.now.way))
	var member: CrewMember = _stand(sim, trouble.now.who, trouble.now.place + beak)
	assert_bool(trouble.grabbed(sim, member)).is_true()
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.HERE)
	assert_int(member.stun).is_greater(0)
	member.stun = 0
	member.position = trouble.now.place - beak
	assert_bool(trouble.grabbed(sim, member)).is_true()
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.BEATEN)


func test_the_goose_looks_at_whoever_honks() -> void:
	var sim: LegSim = _leg(4, TroubleDefs.Kind.GOOSE)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	var caller: int = (trouble.now.who + 2) % 4
	trouble.honked(sim, caller)
	for tick: int in 40:
		_step(sim)
	var to: Vector2 = sim.crew.members[caller].position - trouble.now.place
	assert_float(absf(wrapf(atan2(to.x, to.y) - trouble.now.way, -PI, PI))).is_less(0.2)


func test_a_crate_by_her_bench_is_a_nest_and_nobody_else_gets_what_she_carries_off() -> void:
	var sim: LegSim = _leg(4, TroubleDefs.Kind.GOOSE)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	var crate: CrateState = sim.cargo.crates[0]
	crate.position = trouble.now.place * 0.7
	trouble.placed(sim, crate, 2)
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.PLEASED)
	assert_int(crate.zone).is_equal(CrateState.Zone.DECK)
	sim = _leg(4, TroubleDefs.Kind.GOOSE)
	trouble = _wait_for(sim, TroubleRecord.Phase.WON)
	var taken: CrateState = sim.cargo.crates[trouble.now.goods]
	assert_int(taken.zone).is_equal(CrateState.Zone.LOST)
	for tick: int in Trouble.LAST + 3:
		_step(sim)
	assert_int(taken.zone).is_equal(CrateState.Zone.WATER)


func test_alone_a_duck_calls_the_goose() -> void:
	var sim: LegSim = _leg(1, TroubleDefs.Kind.GOOSE)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	assert_int(sim.crew.members[0].state).is_equal(CrewMember.State.SEATED)
	assert_int(trouble.now.who).is_not_equal(sim.crew.members[0].seat)
	for tick: int in TroubleGoose.DUCK_CALLS:
		_step(sim)
	assert_int(_beats(Trouble.Beat.HELP).size()).is_greater(0)


func test_the_troll_holds_the_boat_and_takes_the_best_crate() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.TROLL)
	sim.cargo.crates[3].type = 1
	_wait_for(sim, TroubleRecord.Phase.HERE)
	var hull: float = sim.boat.hull
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.WON)
	assert_float(sim.boat.position.y).is_less(trouble.now.place.y)
	assert_int(sim.cargo.crates[trouble.now.goods].zone).is_equal(CrateState.Zone.LOST)
	assert_float(sim.boat.hull).is_equal(hull)


func test_the_troll_lets_go_after_his_song() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.TROLL)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	var wrong: bool = false
	for tick: int in TICK_LIMIT:
		_step(sim)
		var who: int = trouble.now.who
		if who == TroubleTroll.ALL:
			trouble.honked(sim, 0)
			assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.HERE)
			trouble.honked(sim, 1)
		elif who >= 0:
			if not wrong and trouble.now.count == 1:
				wrong = true
				trouble.honked(sim, 1 - who)
				assert_int(trouble.now.count).is_equal(0)
			trouble.honked(sim, who)
		if trouble.now.is_over():
			break
	_step(sim)
	assert_bool(wrong).is_true()
	assert_int(_over(sim)).is_equal(TroubleRecord.Phase.PLEASED)
	assert_int(trouble.now.goods).is_equal(TroubleRecord.NOBODY)


func test_one_beat_breaks_the_rope_and_costs_the_hull() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.TROLL)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	var hull: float = sim.boat.hull
	for heave: int in 12:
		if not trouble.now.is_over():
			trouble.synced(sim, 0)
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.BEATEN)
	assert_float(sim.boat.hull).is_less(hull)
	assert_float(sim.boat.hull).is_greater(0.0)


func test_the_haddocks_run_off_with_a_crate_and_lose_it_when_rammed() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.HADDOCK)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.BUSY)
	var crate: CrateState = sim.cargo.crates[trouble.now.goods]
	assert_int(crate.zone).is_equal(CrateState.Zone.LOST)
	for tick: int in TroubleHaddock.PUSH_TICKS:
		_step(sim)
	sim.boat.position = trouble.now.place - Vector2(0.0, 4.0)
	sim.boat.velocity = Vector2(0.0, 5.0)
	_step(sim)
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.BEATEN)
	assert_int(crate.zone).is_equal(CrateState.Zone.WATER)


func test_a_hook_can_be_torn_off_and_ignoring_it_costs_a_crate() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.HADDOCK)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	var member: CrewMember = _stand(sim, 0, sim.cargo.crates[trouble.now.goods].position)
	assert_bool(trouble.grabbed(sim, member)).is_true()
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.BEATEN)
	assert_int(sim.cargo.aboard_count()).is_equal(6)
	sim = _leg(2, TroubleDefs.Kind.HADDOCK)
	_wait_for(sim, TroubleRecord.Phase.WON)
	assert_int(sim.cargo.aboard_count()).is_equal(5)


func test_the_net_has_a_gap() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.NET)
	_step(sim)
	var trouble: Trouble = _trouble(sim)
	var gap: float = TroubleNet.gap_x(sim.river, trouble.now)
	assert_bool(TroubleNet.is_net_at(sim.river, trouble.now, gap)).is_false()
	for tick: int in TICK_LIMIT:
		sim.boat.position.x = gap
		sim.boat.heading = 0.0
		_step(sim)
		if trouble.now.is_over():
			break
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.BEATEN)
	assert_int(_beats(Trouble.Beat.HERE).size()).is_equal(0)


func test_a_tight_net_does_not_open_and_back_strokes_loosen_it() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.NET)
	sim.boat.position.x = sim.river.center_at(64.0) + (3.0 if _side(sim) < 0.0 else -3.0)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	var member: CrewMember = _stand(sim, 0, TroubleNet.BOW - Vector2(0.0, 1.0))
	assert_bool(trouble.grabbed(sim, member)).is_true()
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.HERE)
	var tight: float = trouble.now.progress
	trouble.stroked(sim, 1, true)
	assert_float(trouble.now.progress).is_greater(tight)
	for stroke: int in 4:
		trouble.stroked(sim, 1, false)
	assert_bool(trouble.grabbed(sim, member)).is_true()
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.BEATEN)


func _side(sim: LegSim) -> float:
	var record: TroubleRecord = TroubleRecord.new()
	record.twist = roundi(sim.river.troubles[0].y)
	return record.side()


func test_the_net_keeps_the_boat_until_gill_has_helped_himself() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.NET)
	sim.boat.position.x = sim.river.center_at(64.0) + (3.0 if _side(sim) < 0.0 else -3.0)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	var at: float = sim.boat.position.y
	for tick: int in 200:
		_step(sim)
	assert_float(absf(sim.boat.position.y - at)).is_less(4.0)
	_wait_for(sim, TroubleRecord.Phase.WON)
	assert_int(trouble.now.goods).is_greater_equal(0)


func test_auntie_breaks_an_oar_nobody_fights_for() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.KRAKEN)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	var seat: int = trouble.now.who
	assert_float(sim.troubles.strength(seat)).is_equal(0.0)
	_wait_for(sim, TroubleRecord.Phase.WON)
	assert_float(sim.troubles.strength(seat)).is_equal(TroubleSim.BROKEN)
	assert_float(sim.troubles.strength(1 - seat)).is_equal(1.0)
	var picture: LegSnapshot = LegSnapshot.new()
	picture.capture(sim, [], 0)
	assert_int(picture.broken).is_equal(1 << seat)


func test_auntie_lets_go_when_they_pull_together_or_tickle() -> void:
	var sim: LegSim = _leg(3, TroubleDefs.Kind.KRAKEN)
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	var helper: int = (trouble.now.who + 1) % 3
	var before: float = trouble.now.progress
	var member: CrewMember = _stand(sim, helper, BoatSpec.seat_position(trouble.now.who) * 0.6)
	assert_bool(trouble.grabbed(sim, member)).is_true()
	assert_float(trouble.now.progress).is_greater(before)
	for pull: int in 12:
		if not trouble.now.is_over():
			trouble.stroked(sim, trouble.now.who, true)
			trouble.synced(sim, trouble.now.who)
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.BEATEN)
	assert_int(sim.troubles.broken).is_equal(0)


func test_auntie_gives_back_what_was_lost_when_she_is_fed() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.KRAKEN)
	sim.cargo.crates[2].zone = CrateState.Zone.LOST
	var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
	_throw(sim, 0)
	assert_int(trouble.now.phase).is_equal(TroubleRecord.Phase.PLEASED)
	assert_int(sim.cargo.crates[5].zone).is_equal(CrateState.Zone.LOST)
	for tick: int in TroubleKraken.BURP + 2:
		_step(sim)
	assert_int(sim.cargo.crates[2].zone).is_not_equal(CrateState.Zone.LOST)


func test_a_crate_over_the_rail_buys_peace_from_everybody() -> void:
	# Not from the big ones of the season: they want something else (big_ones_test.gd).
	for kind: int in range(1, TroubleDefs.Kind.WEDDING):
		var sim: LegSim = _leg(2, kind)
		if kind == TroubleDefs.Kind.NET:
			sim.boat.position.x = sim.river.center_at(64.0) + (3.0 if _side(sim) < 0.0 else -3.0)
		var trouble: Trouble = _wait_for(sim, TroubleRecord.Phase.HERE)
		_throw(sim, 0)
		assert_int(trouble.now.phase).override_failure_message(TroubleDefs.IDS[kind]).is_equal(
			TroubleRecord.Phase.PLEASED
		)
		assert_int(sim.troubles.memory[kind]).is_equal(TroubleRecord.Mood.PLEASED)


func test_the_last_crate_is_nobodys() -> void:
	for kind: int in [TroubleDefs.Kind.TROLL, TroubleDefs.Kind.GOOSE, TroubleDefs.Kind.BEAVERS]:
		var sim: LegSim = _leg(2, kind)
		for crate: int in range(1, 6):
			sim.cargo.crates[crate].zone = CrateState.Zone.LOST
		for tick: int in TICK_LIMIT:
			_step(sim)
			if sim.troubles.diary.size() > 0:
				break
		assert_int(sim.cargo.aboard_count()).is_equal(1)


func test_a_stand_in_captain_is_left_alone() -> void:
	var sim: LegSim = _leg(2, TroubleDefs.Kind.GOOSE)
	sim.troubles.is_paused = true
	for tick: int in 400:
		_step(sim)
	assert_int(sim.troubles.active.size()).is_equal(0)


func test_pilots_answer_well_with_crates_or_not_at_all() -> void:
	var ends: Dictionary[TroublePilot.Answer, TroubleRecord.Phase] = {
		TroublePilot.Answer.WELL: TroubleRecord.Phase.PLEASED,
		TroublePilot.Answer.WITH_CRATES: TroubleRecord.Phase.PLEASED,
		TroublePilot.Answer.NEVER: TroubleRecord.Phase.WON,
	}
	for answer: TroublePilot.Answer in ends:
		var sim: LegSim = _leg(2, TroubleDefs.Kind.BEAVERS)
		var pilots: Array[AutoPilot] = [AutoPilot.new(0, 5), AutoPilot.new(1, 5)]
		for pilot: AutoPilot in pilots:
			pilot.trouble.answer = answer
		for tick: int in TICK_LIMIT:
			_step(sim, [pilots[0].step(sim), pilots[1].step(sim)])
			if sim.troubles.diary.size() > 0:
				break
		var end: TroubleRecord.Phase = _over(sim)
		if answer == TroublePilot.Answer.WELL:
			assert_int(end).is_equal(TroubleRecord.Phase.BEATEN)
		else:
			assert_int(end).is_equal(ends[answer])


func test_moods_are_saved_by_name_and_rubbish_is_not_believed() -> void:
	var moods: PackedByteArray = TroubleDefs.moods_from({"goose": 2, "troll": 99, "elf": 1})
	assert_int(moods[TroubleDefs.Kind.GOOSE]).is_equal(TroubleRecord.Mood.PLEASED)
	assert_int(moods[TroubleDefs.Kind.TROLL]).is_equal(TroubleRecord.Mood.WON)
	assert_int(moods[TroubleDefs.Kind.NET]).is_equal(TroubleRecord.Mood.FIRST)
	assert_dict(TroubleDefs.moods_to(moods)).is_equal({"goose": 2, "troll": 3})


func test_a_voyage_remembers_how_they_parted() -> void:
	var voyage: VoyageSim = VoyageSim.new(2, 2, 77)
	voyage.remember({"goose": 1})
	voyage.start_leg()
	assert_int(voyage.leg.troubles.memory[TroubleDefs.Kind.GOOSE]).is_equal(1)
	voyage.leg.troubles.memory[TroubleDefs.Kind.TROLL] = TroubleRecord.Mood.WON
	voyage.leg.phase = LegSim.Phase.DONE
	voyage.step(_idle(voyage.leg))
	var saved: Dictionary = voyage.to_dict()
	var moods: Dictionary = saved["moods"]
	assert_dict(moods).is_equal({"goose": 1, "troll": 3})
	var profile: Dictionary = {}
	SaveProfile.set_moods(profile, moods)
	assert_dict(SaveProfile.moods(profile)).is_equal({"goose": 1, "troll": 3})
