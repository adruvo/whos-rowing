extends GdUnitTestSuite
## Everybody who makes trouble, played through all their phases, moods and beats on a stage without
## a game: nothing breaks, they have a face, and they are gone when it is over.

var _stage: TroubleStage


func before_test() -> void:
	_stage = TroubleStage.new()
	_stage.river = RiverGen.generate(2, 1, 77)
	_stage.boat_root = auto_free(Node3D.new())
	add_child(_stage.boat_root)
	_stage.boat = BoatModel.new()
	_stage.boat_root.add_child(_stage.boat)
	_stage.boat.build(4, {}, 4)
	_stage.types = PackedByteArray([0, 1, 2])
	for slot: int in 4:
		var model: CharacterModel = CharacterModel.new()
		_stage.boat_root.add_child(model)
		model.build(slot, "none", false)
		_stage.players.append(model)


func _picture() -> LegSnapshot:
	var voyage: VoyageSim = VoyageSim.new(2, 4, 77)
	voyage.start_leg()
	var picture: LegSnapshot = LegSnapshot.new()
	picture.capture(voyage.leg, [], 0)
	picture.phase = LegSim.Phase.RIVER
	picture.player_state.fill(CrewMember.State.SEATED)
	return picture


func _record(kind: int, phase: int, mood: int) -> TroubleRecord:
	var now: TroubleRecord = TroubleRecord.new()
	now.kind = kind
	now.phase = phase as TroubleRecord.Phase
	now.mood = mood as TroubleRecord.Mood
	now.twist = mood
	now.goods = 1
	now.count = 3
	now.progress = 0.6
	now.who = 1
	var stands: PackedInt32Array = [
		TroubleDefs.Kind.TROLL,
		TroubleDefs.Kind.HADDOCK,
		TroubleDefs.Kind.NET,
		TroubleDefs.Kind.REGATTA,
		TroubleDefs.Kind.BELL,
		TroubleDefs.Kind.LUNCH,
	]
	now.is_aboard = phase > 0 and not stands.has(kind)
	now.place = Vector2(0.5, 1.0) if now.is_aboard else Vector2(1.0, 60.0)
	return now


func test_everybody_plays_every_phase_and_beat() -> void:
	var picture: LegSnapshot = _picture()
	_stage.picture = picture
	for kind: int in range(1, TroubleDefs.count()):
		# Bells hang beside doors of floes, and those are on one river only.
		var is_bell: bool = kind == TroubleDefs.Kind.BELL
		_stage.river = RiverGen.generate(4 if is_bell else 2, 1, 77)
		for mood: int in TroubleRecord.Mood.size():
			var actor: TroubleActor = TroubleView.actor_of(kind)
			assert_object(actor).is_not_null()
			add_child(actor)
			actor.begin(_record(kind, 0, mood), _stage)
			for phase: int in TroubleRecord.Phase.size():
				for frame: int in 6:
					actor.play(_record(kind, phase, mood), 0.1)
				for beat: int in Trouble.Beat.size():
					actor.hear(beat as Trouble.Beat, 1, 2, Vector2(1.0, 60.0))
					actor.play(_record(kind, phase, mood), 0.1)
			assert_int(actor.find_children("*", "MeshInstance3D", true, false).size()).is_greater(3)
			actor.free()


func test_the_view_follows_the_picture() -> void:
	var view: TroubleView = auto_free(TroubleView.new())
	add_child(view)
	view.stage = _stage
	view.build(_stage.river)
	var picture: LegSnapshot = _picture()
	var sounds: Array[StringName] = []
	view.sounded.connect(func(id: StringName, _vary: float) -> void: sounds.append(id))
	picture.troubles = [_record(TroubleDefs.Kind.GOOSE, 1, 0)]
	view.update(picture, 0.05)
	assert_object(view.find(TroubleDefs.Kind.GOOSE)).is_not_null()
	var value: float = Trouble.pack(TroubleDefs.Kind.GOOSE, Trouble.Beat.HERE)
	view.hear(SimEvent.create(SimEvent.Type.TROUBLE, Trouble.pack_who(1, -1), value, Vector2.ZERO))
	assert_int(sounds.size()).is_greater(0)
	picture.troubles = []
	for frame: int in 200:
		view.update(picture, 0.1)
	assert_object(view.find(TroubleDefs.Kind.GOOSE)).is_null()


func test_everybody_leaves_and_the_next_one_has_a_place_of_its_own() -> void:
	var view: TroubleView = auto_free(TroubleView.new())
	add_child(view)
	view.stage = _stage
	view.build(_stage.river)
	var picture: LegSnapshot = _picture()
	for kind: int in range(1, TroubleDefs.count()):
		picture.boat_position.y = 57.0
		picture.troubles = [_record(kind, TroubleRecord.Phase.PLEASED, 0)]
		view.update(picture, 0.1)
		var first: TroubleActor = view.find(kind)
		# Another one of the same kind begins before the first is gone.
		var again: TroubleRecord = _record(kind, TroubleRecord.Phase.COMING, 2)
		again.place.y += 90.0
		picture.troubles = [again]
		view.update(picture, 0.1)
		assert_object(view.find(kind)).is_not_same(first)
		assert_float(view.find(kind).now.place.y).is_equal(again.place.y)
		for end: int in [2, 3, 4]:
			picture.troubles = [_record(kind, TroubleRecord.Phase.HERE + end, 0)]
			view.update(picture, 0.1)
			picture.troubles = []
			for frame: int in 150:
				view.update(picture, 0.1)
			var why: String = "%s stays after %d" % [TroubleDefs.IDS[kind], end]
			assert_object(view.find(kind)).override_failure_message(why).is_null()


func test_a_broken_oar_is_short_and_tied_together() -> void:
	_stage.boat.show_broken(2)
	assert_int(_stage.boat.find_children("*", "", true, false).size()).is_greater(4)
	_stage.boat.show_broken(0)


func test_the_key_goes_to_whoever_can_do_something() -> void:
	var picture: LegSnapshot = _picture()
	assert_str(TroubleAdvice.key(picture, 0)).is_empty()
	var troll: TroubleRecord = _record(TroubleDefs.Kind.TROLL, 1, 0)
	picture.troubles = [troll]
	assert_str(TroubleAdvice.key(picture, 1)).is_equal("honk")
	assert_str(TroubleAdvice.key(picture, 0)).is_empty()
	# Old friends get no lesson while there is time.
	troll.mood = TroubleRecord.Mood.BEATEN
	troll.progress = 0.1
	assert_str(TroubleAdvice.key(picture, 1)).is_empty()
	for kind: int in range(1, TroubleDefs.Kind.WEDDING):
		var told: int = 0
		picture.troubles = [_record(kind, 1, 0)]
		for slot: int in 4:
			var key: StringName = TroubleAdvice.key(picture, slot)
			told += 1 if key != TroubleAdvice.NOTHING else 0
			(
				assert_bool(key == TroubleAdvice.NOTHING or InputHints.glyph(key).length() > 0)
				. is_true()
			)
		assert_int(told).override_failure_message(TroubleDefs.IDS[kind]).is_greater(0)


func test_every_word_exists_in_both_languages() -> void:
	for kind: int in range(1, TroubleDefs.count()):
		for beat: int in TroubleFeedback.WORDS:
			var key: String = TroubleFeedback.word_of(kind, beat as Trouble.Beat)
			assert_str(tr(key)).is_not_equal(key)
	assert_str(TroubleFeedback.word_of(0, Trouble.Beat.WON)).is_empty()
	assert_str(TroubleFeedback.word_of(1, Trouble.Beat.COMES)).is_empty()


func test_every_sound_can_be_made() -> void:
	var makers: Dictionary[StringName, Callable] = TroubleSynth.makers()
	assert_int(makers.size()).is_greater(30)
	for id: StringName in makers:
		var made: AudioStreamWAV = makers[id].call()
		assert_object(made).override_failure_message(String(id)).is_not_null()
		assert_int(made.data.size()).override_failure_message(String(id)).is_greater(500)
