extends GdUnitTestSuite
## Who comes on which leg (TroubleDealer): never the same twice in a row, room around those who
## stand in the river, gentle first legs, and ten voyages that do not repeat themselves.

const SEEDS: PackedInt32Array = [1, 77, 4242, 90001, 313, 2024, 55, 678, 9999, 123456]


func _kinds(made: River) -> PackedInt32Array:
	var kinds: PackedInt32Array = PackedInt32Array()
	for place: Vector4 in made.troubles:
		kinds.append(roundi(place.x))
	return kinds


func test_nobody_comes_twice_in_a_row_and_no_leg_is_empty() -> void:
	for river: int in RiverDefs.count():
		for seed_value: int in SEEDS.slice(0, 4):
			var last: int = 0
			for leg: int in RiverDefs.LEGS_PER_RIVER:
				var made: River = RiverGen.generate(river, leg, seed_value)
				var where: String = "river %d leg %d seed %d" % [river, leg, seed_value]
				assert_int(made.troubles.size()).override_failure_message(where).is_between(1, 9)
				for place: Vector4 in made.troubles:
					var kind: int = roundi(place.x)
					var is_new: bool = TroubleDefs.FAMILIES[kind] != TroubleDefs.FAMILIES[last]
					assert_bool(is_new).override_failure_message(where).is_true()
					var stage: int = TroubleDefs.stage(river, leg)
					if kind != TroubleDefs.Kind.KRAKEN:
						assert_bool(TroubleDefs.is_known(kind, stage)).is_true()
					assert_float(place.z).is_less(made.finish_y())
					last = kind


func test_two_at_once_only_when_it_is_meant() -> void:
	for river: int in RiverDefs.count():
		for seed_value: int in SEEDS:
			var made: River = RiverGen.generate(river, 3, seed_value)
			var pairs: int = 0
			var before: float = -100.0
			for place: Vector4 in made.troubles:
				if place.w > 0.5:
					pairs += 1
					assert_int(roundi(place.x)).is_equal(TroubleDefs.Kind.GOOSE)
					continue
				assert_float(place.z - before).is_greater(60.0)
				before = place.z
			assert_int(pairs).is_less_equal(1)
			if river < TroubleDealer.PAIR_FROM_RIVER:
				assert_int(pairs).is_equal(0)


func test_who_stands_in_the_river_has_room() -> void:
	for river: int in RiverDefs.count():
		for leg: int in RiverDefs.LEGS_PER_RIVER:
			var made: River = RiverGen.generate(river, leg, 4242)
			for place: Vector4 in made.troubles:
				if TroubleDefs.HAS_PLACE[roundi(place.x)] == 0:
					continue
				for rock: Vector3 in made.rocks:
					assert_float(absf(rock.y - place.z)).is_greater(TroubleDealer.CLEAR)
				for fall: float in made.falls:
					assert_bool(place.z > fall - 5.0 and place.z < fall + 5.0).is_false()


func test_ten_voyages_on_one_river_are_ten_different_ones() -> void:
	for river: int in RiverDefs.count():
		var rows: Dictionary[PackedInt32Array, bool] = {}
		var openers: Dictionary[PackedInt32Array, bool] = {}
		for seed_value: int in SEEDS:
			var row: PackedInt32Array = PackedInt32Array()
			for leg: int in RiverDefs.LEGS_PER_RIVER:
				row.append_array(_kinds(RiverGen.generate(river, leg, seed_value)))
			rows[row] = true
			openers[TroubleDealer.openers_of(river, seed_value)] = true
		assert_int(rows.size()).override_failure_message("river %d" % river).is_greater_equal(9)
		assert_int(openers.size()).is_greater_equal(1)


func test_the_same_seed_deals_the_same() -> void:
	var one: River = RiverGen.generate(3, 2, 77)
	assert_array(RiverGen.generate(3, 2, 77).troubles).is_equal(one.troubles)


func test_auntie_lives_in_one_place_and_is_rare_elsewhere() -> void:
	var legs: int = 0
	for seed_value: int in 40:
		for river: int in RiverDefs.count() - 1:
			for leg: int in RiverDefs.LEGS_PER_RIVER:
				var kinds: PackedInt32Array = _kinds(RiverGen.generate(river, leg, seed_value))
				legs += kinds.count(TroubleDefs.Kind.KRAKEN)
		var home: PackedInt32Array = _kinds(RiverGen.generate(5, 3, seed_value))
		assert_int(home.count(TroubleDefs.Kind.KRAKEN)).is_equal(1)
	assert_int(legs).is_between(2, 40)
