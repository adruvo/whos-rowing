extends GdUnitTestSuite
## The parts of the picture that belong to whose fault it was: hats that change heads, the camera
## of the court, the key hint before a prank and the row of the accused.


func _crew(hats: PackedStringArray) -> Array[CharacterModel]:
	var crew: Array[CharacterModel] = []
	for slot: int in hats.size():
		var model: CharacterModel = auto_free(CharacterModel.new())
		add_child(model)
		model.build(slot, hats[slot], false)
		crew.append(model)
	return crew


func test_a_stolen_hat_sits_on_top_of_the_own_one() -> void:
	var hats: PackedStringArray = ["captain", "chef", "none"]
	var crew: Array[CharacterModel] = _crew(hats)
	var rack: HatRack = HatRack.new()
	rack.begin(hats)
	var with_hat: Mesh = crew[1].skull.mesh
	rack.show(PackedByteArray([0, 1, 2]), crew)
	assert_object(crew[1].skull.mesh).is_same(with_hat)
	rack.show(PackedByteArray([0, 0, 2]), crew)
	assert_int(rack.tall(0)).is_equal(2)
	assert_int(rack.tall(1)).is_equal(0)
	assert_object(crew[1].skull.mesh).is_not_same(with_hat)
	rack.show(PackedByteArray([0, 1, 2]), crew)
	assert_int(rack.tall(0)).is_equal(1)
	assert_object(crew[1].skull.mesh).is_same(with_hat)


func test_the_hats_of_the_court_have_a_shape() -> void:
	for hat: String in ["wig", "disguise"]:
		var tool: SurfaceTool = MeshKit.begin()
		CourtHats.add(tool, hat, Vector3.ZERO)
		var mesh: ArrayMesh = MeshKit.commit(tool)
		assert_int(mesh.get_surface_count()).is_equal(1)
		assert_float(mesh.get_aabb().size.x).is_between(0.4, 1.3)


func test_the_key_hint_says_what_grab_would_do_to_a_friend() -> void:
	var leg: LegSim = SimFixtures.leg_on_river(River.new(), 2)
	leg.phase = LegSim.Phase.RIVER
	var me: CrewMember = leg.crew.members[0]
	var friend: CrewMember = leg.crew.members[1]
	me.state = CrewMember.State.STANDING
	friend.state = CrewMember.State.SEATED
	friend.position = Vector2(0.85, -2.5)
	me.position = Vector2(0.0, -2.5)
	me.facing = PI * 0.5
	for crate: CrateState in leg.cargo.crates:
		crate.zone = CrateState.Zone.LOST
	var shown: LegSnapshot = LegSnapshot.new()
	shown.capture(leg, [], 0)
	assert_str(PrankHint.key(shown, 0, "HINT_GRAB")).is_equal("HINT_TAKE_HAT")
	shown.player_hat[1] = 0
	assert_str(PrankHint.key(shown, 0, "HINT_GRAB")).is_equal("HINT_GRAB")
	assert_str(PrankHint.key(shown, 1, "HINT_GRAB")).is_equal("HINT_GRAB")
	shown.player_state[1] = CrewMember.State.STANDING
	assert_str(PrankHint.key(shown, 0, "HINT_GRAB")).is_equal("HINT_THROW")
	me.facing = -PI * 0.5
	shown.capture(leg, [], 0)
	assert_str(PrankHint.key(shown, 0, "HINT_GRAB")).is_equal("HINT_GRAB")


func test_the_row_of_the_accused_points_and_gets_the_bucket() -> void:
	var stage: CourtStage = auto_free(
		CourtStage.new(Vector2(600.0, 200.0), PackedInt32Array([0, 2, CourtSim.DUCK]), ["", "", ""])
	)
	add_child(stage)
	stage.raise(0, true)
	stage.raise(1, true)
	stage.accuse(PackedInt32Array([2, -1, 0]), 2, CourtSim.DUCK)
	for frame: int in 90:
		await get_tree().process_frame
	assert_int(stage.suspects.size()).is_equal(3)


func test_the_booth_keeps_the_better_picture_and_finds_it_again() -> void:
	var world: WorldView = await _pair()
	var booth: PhotoBooth = PhotoBooth.new(world)
	world.add_child(booth)
	while not booth.warm_up():
		pass
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), 2)
	var shown: LegSnapshot = LegSnapshot.new()
	shown.capture(leg, [], 0)
	shown.tick = 100
	booth.see(SimEvent.create(SimEvent.Type.STROKE, 0, 1.0, Vector2.ZERO), shown)
	booth.see(SimEvent.create(SimEvent.Type.BONK, 1, 0.0, Vector2.ZERO), shown)
	for frame: int in 60:
		await get_tree().process_frame
	assert_object(booth.picture(Incident.Kind.BONK, 1, -1, 104)).is_not_null()
	assert_object(booth.picture(Incident.Kind.BONK, 0, -1, 104)).is_null()
	assert_object(booth.picture(Incident.Kind.BONK, 1, -1, 900)).is_null()
	assert_object(booth.picture(Incident.Kind.SWIM, 1, -1, 100)).is_null()
	# Two things at once: both have their picture, one after the other.
	shown.tick = 300
	booth.see(SimEvent.create(SimEvent.Type.BONK, 0, 0.0, Vector2.ZERO), shown)
	booth.see(SimEvent.create(SimEvent.Type.BONK, 1, 0.0, Vector2.ZERO), shown)
	for frame: int in 90:
		await get_tree().process_frame
	assert_object(booth.picture(Incident.Kind.BONK, 0, -1, 300)).is_not_null()
	assert_object(booth.picture(Incident.Kind.BONK, 1, -1, 300)).is_not_null()
	booth.clear()
	assert_object(booth.picture(Incident.Kind.BONK, 1, -1, 104)).is_null()


func test_a_guilty_duck_wears_the_bucket_and_takes_it_off() -> void:
	var duck: CharacterModel = auto_free(CharacterModel.new())
	add_child(duck)
	duck.build(0, "none", true)
	var head: Node = duck.skull.get_parent()
	HatRack.put_bucket(duck, 0)
	assert_object(head.get_node_or_null("Bucket")).is_not_null()
	HatRack.take_bucket(duck)
	assert_object(head.get_node_or_null("Bucket")).is_null()


func test_the_secret_is_new_every_time_and_bare_heads_are_known() -> void:
	assert_int(FaultDesk.new_secret()).is_not_equal(FaultDesk.new_secret())
	assert_int(FaultDesk.new_secret()).is_greater(0)
	assert_array(Array(FaultDesk.bare_heads(["none", "chef"]))).is_equal([1, 0])
	assert_int(PrankFeedback.KEYS.size()).is_equal(Pranks.Trick.size() - 1)


## Two rowers behind each other, the way the bench has them.
func _pair() -> WorldView:
	var world: WorldView = auto_free(WorldView.new())
	add_child(world)
	world.setup_leg(SimFixtures.straight())
	world.setup_boat(4, {}, ["captain", "chef"], 0, "", "")
	while world.is_loading():
		await get_tree().process_frame
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), 2)
	var shown: LegSnapshot = LegSnapshot.new()
	shown.capture(leg, [], 0)
	for frame: int in 10:
		world.render(shown, 0.03)
	return world


func test_a_photograph_shows_the_face_from_the_front() -> void:
	var world: WorldView = await _pair()
	var eye: PhotoEye = PhotoEye.new()
	eye.begin(SimFixtures.straight())
	var victim: CharacterModel = world.everyone()[1]
	var place: PhotoEye.Place = eye.find(Incident.create(Incident.Kind.BONK, 1, -1, 10), world, 2)
	assert_object(place).is_not_null()
	var way: Vector3 = (place.from - PhotoEye.face_of(victim)).normalized()
	assert_float(PhotoEye.look_of(victim).dot(way)).is_greater_equal(PhotoEye.FRONT)


## Whoever makes the trouble may not stand between the camera and the face.
func test_a_goose_can_hide_a_face() -> void:
	var world: WorldView = await _pair()
	var eye: PhotoEye = PhotoEye.new()
	eye.begin(SimFixtures.straight())
	var victim: CharacterModel = world.everyone()[1]
	var place: PhotoEye.Place = eye.find(Incident.create(Incident.Kind.BONK, 1, -1, 10), world, 2)
	assert_bool(eye.is_clean(victim, place.from)).is_true()
	assert_bool(place.has_face).is_true()
	eye._bodies = [PhotoEye.face_of(victim).lerp(place.from, 0.4)]
	assert_bool(eye.is_clean(victim, place.from)).is_false()


func test_no_photograph_without_the_thing_itself() -> void:
	var world: WorldView = await _pair()
	var eye: PhotoEye = PhotoEye.new()
	eye.begin(SimFixtures.straight())
	# No crate on that head, none in the air, nobody thrown, and nobody there at all.
	for kind: Incident.Kind in [Incident.Kind.HEAD, Incident.Kind.OVERBOARD, Incident.Kind.TOSS]:
		assert_object(eye.find(Incident.create(kind, 1, 0, 10), world, 2)).is_null()
	assert_object(eye.find(Incident.create(Incident.Kind.BONK, 3, -1, 10), world, 2)).is_null()
	world.everyone()[1].toss(1.5)
	assert_bool(world.everyone()[1].is_tossed()).is_true()


## A goat looks over the edge of its crate, right into the picture.
func test_what_looks_out_of_a_crate_can_hide_a_face() -> void:
	var cargo: CargoView = auto_free(CargoView.new())
	add_child(cargo)
	cargo.setup(PackedByteArray([CrateDefs.IDS.find("goat"), CrateDefs.IDS.find("socks")]))
	assert_int(cargo.middles().size()).is_equal(2)
	var riders: PackedVector3Array = cargo.riders()
	assert_int(riders.size()).is_equal(1)
	assert_float(riders[0].y).is_greater(CrateModel.SIZE)
	var eye: PhotoEye = PhotoEye.new()
	eye._riders = riders
	var face: Vector3 = riders[0] + Vector3(0.0, 0.0, 2.0)
	var somebody: CharacterModel = _crew(["captain"])[0]
	assert_bool(eye._is_hidden(face, riders[0] - Vector3(0.0, 0.0, 2.0), somebody)).is_true()
	assert_bool(eye._is_hidden(face, face + Vector3(3.0, 0.0, 0.0), somebody)).is_false()


func test_the_props_of_a_prank_come_and_go() -> void:
	var crew: Array[CharacterModel] = _crew(["captain", "chef"])
	crew[1].position = Vector3(1.5, 0.0, 0.0)
	var show: PrankShow = auto_free(PrankShow.new())
	add_child(show)
	assert_bool(show.is_playing()).is_false()
	show.fly_hat("chef", crew[1], crew[0])
	show.blow(crew[0], crew[1])
	show.daze(crew[1])
	assert_bool(show.is_playing()).is_true()
	for step: int in 20:
		show._process(0.1)
	assert_bool(show.is_playing()).is_false()
	# Somebody who left takes the joke along.
	show.daze(crew[1])
	crew[1].free()
	show._process(0.1)
	assert_bool(show.is_playing()).is_false()


func test_a_prank_is_told_in_a_word_and_a_picture() -> void:
	var poster: PrankPoster = auto_free(PrankPoster.new())
	add_child(poster)
	poster.shout("MY EAR!", Rect2(800.0, 500.0, 300.0, 300.0), 1.0, Color.RED)
	assert_str(poster.word()).is_equal("MY EAR!")
	poster.hang(PlaceholderTexture2D.new(), "Ann met a bridge.")
	assert_bool(poster.is_hanging()).is_true()
	for step: int in 34:
		poster._process(0.1)
	assert_str(poster.word()).is_empty()
	assert_bool(poster.is_hanging()).is_false()
	assert_float(PrankSynth.voice_of(0)).is_not_equal(PrankSynth.voice_of(3))
