extends GdUnitTestSuite
## The scene of a waterfall: somebody sees it, everybody does, the boat hangs, it drops, it lands.
## And what the hull does under a stroke.

const FRAME: float = 1.0 / 60.0


func _leg() -> LegSim:
	var voyage: VoyageSim = VoyageSim.new(3, 1, 4242)
	voyage.leg_index = 3
	voyage.start_leg()
	return voyage.leg


func test_a_fall_is_told_from_the_first_look_to_the_pool() -> void:
	var leg: LegSim = _leg()
	var show: FallShow = FallShow.new()
	show.begin(leg.river)
	var beats: Array[int] = []
	show.beat.connect(func(which: FallShow.Beat) -> void: beats.append(which))
	var pilot: AutoPilot = AutoPilot.new(0, 7, 0.08)
	var snapshot: LegSnapshot = LegSnapshot.new()
	var none: Array[SimEvent] = []
	var fall: float = leg.river.falls[0]
	while not leg.is_done() and leg.boat.position.y < fall + 25.0:
		leg.step([pilot.step(leg)])
		snapshot.capture(leg, none, 0)
		show.update(snapshot, BoatSim.DT)
	var story: Array[int] = [
		FallShow.Beat.EDGE, FallShow.Beat.PLUNGE, FallShow.Beat.POOL, FallShow.Beat.ALIVE
	]
	var from: int = beats.find(FallShow.Beat.EDGE)
	assert_int(from).is_greater(0)
	assert_array(beats.slice(from, from + 4)).is_equal(story)
	assert_int(beats[from - 1]).is_equal(FallShow.Beat.ALL_SEE)


func test_the_boat_hangs_over_the_edge_and_then_drops_all_the_way() -> void:
	assert_float(FallShow.height_at(0.0, 8.0)).is_equal_approx(0.0, 0.001)
	assert_float(FallShow.height_at(FallShow.HANG, 8.0)).is_greater(0.3)
	assert_float(FallShow.height_at(1.0, 8.0)).is_equal_approx(-8.0, 0.01)
	var last: float = 1.0
	for step: int in 20:
		var part: float = lerpf(FallShow.HANG, 1.0, float(step) / 19.0)
		assert_float(FallShow.height_at(part, 8.0)).is_less_equal(last)
		last = FallShow.height_at(part, 8.0)


## The jerk is what a guest feels long before the host has answered: most of it in 100 ms, and
## it always comes back, so what is drawn never drifts away from the rules.
func test_a_stroke_is_felt_at_once_and_leaves_nothing_behind() -> void:
	var leg: LegSim = _leg()
	var none: Array[SimEvent] = []
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.capture(leg, none, 0)
	var ride: BoatRide = BoatRide.new()
	ride.pose(leg.river, snapshot, FRAME)
	ride.stroke(0, true, true)
	for step: int in 6:
		ride.pose(leg.river, snapshot, FRAME)
	assert_float(ride.jerk()).is_greater(BoatRide.JERK * 0.55)
	assert_float(ride.place.origin.distance_to(ride.anchor)).is_greater(0.08)
	for step: int in 20:
		ride.stroke(step % 4, true, true)
		ride.pose(leg.river, snapshot, FRAME)
	assert_float(ride.jerk()).is_less_equal(BoatRide.JERK_MOST)
	for step: int in 180:
		ride.pose(leg.river, snapshot, FRAME)
	assert_float(absf(ride.jerk())).is_less(0.005)


func test_scenery_gets_the_veil_and_the_crew_does_not() -> void:
	var bank: Node3D = auto_free(Node3D.new())
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.box(tool, Vector3.ZERO, Vector3.ONE, Color.WHITE)
	var stone: MeshInstance3D = MeshKit.instance(tool)
	bank.add_child(stone)
	var hazard: MeshInstance3D = MeshInstance3D.new()
	hazard.mesh = stone.mesh
	hazard.add_to_group(Veil.KEEP)
	bank.add_child(hazard)
	Veil.cover(bank)
	assert_object(hazard.material_override).is_null()
	assert_object(stone.material_override).is_same(Veil.solid())
	assert_str(Veil.solid().shader.code).contains("#define VEIL")
	assert_object(MeshKit.solid().shader).is_same(MeshKit.SOLID)


func test_a_crew_is_built_from_the_same_meshes_again() -> void:
	var made: Array[CharacterModel] = []
	for turn: int in 2:
		var rower: CharacterModel = auto_free(CharacterModel.new())
		add_child(rower)
		rower.build(0, "sailor", false)
		made.append(rower)
	var one: Array[Node] = made[0].find_children("*", "MeshInstance3D", true, false)
	var two: Array[Node] = made[1].find_children("*", "MeshInstance3D", true, false)
	assert_int(one.size()).is_equal(two.size())
	var shared: int = 0
	for index: int in one.size():
		if (one[index] as MeshInstance3D).mesh == (two[index] as MeshInstance3D).mesh:
			shared += 1
	assert_int(shared).is_greater(20)
