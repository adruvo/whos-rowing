extends GdUnitTestSuite
## The foam behind the boat (WakeFoam): three strips of one mesh that fade.


func test_foam_grows_behind_a_boat_and_fades_when_it_stops() -> void:
	var foam: WakeFoam = auto_free(WakeFoam.new())
	add_child(foam)
	var snapshot: LegSnapshot = LegSnapshot.new()
	snapshot.boat_velocity = Vector2(0.0, 4.0)
	var still: Callable = func(_at: Vector3) -> float: return 0.0
	var mesh: ArrayMesh = foam.mesh as ArrayMesh
	for step: int in 60:
		snapshot.boat_position.y += 4.0 / 30.0
		foam.follow(snapshot, true, still, 1.0 / 30.0)
	assert_int(mesh.get_surface_count()).is_equal(1)
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	assert_int(points.size()).is_greater(3 * 2 * 15)
	assert_int(points.size() % 6).is_equal(0)
	for color: Color in colors:
		assert_bool(color.a >= 0.0 and color.a <= 1.0).is_true()
	for step: int in 150:
		foam.follow(snapshot, false, still, 1.0 / 30.0)
	assert_int(mesh.get_surface_count()).is_equal(0)
