extends GdUnitTestSuite
## CargoSim, CrateState, CrewSim and CrewMember: crates that slide, stack and fall
## overboard, and the crew that carries them, falls in and climbs back.

var _river: River
var _boat: BoatSim
var _spec: BoatSpec
var _cargo: CargoSim
var _crew: CrewSim
var _inputs: Array[PlayerInput]


func before_test() -> void:
	_river = SimFixtures.straight(400.0, 11.0, 1.0)
	_boat = BoatSim.new()
	_boat.position = Vector2(0.0, 100.0)
	_spec = BoatSpec.new()
	_cargo = CargoSim.new()
	_crew = CrewSim.new()
	_inputs = SimFixtures.inputs(2)


func _types(list: Array[String]) -> PackedInt32Array:
	var types: PackedInt32Array = PackedInt32Array()
	for id: String in list:
		types.append(CrateDefs.IDS.find(id))
	return types


func _cargo_ticks(ticks: int, knock: Vector2 = Vector2.ZERO, spin: float = 0.0) -> void:
	for tick: int in ticks:
		_cargo.step(_boat, _river, _spec, knock if tick == 0 else Vector2.ZERO, spin, 0.0)


func _crew_ticks(ticks: int, docked: bool, knock: Vector2 = Vector2.ZERO) -> void:
	for tick: int in ticks:
		_crew.step(_inputs, _boat, _river, _cargo, docked, knock if tick == 0 else Vector2.ZERO)


func _has_event(events: Array[SimEvent], type: int) -> bool:
	for event: SimEvent in events:
		if event.type == type:
			return true
	return false


func test_setup_puts_crates_on_dock_slots() -> void:
	_cargo.setup(_types(["ducks", "china", "anvils"]))
	assert_int(_cargo.crates.size()).is_equal(3)
	assert_int(_cargo.count_in(CrateState.Zone.DOCK)).is_equal(3)
	assert_int(_cargo.aboard_count()).is_equal(0)
	assert_float(_cargo.aboard_mass()).is_equal(0.0)
	assert_vector(_cargo.crates[1].position).is_equal(CargoSim.dock_slot(1))
	assert_bool(_cargo.crates[0].is_aboard()).is_false()
	var seen: Dictionary[Vector2, bool] = {}
	for index: int in 12:
		seen[CargoSim.dock_slot(index)] = true
		assert_float(CargoSim.dock_slot(index).x).is_less(-BoatSpec.HALF_WIDTH)
	assert_int(seen.size()).is_equal(12)
	for index: int in 6:
		assert_float(absf(CargoSim.deck_slot(index).x)).is_less(CargoSim.EDGE_X)


func test_placing_on_deck_clamps_and_stacks_up_to_three() -> void:
	_cargo.setup(_types(["ducks", "ducks", "ducks", "ducks"]))
	assert_bool(_cargo.place_on_deck(_cargo.crates[0], Vector2(9.0, 9.0))).is_true()
	assert_vector(_cargo.crates[0].position).is_equal(Vector2(CargoSim.EDGE_X, CargoSim.EDGE_Y))
	_cargo.place_on_deck(_cargo.crates[0], Vector2.ZERO)
	assert_bool(_cargo.place_on_deck(_cargo.crates[1], Vector2(0.2, 0.1))).is_true()
	assert_int(_cargo.crates[1].level).is_equal(1)
	assert_vector(_cargo.crates[1].position).is_equal(Vector2.ZERO)
	assert_bool(_cargo.place_on_deck(_cargo.crates[2], Vector2.ZERO)).is_true()
	assert_int(_cargo.crates[2].level).is_equal(CargoSim.MAX_LEVEL)
	assert_bool(_cargo.place_on_deck(_cargo.crates[3], Vector2.ZERO)).is_false()
	assert_int(_cargo.crates[3].zone).is_equal(CrateState.Zone.DOCK)
	assert_int(_cargo.aboard_count()).is_equal(3)
	assert_float(_cargo.aboard_mass()).is_equal(CrateDefs.MASS[0] * 3.0)
	# Only the top crate of a stack can be taken.
	assert_object(_cargo.nearest(CrateState.Zone.DECK, Vector2.ZERO, 1.0)).is_same(_cargo.crates[2])
	assert_object(_cargo.nearest(CrateState.Zone.DECK, Vector2(1.0, 1.5), 0.2)).is_null()


func test_a_calm_deck_keeps_its_crates_and_a_hard_knock_slides_them() -> void:
	_cargo.setup(_types(["ducks", "anvils"]))
	_cargo.place_on_deck(_cargo.crates[0], Vector2(0.0, -0.9))
	_cargo.place_on_deck(_cargo.crates[1], Vector2(0.0, 0.9))
	_cargo_ticks(60, Vector2(0.05, 0.0))
	assert_vector(_cargo.crates[0].position).is_equal(Vector2(0.0, -0.9))
	_cargo_ticks(30, Vector2(0.9, 0.0))
	# The boat jumped to the right, so the light crate slides to the left.
	assert_float(_cargo.crates[0].position.x).is_less(-0.05)
	# The anvil has more grip and moves less.
	assert_float(absf(_cargo.crates[1].position.x)).is_less(absf(_cargo.crates[0].position.x))
	assert_int(_cargo.aboard_count()).is_equal(2)


func test_a_violent_knock_throws_crates_over_the_rail() -> void:
	_cargo.setup(_types(["ducks", "anvils"]))
	_cargo.place_on_deck(_cargo.crates[0], Vector2.ZERO)
	_cargo.place_on_deck(_cargo.crates[1], Vector2(0.0, 1.6))
	_cargo_ticks(40, Vector2(4.0, 0.0))
	assert_int(_cargo.crates[0].zone).is_equal(CrateState.Zone.WATER)
	assert_bool(_has_event(_cargo.events, SimEvent.Type.CRATE_OVERBOARD)).is_true()
	assert_float(_cargo.crates[0].position.x).is_less(-BoatSpec.HALF_WIDTH)


func test_rails_stop_slow_crates_but_never_stacked_ones() -> void:
	_cargo.setup(_types(["ducks", "ducks", "ducks"]))
	_cargo.place_on_deck(_cargo.crates[0], Vector2.ZERO)
	_cargo_ticks(60, Vector2(1.6, 0.0))
	assert_int(_cargo.crates[0].zone).is_equal(CrateState.Zone.DECK)
	assert_float(_cargo.crates[0].position.x).is_greater_equal(-CargoSim.EDGE_X - 0.001)
	_spec = BoatSpec.from_upgrades({"high_rails": 2}, 1)
	_cargo.place_on_deck(_cargo.crates[1], Vector2(0.0, 1.5))
	_cargo.place_on_deck(_cargo.crates[2], Vector2(0.0, 1.5))
	_cargo_ticks(60, Vector2(2.6, 0.0))
	assert_int(_cargo.crates[1].zone).is_equal(CrateState.Zone.DECK)
	assert_int(_cargo.crates[2].zone).is_equal(CrateState.Zone.WATER)


func test_grippy_deck_holds_what_a_plain_deck_drops() -> void:
	_cargo.setup(_types(["socks"]))
	_cargo.place_on_deck(_cargo.crates[0], Vector2.ZERO)
	_spec = BoatSpec.from_upgrades({"grippy_deck": 2}, 1)
	_cargo_ticks(30, Vector2(0.24, 0.0))
	assert_vector(_cargo.crates[0].position).is_equal(Vector2.ZERO)
	_spec = BoatSpec.new()
	_cargo_ticks(30, Vector2(0.24, 0.0))
	assert_float(_cargo.crates[0].position.x).is_less(0.0)


func test_spinning_the_boat_flings_crates_outward() -> void:
	_cargo.setup(_types(["ducks"]))
	_cargo.place_on_deck(_cargo.crates[0], Vector2(0.0, 1.5))
	for tick: int in 90:
		_cargo.step(_boat, _river, _spec, Vector2.ZERO, 3.0, 0.0)
	assert_float(_cargo.crates[0].position.y).is_greater(1.5)


func test_fragile_crates_crack_down_to_a_floor() -> void:
	_cargo.setup(_types(["china", "anvils"]))
	_cargo.place_on_deck(_cargo.crates[0], Vector2(0.0, -0.9))
	_cargo.place_on_deck(_cargo.crates[1], Vector2(0.0, 0.9))
	var rng: SimRng = SimRng.new(3)
	_cargo.scatter(2.0, rng, _boat)
	assert_float(_cargo.crates[0].condition).is_equal(1.0 - CrateDefs.CRACK_STEP)
	assert_float(_cargo.crates[1].condition).is_equal(1.0)
	assert_bool(_has_event(_cargo.events, SimEvent.Type.CRATE_CRACK)).is_true()
	for hit: int in 10:
		_cargo.scatter(2.0, rng, _boat)
	assert_float(_cargo.crates[0].condition).is_equal(CrateDefs.CONDITION_FLOOR)
	assert_float(_cargo.crates[0].slide.length()).is_greater(0.0)


func test_the_last_crate_aboard_is_tied_down() -> void:
	_cargo.setup(_types(["ducks", "ducks"]))
	_cargo.place_on_deck(_cargo.crates[0], Vector2(0.0, -0.9))
	_cargo.place_on_deck(_cargo.crates[1], Vector2(0.0, 0.9))
	for crate: CrateState in _cargo.crates:
		crate.slide = Vector2(14.0, 0.0)
	_cargo_ticks(60)
	assert_int(_cargo.aboard_count()).is_equal(1)


func test_crates_push_each_other_apart() -> void:
	_cargo.setup(_types(["ducks", "ducks"]))
	_cargo.place_on_deck(_cargo.crates[0], Vector2(0.0, 0.0))
	_cargo.crates[1].zone = CrateState.Zone.DECK
	_cargo.crates[1].position = Vector2(0.3, 0.0)
	_cargo_ticks(20)
	var apart: float = _cargo.crates[0].position.distance_to(_cargo.crates[1].position)
	assert_float(apart).is_greater_equal(CargoSim.SIZE - 0.01)


func test_a_stacked_crate_falls_when_its_support_leaves() -> void:
	_cargo.setup(_types(["ducks", "ducks"]))
	_cargo.place_on_deck(_cargo.crates[0], Vector2.ZERO)
	_cargo.place_on_deck(_cargo.crates[1], Vector2.ZERO)
	_cargo.pick_up(_cargo.crates[0], 0)
	assert_int(_cargo.crates[0].zone).is_equal(CrateState.Zone.HELD)
	assert_bool(_cargo.crates[0].is_aboard()).is_true()
	_cargo_ticks(1)
	assert_int(_cargo.crates[1].level).is_equal(0)
	assert_bool(_has_event(_cargo.events, SimEvent.Type.CRATE_DROP)).is_true()


func test_low_bridge_sweeps_the_top_of_the_stack() -> void:
	_cargo.setup(_types(["ducks", "ducks", "ducks"]))
	for crate: CrateState in _cargo.crates:
		_cargo.place_on_deck(crate, Vector2.ZERO)
	assert_int(_cargo.sweep_level(2, _boat)).is_equal(1)
	assert_int(_cargo.crates[2].zone).is_equal(CrateState.Zone.WATER)
	assert_int(_cargo.count_in(CrateState.Zone.DECK)).is_equal(2)


func test_floating_crates_drift_and_get_lost_far_behind() -> void:
	_cargo.setup(_types(["ducks"]))
	_cargo.drop_in_water(_cargo.crates[0], Vector2(2.0, 100.0))
	_cargo_ticks(30)
	assert_float(_cargo.crates[0].position.y).is_greater(100.5)
	assert_float(_cargo.crates[0].position.y).is_less(101.0)
	_boat.position.y = 100.0 + CargoSim.LOST_BEHIND + 5.0
	_cargo_ticks(1)
	assert_int(_cargo.crates[0].zone).is_equal(CrateState.Zone.LOST)
	assert_bool(_has_event(_cargo.events, SimEvent.Type.CRATE_LOST)).is_true()


func test_crew_starts_on_the_dock_and_walks_inside_it() -> void:
	_crew.setup(2)
	assert_int(_crew.members.size()).is_equal(2)
	assert_bool(_crew.all_seated()).is_false()
	var me: CrewMember = _crew.members[0]
	assert_int(me.state).is_equal(CrewMember.State.STANDING)
	assert_float(me.position.x).is_less(-BoatSpec.HALF_WIDTH)
	assert_bool(me.is_aboard()).is_true()
	_inputs[0].move = Vector2(-1.0, 0.0)
	_crew_ticks(200, true)
	assert_float(me.position.x).is_equal_approx(CrewSim.DOCK_LEFT, 0.001)
	assert_float(me.facing_vector().x).is_less(-0.9)
	_inputs[0].move = Vector2(1.0, 0.0)
	_crew_ticks(300, true)
	# The far rail stops you while the boat is moored.
	assert_float(me.position.x).is_equal_approx(CrewSim.DECK_X - 0.25, 0.001)
	assert_int(me.state).is_equal(CrewMember.State.STANDING)


func test_grab_carry_place_and_sit() -> void:
	_crew.setup(1)
	_cargo.setup(_types(["ducks"]))
	var me: CrewMember = _crew.members[0]
	me.position = CargoSim.dock_slot(0) + Vector2(0.9, 0.0)
	_inputs[0].press_grab()
	_crew_ticks(1, true)
	assert_int(me.held).is_equal(0)
	assert_int(_cargo.crates[0].zone).is_equal(CrateState.Zone.HELD)
	# Sitting with a crate in your arms is refused.
	_inputs[0].press_interact()
	_crew_ticks(1, true)
	assert_int(me.state).is_equal(CrewMember.State.STANDING)
	assert_bool(_has_event(_crew.events, SimEvent.Type.DENY)).is_true()
	var start_x: float = me.position.x
	_inputs[0].move = Vector2(1.0, 0.0)
	_crew_ticks(20, true)
	# At the dock everybody is in a hurry.
	var carried: float = CrewSim.CARRY_SPEED * CrewMotion.DOCK_HASTE * 20.0 * BoatSim.DT
	assert_float(me.position.x - start_x).is_equal_approx(carried, 0.01)
	me.position = Vector2(-0.8, 0.0)
	_inputs[0].move = Vector2.ZERO
	_inputs[0].press_grab()
	_crew_ticks(1, true)
	assert_int(me.held).is_equal(-1)
	assert_int(_cargo.crates[0].zone).is_equal(CrateState.Zone.DECK)
	assert_float(_cargo.crates[0].position.x).is_greater(-0.8)
	me.position = BoatSpec.seat_position(0) + Vector2(0.4, 0.3)
	_inputs[0].press_interact()
	_crew_ticks(1, true)
	assert_int(me.state).is_equal(CrewMember.State.SEATED)
	assert_bool(_crew.all_seated()).is_true()
	_inputs[0].press_interact()
	_crew_ticks(1, false)
	assert_int(me.state).is_equal(CrewMember.State.STANDING)


func test_grab_with_nothing_near_is_denied_and_far_seat_too() -> void:
	_crew.setup(1)
	_cargo.setup(PackedInt32Array())
	_crew.members[0].position = Vector2(0.0, CrewSim.DECK_Y - 0.2)
	_inputs[0].press_grab()
	_inputs[0].press_interact()
	_crew_ticks(1, false)
	var denies: int = 0
	for event: SimEvent in _crew.events:
		denies += 1 if event.type == SimEvent.Type.DENY else 0
	assert_int(denies).is_equal(2)


func test_putting_a_crate_back_on_the_dock_or_into_the_river() -> void:
	_crew.setup(1)
	_cargo.setup(_types(["ducks"]))
	var me: CrewMember = _crew.members[0]
	me.position = Vector2(-3.0, 0.0)
	me.facing = -PI * 0.5
	_cargo.pick_up(_cargo.crates[0], 0)
	me.held = 0
	_inputs[0].press_grab()
	_crew_ticks(1, true)
	assert_int(_cargo.crates[0].zone).is_equal(CrateState.Zone.DOCK)
	# On the river, facing the rail, the crate goes overboard.
	me.position = Vector2(1.0, 0.0)
	me.facing = PI * 0.5
	_cargo.pick_up(_cargo.crates[0], 0)
	me.held = 0
	_inputs[0].press_grab()
	_crew_ticks(1, false)
	assert_int(_cargo.crates[0].zone).is_equal(CrateState.Zone.WATER)


func test_walking_off_the_boat_means_swimming_and_climbing_back() -> void:
	_crew.setup(1)
	_cargo.setup(PackedInt32Array())
	var me: CrewMember = _crew.members[0]
	me.position = Vector2(0.0, 0.0)
	_inputs[0].move = Vector2(1.0, 0.0)
	_crew_ticks(20, false)
	assert_int(me.state).is_equal(CrewMember.State.SWIMMING)
	assert_int(me.swims).is_equal(1)
	assert_int(_crew.total_swims()).is_equal(1)
	assert_bool(me.is_aboard()).is_false()
	assert_bool(_has_event(_crew.events, SimEvent.Type.SPLASH)).is_true()
	# Swim away, then back to the hull.
	_crew_ticks(40, false)
	assert_float(me.position.x).is_greater(4.0)
	_inputs[0].move = Vector2(-1.0, 0.0)
	_boat.position.y = me.position.y
	for tick: int in 120:
		if me.state == CrewMember.State.CLIMBING:
			break
		_crew_ticks(1, false)
	assert_int(me.state).is_equal(CrewMember.State.CLIMBING)
	_inputs[0].move = Vector2.ZERO
	_crew_ticks(CrewSim.CLIMB_TICKS, false)
	assert_int(me.state).is_equal(CrewMember.State.STANDING)
	assert_int(me.swims).is_equal(1)
	assert_bool(_has_event(_crew.events, SimEvent.Type.CLIMB)).is_true()
	assert_float(absf(me.position.x)).is_less(CrewSim.DECK_X)


func test_swimmers_stay_between_the_banks_and_drift_with_the_current() -> void:
	_crew.setup(1)
	_cargo.setup(PackedInt32Array())
	var me: CrewMember = _crew.members[0]
	me.state = CrewMember.State.SWIMMING
	me.position = Vector2(8.0, 60.0)
	_boat.position.y = 75.0
	_inputs[0].move = Vector2(1.0, 0.0)
	_crew_ticks(120, false)
	assert_float(me.position.x).is_equal_approx(10.5, 0.001)
	assert_float(me.position.y).is_equal_approx(64.0, 0.05)


func test_a_duck_rescues_a_swimmer_left_far_behind() -> void:
	_crew.setup(1)
	_cargo.setup(_types(["ducks"]))
	var me: CrewMember = _crew.members[0]
	me.state = CrewMember.State.SWIMMING
	me.position = Vector2(0.0, 100.0 - CrewSim.RESCUE_DISTANCE - 10.0)
	_cargo.pick_up(_cargo.crates[0], 0)
	me.held = 0
	_crew_ticks(CrewSim.RESCUE_TICKS + 1, false)
	assert_int(me.state).is_equal(CrewMember.State.SEATED)
	assert_bool(_has_event(_crew.events, SimEvent.Type.RESCUE)).is_true()
	assert_int(_cargo.crates[0].zone).is_equal(CrateState.Zone.LOST)
	assert_int(me.held).is_equal(-1)


func test_fishing_a_crate_out_of_the_water_from_the_deck_and_while_swimming() -> void:
	_crew.setup(2)
	_cargo.setup(_types(["ducks", "socks"]))
	var me: CrewMember = _crew.members[0]
	me.position = Vector2(1.0, 0.0)
	_cargo.drop_in_water(_cargo.crates[0], _boat.to_world(Vector2(2.6, 0.0)))
	_inputs[0].press_grab()
	_crew_ticks(1, false)
	assert_int(me.held).is_equal(0)
	var swimmer: CrewMember = _crew.members[1]
	swimmer.state = CrewMember.State.SWIMMING
	swimmer.position = Vector2(-9.0, 100.0)
	_cargo.drop_in_water(_cargo.crates[1], Vector2(-9.5, 100.5))
	_inputs[1].press_grab()
	_crew_ticks(1, false)
	assert_int(swimmer.held).is_equal(1)
	_inputs[1].press_grab()
	_crew_ticks(1, false)
	assert_int(swimmer.held).is_equal(-1)
	assert_int(_cargo.crates[1].zone).is_equal(CrateState.Zone.WATER)
	_cargo.crates[1].position = Vector2(9.0, 300.0)
	_inputs[1].press_grab()
	_crew.events.clear()
	_crew_ticks(1, false)
	assert_bool(_has_event(_crew.events, SimEvent.Type.DENY)).is_true()


func test_pulling_a_swimming_friend_aboard() -> void:
	_crew.setup(2)
	_cargo.setup(PackedInt32Array())
	var me: CrewMember = _crew.members[0]
	var friend: CrewMember = _crew.members[1]
	me.position = Vector2(1.0, 0.0)
	friend.state = CrewMember.State.SWIMMING
	friend.position = _boat.to_world(Vector2(3.2, 0.5))
	_inputs[0].press_grab()
	_crew_ticks(1, false)
	assert_int(friend.state).is_equal(CrewMember.State.STANDING)
	assert_bool(_has_event(_crew.events, SimEvent.Type.PULL)).is_true()
	assert_float(absf(friend.position.x)).is_less(CrewSim.DECK_X)


func test_a_hard_knock_throws_standing_crew_and_their_crate_overboard() -> void:
	_crew.setup(1)
	_cargo.setup(_types(["ducks"]))
	var me: CrewMember = _crew.members[0]
	me.position = Vector2(0.9, 0.0)
	_cargo.pick_up(_cargo.crates[0], 0)
	me.held = 0
	_crew_ticks(40, false, Vector2(-4.0, 0.0))
	assert_int(me.state).is_equal(CrewMember.State.SWIMMING)
	assert_int(me.held).is_equal(-1)
	assert_int(_cargo.crates[0].zone).is_equal(CrateState.Zone.WATER)
	# Seated crew does not care.
	_crew.setup(1)
	_crew.seat_all(_cargo)
	_crew_ticks(40, false, Vector2(-4.0, 0.0))
	assert_int(_crew.members[0].state).is_equal(CrewMember.State.SEATED)


func test_low_bridge_bonks_only_those_who_stand() -> void:
	_crew.setup(2)
	_cargo.setup(PackedInt32Array())
	_crew.seat_all(_cargo)
	_crew.members[1].state = CrewMember.State.STANDING
	_crew.members[1].position = Vector2.ZERO
	assert_int(_crew.bonk_standing(_boat)).is_equal(1)
	assert_int(_crew.members[0].state).is_equal(CrewMember.State.SEATED)
	assert_int(_crew.members[1].state).is_equal(CrewMember.State.SWIMMING)
	assert_float(_crew.members[1].position.y).is_less(_boat.position.y - BoatSpec.HALF_LENGTH)
	assert_bool(_has_event(_crew.events, SimEvent.Type.BONK)).is_true()


func test_stun_stops_walking_and_grabbing_for_a_moment() -> void:
	_crew.setup(1)
	_cargo.setup(_types(["ducks"]))
	_cargo.place_on_deck(_cargo.crates[0], Vector2(0.0, 0.5))
	var me: CrewMember = _crew.members[0]
	me.position = Vector2.ZERO
	_crew.stun_standing(Vector2(0.0, -0.5))
	assert_int(me.stun).is_equal(CrewSim.STUN_TICKS)
	_inputs[0].move = Vector2(0.0, -1.0)
	_inputs[0].press_grab()
	_crew_ticks(1, false)
	assert_int(me.held).is_equal(-1)
	assert_float(me.position.y).is_less(0.0)
	_crew_ticks(CrewSim.STUN_TICKS, false)
	assert_float(me.position.y).is_greater(0.0)


func test_seat_all_puts_carried_crates_down() -> void:
	_crew.setup(2)
	_cargo.setup(_types(["ducks", "socks"]))
	_crew.members[0].position = Vector2(0.0, 0.5)
	_crew.members[0].held = 0
	_cargo.pick_up(_cargo.crates[0], 0)
	_crew.members[1].held = 1
	_cargo.pick_up(_cargo.crates[1], 1)
	_crew.seat_all(_cargo)
	assert_bool(_crew.all_seated()).is_true()
	assert_int(_cargo.crates[0].zone).is_equal(CrateState.Zone.DECK)
	assert_int(_cargo.crates[1].zone).is_equal(CrateState.Zone.DOCK)
	assert_vector(_crew.members[1].position).is_equal(BoatSpec.seat_position(1))
