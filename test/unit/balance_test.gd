extends GdUnitTestSuite
## Headless balance check: seeded AutoPilot crews play whole voyages. The numbers must
## stay inside sane bounds, so a tuning change that breaks the game fails here.

const RUNS: int = 6


func _voyage(river: int, players: int, seed_value: int, sloppy: float) -> Dictionary:
	var voyage: VoyageSim = VoyageSim.new(river, players, seed_value)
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
			for id: String in ["high_rails", "repair", "hull_plates", "grippy_deck"]:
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
	for id: String in ShopCatalog.IDS:
		everything += ShopCatalog.cost(id) * maxi(ShopCatalog.max_level(id), 1)
	assert_int(everything).is_greater(1100)
	var cheapest: int = 9999
	for id: String in ShopCatalog.IDS:
		cheapest = mini(cheapest, ShopCatalog.cost(id))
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
	for run: int in 4:
		var good: VoyageSim = _voyage(1, 2, 300 + run, 0.0)["voyage"]
		var bad: VoyageSim = _voyage(1, 2, 300 + run, 0.6)["voyage"]
		careful += good.earned
		careless += bad.earned
	assert_int(careful).is_greater(careless)
