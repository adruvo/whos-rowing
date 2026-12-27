extends GdUnitTestSuite
## The line above the river near an island and a pier (ForkHint), and the meshes with the marks and
## pictures (MarkKit, ForkKit).

var _river: River


func _leg(arm: RiverFork.Arm, share: float) -> LegSnapshot:
	for leg: int in range(0, RiverDefs.LEGS_PER_RIVER):
		for seed_value: int in 30:
			var voyage: VoyageSim = VoyageSim.new(3, 2, seed_value)
			voyage.leg_index = leg
			voyage.start_leg()
			var river: River = voyage.leg.river
			for fork: RiverFork in river.forks:
				if fork.side_of(arm) == 0:
					continue
				river.wish = fork.side_of(arm)
				river.side = river.wish
				var y: float = lerpf(fork.start, fork.end, share)
				voyage.leg.phase = LegSim.Phase.RIVER
				voyage.leg.boat.position = Vector2(river.lane_x_at(y), y)
				var picture: LegSnapshot = LegSnapshot.new()
				picture.capture(voyage.leg, [], 0)
				_river = river
				return picture
	return null


func _line(picture: LegSnapshot) -> String:
	var hud: Hud = auto_free(Hud.new())
	add_child(hud)
	return ForkHint.line(hud, _river, picture)


func test_the_sign_is_read_out_before_the_island() -> void:
	var picture: LegSnapshot = _leg(RiverFork.Arm.MILL, 0.0)
	var fork: RiverFork = _river.forks[0]
	picture.boat_position = Vector2(_river.center_at(fork.start - 30.0), fork.start - 30.0)
	var line: String = _line(picture)
	for arm: RiverFork.Arm in [fork.left, fork.right]:
		assert_str(line).contains(tr(RiverFork.picture_key(arm)))


func test_every_arm_that_asks_says_what() -> void:
	assert_str(_line(_leg(RiverFork.Arm.MILL, 0.3))).is_equal(tr("HINT_MILL"))
	assert_str(_line(_leg(RiverFork.Arm.CAVE, 0.4))).is_equal(tr("HINT_CAVE"))
	assert_str(_line(_leg(RiverFork.Arm.CREEK, 0.2))).is_equal(tr("HINT_CREEK"))
	assert_str(_line(_leg(RiverFork.Arm.SHORT_CUT, 0.4))).is_empty()


func test_every_mark_and_every_picture_can_be_drawn() -> void:
	for mark: int in range(1, 4):
		assert_str(tr(MarkKit.key_of(mark))).is_not_equal(MarkKit.key_of(mark))
		var tool: SurfaceTool = MeshKit.begin()
		MarkKit.board(tool, Vector3.ZERO, mark, 1.0)
		assert_int(tool.commit().get_surface_count()).is_equal(1)
	for arm: int in range(1, RiverFork.IDS.size()):
		var tool: SurfaceTool = MeshKit.begin()
		ForkKit.picture(tool, 1.0, arm as RiverFork.Arm)
		assert_int(tool.commit().get_surface_count()).is_equal(1)
