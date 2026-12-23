extends GdUnitTestSuite
## Every leg has one thing people remember: each has a name and a sound to it, stands where the
## boat passes, and plays the same for everybody.

const STEP: float = 1.0 / 30.0


func _river(river: int, leg: int, seed_value: int = 4242) -> River:
	return RiverGen.generate(river, leg, seed_value)


func test_every_leg_has_a_wonder_of_its_own_with_a_name() -> void:
	assert_int(LegWonders.IDS.size()).is_equal(RiverDefs.count() * RiverDefs.LEGS_PER_RIVER)
	var seen: Dictionary[String, bool] = {}
	for river: int in RiverDefs.count():
		for leg: int in RiverDefs.LEGS_PER_RIVER:
			var id: String = LegWonders.of(river, leg)
			assert_bool(seen.has(id)).is_false()
			seen[id] = true
			var key: String = LegWonders.name_key(river, leg)
			assert_str(tr(key)).is_not_equal(key)


func test_it_stands_on_the_way_and_clear_of_bridges_and_falls() -> void:
	for river: int in RiverDefs.count():
		for leg: int in RiverDefs.LEGS_PER_RIVER:
			for seed_value: int in [4242, 7, 991]:
				var data: River = _river(river, leg, seed_value)
				var y: float = LegWonders.place(data)
				var id: String = LegWonders.of(river, leg)
				assert_float(y).override_failure_message(id).is_between(20.0, data.finish_y())
				if not LegWonders.is_span(data):
					continue
				for bridge: float in data.bridges:
					assert_float(absf(bridge - y)).override_failure_message(id).is_greater(4.0)
				for fall: float in data.falls:
					assert_float(absf(fall - y)).override_failure_message(id).is_greater(4.0)


func test_no_tree_grows_into_what_goes_over_the_river() -> void:
	var data: River = _river(2, 0)
	assert_bool(LegWonders.is_span(data)).is_true()
	var y: float = LegWonders.place(data)
	assert_bool(LegWonders.is_built_on(data, 3.0, y)).is_true()
	assert_bool(LegWonders.is_built_on(data, 3.0, y + 40.0)).is_false()
	assert_bool(LegWonders.is_built_on(data, 40.0, y)).is_false()


## The whole show of every wonder, from far before it to far behind it.
func test_every_wonder_plays_when_the_boat_comes() -> void:
	var known: Dictionary[StringName, Callable] = WonderSynth.makers()
	for river: int in RiverDefs.count():
		for leg: int in RiverDefs.LEGS_PER_RIVER:
			var data: River = _river(river, leg)
			var scenery: RiverScenery = auto_free(RiverScenery.new())
			add_child(scenery)
			scenery.build(data)
			var wonder: LegWonder = scenery.wonder
			var id: String = LegWonders.of(river, leg)
			assert_object(wonder).override_failure_message(id).is_not_null()
			var heard: Array[StringName] = []
			wonder.sounded.connect(
				func(sound: StringName, _spread: float) -> void: heard.append(sound)
			)
			var snapshot: LegSnapshot = LegSnapshot.new()
			snapshot.phase = LegSim.Phase.RIVER
			snapshot.boat_velocity = Vector2(0.0, 6.0)
			var y: float = wonder.place() - 70.0
			assert_float(wonder.age()).is_less(0.0)
			while y < wonder.place() + 60.0:
				snapshot.boat_position = Vector2(data.center_at(y), y)
				wonder.update(snapshot, RiverScenery.to_world(data, snapshot.boat_position), STEP)
				y += 6.0 * STEP
			assert_float(wonder.age()).override_failure_message(id).is_greater(3.0)
			for sound: StringName in heard:
				var there: bool = known.has(sound) or Audio.has_sound(sound)
				assert_bool(there).override_failure_message("%s: %s" % [id, sound]).is_true()
			remove_child(scenery)


func test_nothing_over_the_river_hangs_into_the_camera() -> void:
	for id: Vector2i in [Vector2i(0, 3), Vector2i(2, 0), Vector2i(2, 1), Vector2i(3, 2)]:
		var data: River = _river(id.x, id.y)
		var y: float = LegWonders.place(data)
		assert_float(RiverScenery.surface_height(data, y)).is_less(1.0)
	assert_float(SpanKit.CLEAR).is_greater(9.0)
