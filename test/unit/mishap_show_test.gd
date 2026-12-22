extends GdUnitTestSuite
## What a mishap looks like: somebody thrown off the bench, a crate that takes its time to
## leave, and a camera that stands still through all of it.

const FRAME: float = 1.0 / 60.0


func test_a_crate_that_leaves_flies_longer_and_lands_where_it_should() -> void:
	var hop: Hop = Hop.new()
	var goal: Vector3 = Vector3(3.0, 0.0, 0.0)
	hop.move(0, Vector3.ZERO, Vector3.ZERO, 1.0, FRAME)
	var at: Vector3 = Vector3.ZERO
	var high: float = 0.0
	var frames: int = 0
	while frames < 200:
		at = hop.move(1, at, goal, 3.0, FRAME, 2.0)
		high = maxf(high, at.y)
		frames += 1
		if not hop.is_flying():
			break
	assert_float(float(frames) * FRAME).is_equal_approx(Hop.SECONDS * 2.0, 0.05)
	assert_float(high).is_greater(2.8)
	assert_bool(at.is_equal_approx(goal)).is_true()


func test_a_knock_throws_the_rower_up_and_back_down() -> void:
	var rower: CharacterModel = auto_free(CharacterModel.new())
	add_child(rower)
	rower.build(0, "", false)
	for step: int in 30:
		rower.pose(CrewMember.State.SEATED, 0.0, false, false, false, FRAME)
	rower.toss(0.6)
	rower.pose(CrewMember.State.SEATED, 0.0, false, false, false, FRAME)
	assert_int(rower.mood()).is_equal(FaceModel.Mood.PANIC)
	for step: int in 60:
		rower.pose(CrewMember.State.SEATED, 0.0, false, false, false, FRAME)
	assert_int(rower.mood()).is_not_equal(FaceModel.Mood.PANIC)


func test_somebody_who_flinches_grins_afterwards() -> void:
	var rower: CharacterModel = auto_free(CharacterModel.new())
	add_child(rower)
	rower.build(1, "", false)
	rower.flinch(Vector3(4.0, 0.0, 0.0))
	rower.pose(CrewMember.State.SEATED, 0.0, false, false, false, FRAME)
	assert_int(rower.mood()).is_equal(FaceModel.Mood.PANIC)
	for step: int in 90:
		rower.pose(CrewMember.State.SEATED, 0.0, false, false, false, FRAME)
	assert_int(rower.mood()).is_equal(FaceModel.Mood.CHEER)


## A crew that rows badly takes a leg with rocks, rapids and falls: the picture stays calm. The
## limits are far above what the camera does and far below what makes people sick.
func test_the_picture_stays_calm_on_a_rough_leg() -> void:
	var voyage: VoyageSim = VoyageSim.new(3, 1, 4242)
	voyage.leg_index = 3
	voyage.start_leg()
	var leg: LegSim = voyage.leg
	assert_bool(leg.river.falls.is_empty()).is_false()
	var pilot: AutoPilot = AutoPilot.new(0, 14, 0.3)
	pilot.style = AutoPilot.Style.CHAOS
	var camera: RiverCamera = auto_free(RiverCamera.new())
	add_child(camera)
	var snapshot: LegSnapshot = LegSnapshot.new()
	var none: Array[SimEvent] = []
	var tilt: float = 0.0
	var turn: float = 0.0
	var last: Vector3 = Vector3.ZERO
	var knocks: int = 0
	var frames: int = 0
	while not leg.is_done():
		leg.step([pilot.step(leg)])
		for event: SimEvent in leg.events:
			knocks += 1 if event.type == SimEvent.Type.BUMP else 0
		snapshot.capture(leg, none, 0)
		# The boat rides high waves the whole way.
		var wave: float = 0.35 * sin(float(leg.tick) * 0.4)
		var boat: Vector3 = RiverScenery.to_world(leg.river, snapshot.boat_position, wave)
		camera.follow(leg.river, snapshot, boat, BoatSim.DT)
		var now: Vector3 = camera.rotation
		frames += 1
		if frames > 2:
			tilt = maxf(tilt, absf(angle_difference(last.x, now.x)) / BoatSim.DT)
			turn = maxf(turn, absf(angle_difference(last.y, now.y)) / BoatSim.DT)
		last = now
		assert_float(now.z).is_equal_approx(0.0, 0.0001)
	assert_int(knocks).is_greater(5)
	# Degrees per second.
	assert_float(rad_to_deg(tilt)).is_less(24.0)
	assert_float(rad_to_deg(turn)).is_less(40.0)


## A boat that hangs about under a fall: the camera swung back through the boulders of the lip.
func test_the_camera_passes_over_the_lip_of_a_fall() -> void:
	var river: River = River.new()
	for seed_value: int in range(1, 30):
		river = RiverGen.generate(0, 3, seed_value)
		if not river.falls.is_empty():
			break
	assert_bool(river.falls.is_empty()).is_false()
	var lip: float = river.falls[0]
	var camera: RiverCamera = auto_free(RiverCamera.new())
	add_child(camera)
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.phase = LegSim.Phase.RIVER
	var least: float = INF
	for step: int in 240:
		var y: float = lip - 4.0 + minf(float(step) * 0.1, 8.0)
		snapshot.boat_position = Vector2(river.center_at(y), y)
		snapshot.air_ticks = 5 if y > lip and y < lip + 2.0 else 0
		camera.follow(river, snapshot, RiverScenery.to_world(river, snapshot.boat_position), FRAME)
		var place: float = -camera.position.z
		if y > lip + 2.0 and place < lip + 1.0:
			least = minf(least, camera.position.y - RiverScenery.surface_height(river, lip - 1.0))
	# The highest boulder at a lip stands 2.1 m over the water.
	assert_float(least).is_greater(2.1)
	assert_float(least).is_less(INF)
