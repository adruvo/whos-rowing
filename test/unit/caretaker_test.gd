extends GdUnitTestSuite
## A guest rows on alone while nothing comes from the captain (Caretaker, GuestView).

var _voyage: VoyageSim
var _pilots: Array[AutoPilot] = []


func before_test() -> void:
	_voyage = VoyageSim.new(0, 2, 77)
	_voyage.start_leg()
	_pilots = [AutoPilot.new(0, 5), AutoPilot.new(1, 5)]
	_row(24 * LegSim.TICKS_PER_SECOND)
	assert_int(_voyage.leg.phase).is_equal(LegSim.Phase.RIVER)


func _row(ticks: int) -> void:
	for tick: int in ticks:
		_voyage.leg.step([_pilots[0].step(_voyage.leg), _pilots[1].step(_voyage.leg)])


func _picture() -> LegSnapshot:
	var picture: LegSnapshot = LegSnapshot.new()
	var none: Array[SimEvent] = []
	picture.capture(_voyage.leg, none, 0)
	picture.leg = _voyage.leg_index
	return picture


func _state() -> Dictionary:
	return VoyageState.build(_voyage, ["", ""], ["A", "B"])


func _keeper() -> Caretaker:
	var keeper: Caretaker = Caretaker.new()
	keeper.prepare(_state(), 2, 0, 1)
	return keeper


func test_it_rows_on_from_the_last_picture() -> void:
	var keeper: Caretaker = _keeper()
	var newest: LegSnapshot = _picture()
	assert_bool(keeper.start(newest, newest, float(newest.tick) + 8.0)).is_true()
	assert_int(keeper.voyage.leg.tick).is_equal(newest.tick + 8)
	assert_float(keeper.picture.boat_position.distance_to(newest.boat_position)).is_less(2.0)
	var strokes: int = 0
	var own: PlayerInput = PlayerInput.new()
	for tick: int in 5 * LegSim.TICKS_PER_SECOND:
		own.row = 1.0 if tick % 36 < 14 else 0.0
		for event: SimEvent in keeper.step(own):
			strokes += 1 if event.type == SimEvent.Type.STROKE else 0
	assert_float(keeper.picture.boat_position.y).is_greater(newest.boat_position.y + 4.0)
	assert_int(strokes).is_greater(2)


func test_nothing_goes_wrong_meanwhile() -> void:
	var keeper: Caretaker = _keeper()
	var newest: LegSnapshot = _picture()
	keeper.start(newest, newest, float(newest.tick) + 8.0)
	var leg: LegSim = keeper.voyage.leg
	var hull: float = leg.boat.hull
	var aboard: int = leg.cargo.aboard_count()
	for tick: int in 300:
		leg.boat.velocity.x = 4.0 if tick % 40 == 0 else leg.boat.velocity.x
		keeper.step(PlayerInput.new())
	assert_float(leg.boat.hull).is_equal(hull)
	assert_int(leg.cargo.aboard_count()).is_equal(aboard)
	leg.boat.put_at(
		leg.river, Vector2(leg.river.center_at(leg.river.finish_y()), leg.river.finish_y() - 6.0)
	)
	for tick: int in 90:
		keeper.step(PlayerInput.new())
	assert_int(leg.phase).is_equal(LegSim.Phase.RIVER)


func test_it_comes_to_rest_when_nobody_ever_answers_and_sooner_for_a_frozen_captain() -> void:
	var far: PackedFloat32Array = PackedFloat32Array()
	for frozen: bool in [false, true]:
		var keeper: Caretaker = _keeper()
		var newest: LegSnapshot = _picture()
		keeper.start(newest, newest, float(newest.tick) + 8.0)
		keeper.is_frozen = frozen
		for tick: int in Caretaker.LIMIT + Caretaker.SLOW + 5:
			keeper.step(PlayerInput.new())
		var stopped_at: int = keeper.voyage.leg.tick
		for tick: int in 30:
			keeper.step(PlayerInput.new())
		assert_int(keeper.voyage.leg.tick).is_equal(stopped_at)
		far.append(keeper.picture.boat_position.y - newest.boat_position.y)
	assert_float(far[1]).is_less(far[0] * 0.5)


func test_whoever_takes_the_helm_gets_this_very_leg() -> void:
	var keeper: Caretaker = _keeper()
	assert_object(keeper.hand_over()).is_null()
	keeper = _keeper()
	var newest: LegSnapshot = _picture()
	keeper.start(newest, newest, float(newest.tick) + 8.0)
	var leg: LegSim = keeper.voyage.leg
	assert_object(keeper.hand_over().leg).is_same(leg)
	assert_bool(keeper.is_rowing()).is_false()


## The whole way of a guest: pictures, a hole of four seconds, pictures again. The drawn boat never
## stands still and never jumps.
func test_a_guest_sees_no_stop_and_no_jump() -> void:
	var view: GuestView = GuestView.new()
	view.begin_leg(_voyage.leg_index, 1, _voyage.leg.river, BoatSpec.new())
	view.remember(_state(), 2, 0)
	var shown: LegSnapshot = LegSnapshot.new()
	var idle: PlayerInput = PlayerInput.new()
	var last: Vector2 = Vector2.INF
	var worst: float = 0.0
	var longest: int = 0
	var still: int = 0
	var rowed: bool = false
	for tick: int in 330:
		_row(1)
		view.pass_time(BoatSim.DT)
		if (tick < 90 or tick > 210) and tick % 2 == 0:
			view.receive(SnapshotCodec.encode(_picture()))
		view.row_on(idle)
		view.show(shown, BoatSim.DT, 0.0)
		rowed = rowed or view.caretaker.is_rowing()
		if last.is_finite() and tick > 30:
			var step: float = shown.boat_position.distance_to(last)
			worst = maxf(worst, step)
			still = still + 1 if step < 0.004 else 0
			longest = maxi(longest, still)
		last = shown.boat_position
	assert_bool(rowed).is_true()
	assert_bool(view.caretaker.is_rowing()).is_false()
	assert_int(longest).is_less(6)
	assert_float(worst).is_less(0.9)
	assert_float(shown.boat_position.distance_to(_voyage.leg.boat.position)).is_less(2.0)
