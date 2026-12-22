extends GdUnitTestSuite
## A rock missed by a hand is noticed once, a wide berth and a bump are not.

const FRAME: float = 1.0 / 30.0


## Drives a boat straight past one rock with so much room and counts the close ones.
func _pass(room: float, speed: float = 4.0, bump: bool = false) -> int:
	var river: River = River.new()
	river.rocks = PackedVector3Array([Vector3(0.0, 40.0, 1.0)])
	var watcher: NearMiss = NearMiss.new()
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.phase = LegSim.Phase.RIVER
	snapshot.boat_velocity = Vector2(0.0, speed)
	var count: int = 0
	for step: int in 400:
		snapshot.boat_position = Vector2(
			1.0 + BoatSim.HULL_RADIUS + room, 28.0 + float(step) * FRAME * speed
		)
		if bump and step == 90:
			watcher.bumped()
		if watcher.watch(river, snapshot, FRAME) != Vector2.INF:
			count += 1
	return count


func test_a_close_one_counts_once() -> void:
	assert_int(_pass(0.3)).is_equal(1)


func test_room_enough_is_nothing_to_talk_about() -> void:
	assert_int(_pass(1.5)).is_equal(0)


func test_a_slow_boat_scares_nobody() -> void:
	assert_int(_pass(0.3, 1.5)).is_equal(0)


func test_after_a_bump_there_was_no_miss() -> void:
	assert_int(_pass(0.3, 4.0, true)).is_equal(0)
