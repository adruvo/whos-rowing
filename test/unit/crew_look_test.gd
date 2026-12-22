extends GdUnitTestSuite
## Arms that hold what they reach for, walls of a gorge, medals of the logbook.


func _limb() -> LimbRig:
	var limb: LimbRig = auto_free(LimbRig.new())
	var meshes: Array[MeshInstance3D] = [
		MeshInstance3D.new(), MeshInstance3D.new(), MeshInstance3D.new()
	]
	limb.setup(Vector3(0.3, 1.0, 0.0), Vector2(0.3, 0.28), meshes)
	return limb


func test_a_hand_is_where_it_was_told_to_be() -> void:
	var limb: LimbRig = _limb()
	for target: Vector3 in [
		Vector3(0.5, 0.8, -0.3), Vector3(0.2, 1.3, -0.2), Vector3(0.6, 0.6, 0.1)
	]:
		limb.solve(target, Vector3(1.0, -0.4, 0.0))
		assert_vector(limb.position + limb.tip.position).is_equal_approx(
			target, Vector3.ONE * 0.001
		)


func test_an_elbow_bends_to_its_side_and_a_far_hand_stops_at_the_reach() -> void:
	var limb: LimbRig = _limb()
	limb.solve(Vector3(0.3, 0.7, -0.2), Vector3.RIGHT)
	assert_float(limb.lower.position.x).is_greater(0.05)
	limb.solve(Vector3(0.3, 1.0, -9.0), Vector3.RIGHT)
	assert_float(limb.tip.position.length()).is_equal_approx(limb.reach(), 0.001)


func test_only_a_river_with_walls_gets_strata() -> void:
	var gorge: int = -1
	for index: int in RiverDefs.count():
		var river: River = RiverGen.generate(index, RiverDefs.leg_count(index) - 1, 11)
		var scenery: RiverScenery = auto_free(RiverScenery.new())
		add_child(scenery)
		scenery.build(river)
		if scenery.walls != null and scenery.walls.get_child_count() > 0:
			gorge = index
	assert_int(gorge).is_not_equal(-1)


func test_a_medal_is_gold_only_when_it_is_earned() -> void:
	var half: MedalBadge = auto_free(MedalBadge.create(0.5, 0))
	var full: MedalBadge = auto_free(MedalBadge.create(1.0, 7))
	assert_bool(half.is_earned()).is_false()
	assert_bool(full.is_earned()).is_true()
	assert_object(half.ribbon).is_not_equal(full.ribbon)
