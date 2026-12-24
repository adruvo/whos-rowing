extends GdUnitTestSuite
## CrewLog counts what each player did on a leg, CrewAwards picks who gets named after it.


func _log(players: int, rows: Dictionary) -> CrewLog:
	var log: CrewLog = CrewLog.new(players)
	for stat: int in rows:
		var values: Array = rows[stat]
		for slot: int in values.size():
			var amount: int = values[slot]
			log.add(stat as CrewLog.Stat, slot, amount)
	return log


func _awards(found: Array[Dictionary]) -> Array[int]:
	var list: Array[int] = []
	for entry: Dictionary in found:
		var award: int = entry["award"]
		list.append(award)
	return list


func test_the_log_ignores_unknown_slots_and_merges_legs() -> void:
	var log: CrewLog = CrewLog.new(2)
	log.add(CrewLog.Stat.SWIMS, 1)
	log.add(CrewLog.Stat.SWIMS, 5)
	log.add(CrewLog.Stat.SWIMS, -1)
	assert_int(log.count(CrewLog.Stat.SWIMS, 1)).is_equal(1)
	assert_int(log.count(CrewLog.Stat.SWIMS, 5)).is_equal(0)
	var voyage: CrewLog = CrewLog.new()
	assert_bool(voyage.is_empty()).is_true()
	voyage.merge(log)
	voyage.merge(log)
	assert_int(voyage.player_count()).is_equal(2)
	assert_int(voyage.count(CrewLog.Stat.SWIMS, 1)).is_equal(2)
	assert_bool(voyage.is_empty()).is_false()


func test_the_log_from_the_network_is_cut_and_clamped() -> void:
	var log: CrewLog = _log(2, {CrewLog.Stat.STROKES: [12, 30], CrewLog.Stat.CRABS: [0, 4]})
	var back: CrewLog = CrewLog.from_dict(log.to_dict())
	assert_int(back.count(CrewLog.Stat.STROKES, 1)).is_equal(30)
	assert_int(back.count(CrewLog.Stat.CRABS, 1)).is_equal(4)
	var rubbish: Dictionary = {
		"strokes": range(40),
		"crabs": [-5, "x", 1.0e12, null],
		"swims": "many",
	}
	var odd: CrewLog = CrewLog.from_dict(rubbish)
	assert_int(odd.player_count()).is_equal(CrewLog.MAX_PLAYERS)
	assert_int(odd.count(CrewLog.Stat.CRABS, 0)).is_equal(0)
	assert_int(odd.count(CrewLog.Stat.CRABS, 1)).is_equal(0)
	assert_int(odd.count(CrewLog.Stat.CRABS, 2)).is_equal(CrewLog.MAX_COUNT)
	assert_int(odd.count(CrewLog.Stat.SWIMS, 0)).is_equal(0)
	assert_bool(CrewLog.from_dict({}).is_empty()).is_true()


func test_mishaps_are_named_first_and_everybody_gets_one_before_a_second() -> void:
	var log: CrewLog = _log(
		3,
		{
			CrewLog.Stat.STROKES: [38, 40, 12],
			CrewLog.Stat.SYNCED: [30, 10, 4],
			CrewLog.Stat.SWIMS: [2, 0, 1],
			CrewLog.Stat.CRABS: [3, 0, 0],
		}
	)
	var found: Array[Dictionary] = CrewAwards.pick(log, PackedInt32Array([0, 1, 2]))
	assert_int(found.size()).is_equal(3)
	# Slot 0 swam most and was hasty most, but slot 1 and 2 get theirs first.
	assert_array(_awards(found)).contains_exactly(
		[CrewAwards.Award.SWIMMER, CrewAwards.Award.ENGINE, CrewAwards.Award.TOURIST]
	)
	assert_int(found[0]["slot"]).is_equal(0)
	assert_int(found[0]["count"]).is_equal(2)
	assert_int(found[1]["slot"]).is_equal(1)
	assert_int(found[2]["slot"]).is_equal(2)
	assert_int(found[2]["count"]).is_equal(12)


func test_the_metronome_needs_strokes_and_ties_go_to_the_lower_slot() -> void:
	var log: CrewLog = _log(2, {CrewLog.Stat.STROKES: [4, 20], CrewLog.Stat.SYNCED: [4, 15]})
	var found: Array[Dictionary] = CrewAwards.pick(log, PackedInt32Array([0, 1]), 1)
	assert_int(found[0]["award"]).is_equal(CrewAwards.Award.METRONOME)
	assert_int(found[0]["slot"]).is_equal(1)
	assert_int(found[0]["count"]).is_equal(75)
	var even: CrewLog = _log(2, {CrewLog.Stat.SWIMS: [1, 1]})
	var tie: Array[Dictionary] = CrewAwards.pick(even, PackedInt32Array([0, 1]))
	assert_int(tie[0]["slot"]).is_equal(0)


func test_alone_there_is_no_tourist_and_no_engine_room_and_away_players_get_nothing() -> void:
	var log: CrewLog = _log(2, {CrewLog.Stat.STROKES: [50, 0], CrewLog.Stat.CARRIED: [3, 0]})
	assert_array(CrewAwards.pick(log, PackedInt32Array([0]))).is_empty()
	var found: Array[Dictionary] = CrewAwards.pick(log, PackedInt32Array([0, 1]))
	assert_array(_awards(found)).contains_exactly(
		[CrewAwards.Award.ENGINE, CrewAwards.Award.PORTER, CrewAwards.Award.TOURIST]
	)
	assert_array(CrewAwards.pick(CrewLog.new(2), PackedInt32Array([0, 1]))).is_empty()


func test_a_leg_counts_strokes_sync_and_swims_per_player_and_the_voyage_adds_legs() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 2, 5)
	var pilots: Array[AutoPilot] = [AutoPilot.new(0, 3, 0.0), AutoPilot.new(1, 4, 0.0)]
	var inputs: Array[PlayerInput] = SimFixtures.inputs(2)
	var guard: int = 0
	while voyage.phase == VoyageSim.Phase.LEG and guard < 30000:
		guard += 1
		for slot: int in 2:
			inputs[slot] = pilots[slot].step(voyage.leg)
		voyage.step(inputs)
	var leg: CrewLog = voyage.leg_crew
	assert_int(leg.player_count()).is_equal(2)
	for slot: int in 2:
		assert_int(leg.count(CrewLog.Stat.STROKES, slot)).is_greater(10)
		assert_int(leg.count(CrewLog.Stat.SYNCED, slot)).is_less_equal(
			leg.count(CrewLog.Stat.STROKES, slot)
		)
	var carried: int = leg.count(CrewLog.Stat.CARRIED, 0) + leg.count(CrewLog.Stat.CARRIED, 1)
	assert_int(carried).is_greater(0)
	assert_int(voyage.voyage_crew.count(CrewLog.Stat.STROKES, 0)).is_equal(
		leg.count(CrewLog.Stat.STROKES, 0)
	)
	var state: Dictionary = VoyageState.build(voyage, [], [])
	var sent: CrewLog = CrewLog.from_dict(VoyageState.dictionary(state, "crew_leg"))
	assert_int(sent.count(CrewLog.Stat.STROKES, 1)).is_equal(leg.count(CrewLog.Stat.STROKES, 1))
	assert_int(NetWire.PROTOCOL).is_equal(14)


func test_a_swim_and_a_pull_are_written_to_the_right_player() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), 2)
	var splash: SimEvent = SimEvent.create(SimEvent.Type.SPLASH, 1, 1.0, Vector2.ZERO)
	var pull: SimEvent = SimEvent.create(SimEvent.Type.PULL, 1, 0.0, Vector2.ZERO)
	leg.crew.events.append(splash)
	leg.crew.events.append(pull)
	leg.step(SimFixtures.inputs(2))
	assert_int(leg.crew_log.count(CrewLog.Stat.SWIMS, 1)).is_equal(1)
	assert_int(leg.crew_log.count(CrewLog.Stat.PULLS, 0)).is_equal(1)
	assert_int(leg.crew_log.count(CrewLog.Stat.PULLS, 1)).is_equal(0)


func test_the_panel_waits_for_the_arrival_and_a_guest_for_the_end_on_screen() -> void:
	var hold: ArrivalHold = ArrivalHold.new()
	var leg: int = VoyageSim.Phase.LEG
	assert_bool(hold.hold(VoyageSim.Phase.SHOP, VoyageSim.Phase.RESULT, true, false)).is_false()
	assert_bool(hold.hold(VoyageSim.Phase.RESULT, leg, false, false)).is_false()
	assert_bool(hold.hold(VoyageSim.Phase.RESULT, leg, true, false)).is_true()
	assert_int(hold.due(ArrivalHold.SECONDS * 0.5, false, true)).is_equal(-1)
	assert_int(hold.due(ArrivalHold.SECONDS, false, true)).is_equal(VoyageSim.Phase.RESULT)
	assert_bool(hold.is_holding()).is_false()
	# A guest got the news before the picture: it waits for the end on screen, then a moment.
	assert_bool(hold.hold(VoyageSim.Phase.ENDED, leg, false, true)).is_true()
	assert_int(hold.due(0.5, false, false)).is_equal(-1)
	assert_int(hold.due(0.1, true, true)).is_equal(-1)
	assert_int(hold.due(ArrivalHold.SECONDS, false, true)).is_equal(VoyageSim.Phase.ENDED)
	# It never waits for ever.
	assert_bool(hold.hold(VoyageSim.Phase.ENDED, leg, false, true)).is_true()
	assert_int(hold.due(ArrivalHold.WAIT + 0.1, false, false)).is_equal(VoyageSim.Phase.ENDED)


func test_the_crew_panel_names_who_is_not_ready_and_the_headline_follows_the_cargo() -> void:
	var state: Dictionary = {
		"names": ["Anna", "Bob", "Cyril"], "ready": [1, 0, 0], "away": [0, 0, 1]
	}
	assert_str(GamePanel.waiting_names(state)).is_equal("Bob")
	state["ready"] = [1, 1, 0]
	assert_str(GamePanel.waiting_names(state)).is_empty()
	assert_str(GamePanel.waiting_names({"names": ["Anna"], "ready": [0]})).is_empty()
	var result: LegResult = LegResult.new()
	result.loaded = 6
	result.delivered = 6
	assert_str(ResultPanel.title_key(result)).is_equal("RESULT_TITLE_ALL")
	result.delivered = 3
	assert_str(ResultPanel.title_key(result)).is_equal("RESULT_TITLE")
	result.delivered = 2
	assert_str(ResultPanel.title_key(result)).is_equal("RESULT_TITLE_FEW")


func test_the_end_of_a_won_voyage_does_not_praise_a_lost_cargo() -> void:
	var result: LegResult = LegResult.new()
	result.loaded = 8
	result.delivered = 1
	assert_str(EndPanel.reason_key(true, false, result)).is_equal("END_WON_FEW_TEXT")
	result.delivered = 5
	assert_str(EndPanel.reason_key(true, false, result)).is_equal("END_WON_TEXT")
	assert_str(EndPanel.reason_key(true, true, result)).is_equal("END_DEMO_TEXT")
	result.outcome = LegResult.Outcome.SUNK
	assert_str(EndPanel.reason_key(false, false, result)).is_equal("END_SUNK_TEXT")
	result.outcome = LegResult.Outcome.LATE
	assert_str(EndPanel.reason_key(false, false, result)).is_equal("END_LATE_TEXT")


func test_the_pause_menu_says_where_the_crew_is() -> void:
	assert_array(Array(PauseMenu.describe({}))).is_empty()
	var voyage: VoyageSim = VoyageSim.create(5, 1, 9, 0, 0, DifficultyDefs.Level.WILD)
	voyage.leg_index = 3
	voyage.contract = "pirouette"
	var lines: PackedStringArray = PauseMenu.describe(VoyageState.build(voyage, [], []))
	assert_int(lines.size()).is_equal(2)
	assert_str(lines[0]).contains(TranslationServer.translate(RiverDefs.name_key(5)))
	assert_str(lines[0]).contains("4")
	assert_str(lines[0]).contains(TranslationServer.translate(DifficultyDefs.name_key(2)))
	assert_str(lines[1]).contains(TranslationServer.translate(ContractDefs.name_key("pirouette")))


func test_a_poor_beat_is_no_metronome() -> void:
	var log: CrewLog = _log(1, {CrewLog.Stat.STROKES: [20], CrewLog.Stat.SYNCED: [5]})
	assert_array(CrewAwards.pick(log, PackedInt32Array([0]))).is_empty()


func test_the_result_panel_has_no_award_column_without_awards() -> void:
	var voyage: VoyageSim = VoyageSim.new(0, 2, 5)
	var state: Dictionary = VoyageState.build(voyage, [], ["Anna", "Bob"])
	var plain: ResultPanel = auto_free(ResultPanel.new())
	plain.setup(state)
	assert_object(plain.find_child("Side", true, false)).is_null()
	var log: CrewLog = _log(2, {CrewLog.Stat.SWIMS: [0, 2]})
	state["crew_leg"] = log.to_dict()
	var named: ResultPanel = auto_free(ResultPanel.new())
	named.setup(state)
	assert_object(named.find_child("Side", true, false)).is_not_null()
	var row: Control = named.find_child("Award0", true, false)
	assert_object(row).is_not_null()
	assert_float(row.modulate.a).is_equal(1.0)


## Alone the metronome used to win after every leg.
func test_somebody_alone_gets_an_award_about_the_leg() -> void:
	var log: CrewLog = CrewLog.new(1)
	var leg: LegResult = LegResult.new()
	assert_array(CrewAwards.pick_alone(log, 0, leg)).is_empty()
	leg.loaded = 6
	leg.delivered = 6
	leg.ducklings = 3
	leg.seconds = 90.0
	var first: Dictionary = CrewAwards.pick_alone(log, 0, leg)[0]
	leg.seconds = 91.0
	var second: Dictionary = CrewAwards.pick_alone(log, 0, leg)[0]
	assert_int(first["award"]).is_equal(CrewAwards.Award.DUCK_PARENT)
	assert_int(first["count"]).is_equal(3)
	assert_int(second["award"]).is_equal(CrewAwards.Award.SAFE_HANDS)
	leg.delivered = 1
	leg.ducklings = 0
	leg.seconds = 200.0
	leg.time_bonus = 5
	assert_int(CrewAwards.pick_alone(log, 0, leg).size()).is_equal(1)
	leg.time_bonus = 0
	var seen: Array[int] = []
	for more: int in 2:
		leg.seconds += 1.0
		seen.append(CrewAwards.pick_alone(log, 0, leg)[0]["award"])
	assert_array(seen).contains([CrewAwards.Award.LIGHT_LOAD, CrewAwards.Award.SLOW_BOAT])
	assert_int(CrewAwards.TITLE_KEYS.size()).is_equal(CrewAwards.Award.size())
	assert_int(CrewAwards.DETAIL_KEYS.size()).is_equal(CrewAwards.Award.size())
