extends GdUnitTestSuite
## Headless balance check: seeded AutoPilot crews play whole voyages. The numbers must
## stay inside sane bounds, so a tuning change that breaks the game fails here.

const RUNS: int = 6


func _voyage(river: int, players: int, seed_value: int, sloppy: float) -> Dictionary:
	var voyage: VoyageSim = VoyageSim.create(river, players, seed_value)
	# These crews row: no errands, and nobody to sit in the court.
	voyage.fault.is_on = false
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = SimFixtures.inputs(players)
	for slot: int in players:
		pilots.append(AutoPilot.new(slot, seed_value, sloppy))
	var seconds: PackedFloat32Array = PackedFloat32Array()
	var pays: PackedInt32Array = PackedInt32Array()
	var guard: int = 0
	while voyage.phase != VoyageSim.Phase.ENDED and guard < 400000:
		guard += 1
		if voyage.phase == VoyageSim.Phase.LEG:
			for slot: int in players:
				inputs[slot] = pilots[slot].step(voyage.leg)
			voyage.step(inputs)
			if voyage.phase != VoyageSim.Phase.LEG:
				seconds.append(voyage.last_result.seconds)
				pays.append(voyage.last_result.total())
		else:
			for id: String in ["repair", "tinker", "fisher"]:
				voyage.buy(id)
			for slot: int in players:
				voyage.set_ready(slot)
	return {"voyage": voyage, "seconds": seconds, "pays": pays}


func test_solo_crews_win_the_first_river_most_of_the_time() -> void:
	var wins: int = 0
	var earned: int = 0
	for run: int in RUNS:
		var played: Dictionary = _voyage(0, 1, 500 + run, 0.1)
		var voyage: VoyageSim = played["voyage"]
		var seconds: PackedFloat32Array = played["seconds"]
		var pays: PackedInt32Array = played["pays"]
		wins += 1 if voyage.won else 0
		earned += voyage.earned
		for leg: int in seconds.size():
			# A leg is a couple of minutes, never a blink and never a slog.
			assert_float(seconds[leg]).is_between(45.0, 330.0)
			assert_int(pays[leg]).is_between(0, 520)
		if voyage.won:
			assert_int(seconds.size()).is_equal(4)
			# A whole voyage is 6 to 16 minutes of river time.
			var total: float = 0.0
			for value: float in seconds:
				total += value
			assert_float(total).is_between(360.0, 960.0)
			# The first payout arrives well inside five minutes.
			assert_float(seconds[0]).is_less(200.0)
			assert_int(pays[0]).is_greater(50)
	assert_int(wins).is_greater_equal(RUNS - 1)
	# Coins of a voyage buy a good part of the boatyard, not all of it twice.
	var average: int = earned / RUNS
	assert_int(average).is_between(450, 1300)


func test_the_boatyard_cannot_be_bought_out_in_one_leg() -> void:
	var everything: int = 0
	for id: String in ShopCatalog.offers(KitDefs.pack(KitDefs.FIRST)):
		for level: int in range(1 if ShopCatalog.is_kit(id) else 0, ShopCatalog.max_level(id)):
			everything += ShopCatalog.cost(id, level)
	# Both kits to the end and two ducks, against 50 to 300 a leg.
	assert_int(everything).is_greater(1100)
	var cheapest: int = 9999
	for id: String in ShopCatalog.IDS:
		cheapest = mini(cheapest, ShopCatalog.cost(id, 1))
	assert_int(cheapest).is_less(60)


func test_full_crews_finish_too() -> void:
	var wins: int = 0
	for run: int in 3:
		var played: Dictionary = _voyage(0, 4, 800 + run, 0.15)
		var voyage: VoyageSim = played["voyage"]
		wins += 1 if voyage.won else 0
		assert_int(voyage.loaded).is_greater(8)
	assert_int(wins).is_greater_equal(2)


func test_harder_rivers_cost_more_cargo_and_hull() -> void:
	var lost_easy: int = 0
	var lost_hard: int = 0
	for run: int in 4:
		var easy: VoyageSim = _voyage(0, 2, 900 + run, 0.2)["voyage"]
		var hard: VoyageSim = _voyage(2, 2, 900 + run, 0.2)["voyage"]
		lost_easy += easy.loaded - easy.delivered
		lost_hard += hard.loaded - hard.delivered
		assert_int(hard.earned).is_greater(0)
	assert_int(lost_hard).is_greater_equal(lost_easy)


func test_a_careless_crew_loses_more_than_a_careful_one() -> void:
	var careful: int = 0
	var careless: int = 0
	# Ten voyages: over four the luck of one river weighs more than the care of the crew.
	for run: int in 10:
		var good: VoyageSim = _voyage(1, 2, 300 + run, 0.0)["voyage"]
		var bad: VoyageSim = _voyage(1, 2, 300 + run, 0.6)["voyage"]
		careful += good.earned
		careless += bad.earned
	assert_int(careful).is_greater(careless)


func _trial(river: int, players: int, style: AutoPilot.Style) -> CrewTrial:
	var trial: CrewTrial = CrewTrial.new()
	for run: int in RUNS:
		trial.play(river, players, 1000 + run, style, 0.1)
	return trial


## The whole joke of the game in numbers: a crew that rows together flies, a crew that
## does not spins, bumps and loses cargo, but usually still arrives.
func test_a_coordinated_crew_beats_a_chaotic_one() -> void:
	for players: int in [2, 4]:
		var together: CrewTrial = _trial(0, players, AutoPilot.Style.TOGETHER)
		var chaos: CrewTrial = _trial(0, players, AutoPilot.Style.CHAOS)
		assert_int(together.won).is_equal(RUNS)
		assert_int(chaos.won).is_greater_equal(RUNS / 2)
		assert_float(together.sync_share()).is_greater(0.8)
		assert_float(chaos.sync_share()).is_less(0.6)
		assert_float(chaos.per_leg(chaos.bumps)).is_greater(together.per_leg(together.bumps) * 2.0)
		assert_float(chaos.sideways_share()).is_greater(together.sideways_share() + 0.02)
		assert_float(chaos.lost_share()).is_greater(together.lost_share() + 0.05)
		assert_float(together.speed()).is_greater(chaos.speed() * 1.2)
		assert_float(float(together.earned)).is_greater(float(chaos.earned) * 1.5)


func test_solo_with_a_duck_does_not_max_the_sync_bonus() -> void:
	var solo: CrewTrial = _trial(0, 1, AutoPilot.Style.NORMAL)
	var pair: CrewTrial = _trial(0, 2, AutoPilot.Style.TOGETHER)
	var cap: float = float(LegScoring.SYNC_BONUS_CAP)
	assert_float(solo.per_leg(solo.sync_bonus)).is_between(cap * 0.3, cap * 0.85)
	assert_float(pair.per_leg(pair.sync_bonus)).is_greater(solo.per_leg(solo.sync_bonus))


func test_a_lone_rower_gets_down_the_second_river() -> void:
	var trial: CrewTrial = CrewTrial.new()
	for run: int in 3:
		trial.play(1, 1, 700 + run, AutoPilot.Style.NORMAL, 0.1)
	assert_int(trial.won).override_failure_message(trial.report()).is_greater_equal(2)
	assert_float(trial.per_leg(trial.bumps)).is_less(20.0)


func test_in_the_fog_a_crew_that_talks_hits_far_less() -> void:
	var talking: CrewTrial = CrewTrial.new()
	var silent: CrewTrial = CrewTrial.new()
	silent.talks = false
	for run: int in 2:
		talking.play(1, 2, 800 + run, AutoPilot.Style.NORMAL, 0.1)
		silent.play(1, 2, 800 + run, AutoPilot.Style.NORMAL, 0.1)
	var message: String = "talking: %s\nsilent: %s" % [talking.report(), silent.report()]
	var quiet: float = silent.per_leg(silent.bumps)
	assert_float(quiet).override_failure_message(message).is_greater(
		talking.per_leg(talking.bumps) * 2.5
	)
	assert_int(talking.won).override_failure_message(message).is_equal(2)


## The new rivers are hard by their rule, not impossible: a careful pair gets down most of the
## time, and floes and whirlpools are hit only now and then.
func test_careful_pairs_get_down_the_ice_and_the_whirlpools() -> void:
	for id: String in ["floes", "whirls"]:
		var river: int = RiverDefs.index_of(id)
		var wins: int = 0
		var floes: int = 0
		for run: int in 3:
			var played: Dictionary = _voyage(river, 2, 900 + run, 0.05)
			var voyage: VoyageSim = played["voyage"]
			var seconds: PackedFloat32Array = played["seconds"]
			wins += 1 if voyage.won else 0
			floes += Loose.number(voyage.tally, "floe_hits")
			for value: float in seconds:
				assert_float(value).is_between(45.0, 360.0)
			# Ice is about rhythm, not about waiting: every Icebell leg stays well under
			# four minutes, the last one about three at most.
			if id == "floes" and voyage.won:
				for value: float in seconds:
					assert_float(value).is_less(230.0)
				assert_float(seconds[seconds.size() - 1]).is_less(195.0)
		assert_int(wins).is_greater_equal(2)
		assert_int(floes).is_less(40)


## The first boat a crew earns. It turns with every stroke, and still "crates sit tight" has to be
## true: until 0.15.0 it brought one crate in six home when somebody rowed it alone.
func test_the_washtub_brings_half_of_its_crates_home() -> void:
	var delivered: int = 0
	var loaded: int = 0
	for seed_value: int in [4242, 7]:
		var tub: int = HullDefs.index_of("tub")
		var voyage: VoyageSim = VoyageSim.create(0, 1, seed_value, 0, tub)
		voyage.fault.is_on = false
		var pilot: AutoPilot = AutoPilot.new(0, seed_value, 0.12)
		while voyage.phase != VoyageSim.Phase.ENDED:
			if voyage.phase == VoyageSim.Phase.LEG:
				voyage.step([pilot.step(voyage.leg)])
			else:
				voyage.set_ready(0)
		delivered += voyage.delivered
		loaded += voyage.loaded
	assert_int(delivered * 100).is_greater(loaded * 45)
