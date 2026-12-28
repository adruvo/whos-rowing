extends GdUnitTestSuite
## Hands on friends: what the grab key does to somebody, and what keeps it a joke.


func _leg(players: int = 3) -> LegSim:
	var leg: LegSim = SimFixtures.leg_on_river(SimFixtures.straight(), players, [0, 1, 2, 3])
	SimFixtures.cast_off(leg, SimFixtures.inputs(players))
	return leg


## Puts a player on their feet beside the bench of another one, looking at them.
func _beside(leg: LegSim, slot: int, friend: int) -> CrewMember:
	var member: CrewMember = leg.crew.members[slot]
	var bench: Vector2 = leg.crew.members[friend].position
	member.state = CrewMember.State.STANDING
	member.position = bench - Vector2(signf(bench.x) * 0.9, 0.0)
	member.facing = PI * 0.5 * signf(bench.x)
	return member


func _grab(leg: LegSim, member: CrewMember) -> bool:
	return leg.crew.pranks.grab(member, leg.crew, leg.cargo, leg.boat, false)


func test_a_seated_friend_loses_the_hat_and_gets_it_back() -> void:
	var leg: LegSim = _leg()
	var thief: CrewMember = _beside(leg, 0, 1)
	assert_bool(_grab(leg, thief)).is_true()
	assert_int(leg.crew.pranks.hat_at[1]).is_equal(0)
	assert_bool(leg.crew.pranks.wears_other(0)).is_true()
	var event: SimEvent = leg.crew.events.back()
	assert_int(event.type).is_equal(SimEvent.Type.PRANK)
	assert_int(event.who).is_equal(1)
	assert_int(Pranks.trick_of(event.value)).is_equal(Pranks.Trick.HAT)
	assert_int(Pranks.author_of(event.value)).is_equal(0)
	# The owner takes it back without waiting for anything.
	leg.crew.members[0].state = CrewMember.State.SEATED
	leg.crew.members[0].position = BoatSpec.seat_position(0)
	assert_bool(_grab(leg, _beside(leg, 1, 0))).is_true()
	assert_int(leg.crew.pranks.hat_at[1]).is_equal(1)


func test_a_rower_takes_the_hat_beside_them_without_getting_up() -> void:
	var leg: LegSim = _leg(2)
	for member: CrewMember in leg.crew.members:
		member.state = CrewMember.State.SEATED
		member.position = BoatSpec.seat_position(member.seat)
	var pranks: Pranks = leg.crew.pranks
	assert_bool(pranks.snatch(leg.crew.members[0], leg.crew, leg.boat)).is_true()
	assert_int(pranks.hat_at[1]).is_equal(0)
	assert_int(leg.crew.members[0].state).is_equal(CrewMember.State.SEATED)
	assert_bool(pranks.snatch(leg.crew.members[1], leg.crew, leg.boat)).is_true()
	assert_int(pranks.hat_at[1]).is_equal(1)
	# Straight away again: the friend is left alone for a while.
	assert_bool(pranks.snatch(leg.crew.members[0], leg.crew, leg.boat)).is_false()
	# A friend on another bench is too far for somebody who sits.
	leg.crew.members[0].position.y += 1.5
	assert_bool(pranks.snatch(leg.crew.members[1], leg.crew, leg.boat)).is_false()


func test_a_bare_head_has_nothing_to_take() -> void:
	var leg: LegSim = _leg()
	leg.crew.pranks.bare[1] = 1
	assert_bool(_grab(leg, _beside(leg, 0, 1))).is_false()


func test_hats_go_home_when_the_thief_falls_in() -> void:
	var leg: LegSim = _leg()
	var thief: CrewMember = _beside(leg, 0, 1)
	_grab(leg, thief)
	thief.position = Vector2(CrewSim.DECK_X + 0.2, 0.0)
	leg.step(SimFixtures.inputs(3))
	assert_int(thief.state).is_equal(CrewMember.State.SWIMMING)
	assert_int(leg.crew.pranks.hat_at[1]).is_equal(1)


func test_a_crate_sits_on_a_head_for_a_while_and_never_goes_overboard() -> void:
	var leg: LegSim = _leg()
	var joker: CrewMember = _beside(leg, 0, 1)
	var crate: CrateState = leg.cargo.crates[2]
	leg.cargo.pick_up(crate, 0)
	joker.held = crate.id
	assert_bool(_grab(leg, joker)).is_true()
	assert_int(joker.held).is_equal(-1)
	assert_int(leg.crew.members[1].held).is_equal(crate.id)
	assert_int(crate.holder).is_equal(1)
	assert_int(leg.cargo.aboard_count()).is_equal(4)
	for tick: int in Pranks.BALANCE + 5:
		leg.crew.pranks.step(leg.crew, leg.cargo, 0.0)
	assert_int(leg.crew.members[1].held).is_equal(-1)
	assert_int(crate.zone).is_equal(CrateState.Zone.DECK)


func test_a_knock_or_getting_up_brings_the_crate_down() -> void:
	var leg: LegSim = _leg()
	for way: int in 2:
		var victim: CrewMember = leg.crew.members[1]
		leg.cargo.pick_up(leg.cargo.crates[0], 1)
		victim.held = 0
		if way == 0:
			leg.crew.pranks.step(leg.crew, leg.cargo, Pranks.TOPPLE + 0.1)
		else:
			var inputs: Array[PlayerInput] = SimFixtures.inputs(3)
			inputs[1].interact = victim.last_interact + 1
			leg.step(inputs)
			assert_int(victim.state).is_equal(CrewMember.State.STANDING)
		assert_int(victim.held).is_equal(-1)
		assert_int(leg.cargo.crates[0].zone).is_equal(CrateState.Zone.DECK)


func test_a_standing_friend_flies_onto_the_own_bench() -> void:
	var leg: LegSim = _leg()
	var friend: CrewMember = leg.crew.members[1]
	friend.state = CrewMember.State.STANDING
	friend.position = Vector2(0.6, 0.0)
	leg.cargo.pick_up(leg.cargo.crates[3], 1)
	friend.held = 3
	var member: CrewMember = leg.crew.members[0]
	member.state = CrewMember.State.STANDING
	member.position = Vector2(-0.4, 0.0)
	member.facing = PI * 0.5
	# Stacked away: no crate is nearer to the hands than the friend.
	for id: int in 3:
		leg.cargo.crates[id].position = Vector2(-0.8, -1.7)
	assert_bool(_grab(leg, member)).is_true()
	assert_int(friend.state).is_equal(CrewMember.State.SEATED)
	assert_vector(friend.position).is_equal(BoatSpec.seat_position(1))
	assert_int(friend.held).is_equal(-1)
	assert_int(leg.cargo.crates[3].zone).is_equal(CrateState.Zone.DECK)


func test_a_honk_right_behind_somebody_costs_the_stroke_but_no_blame() -> void:
	var leg: LegSim = _leg()
	var inputs: Array[PlayerInput] = SimFixtures.inputs(3)
	inputs[1].row = 1.0
	for tick: int in 4:
		leg.step(inputs)
	assert_int(leg.oars[1].phase).is_equal(OarSim.Phase.PULL)
	_beside(leg, 0, 1)
	inputs[0].honk += 1
	leg.step(inputs)
	assert_int(leg.oars[1].phase).is_equal(OarSim.Phase.RECOVER)
	assert_int(leg.crew_log.count(CrewLog.Stat.CRABS, 1)).is_equal(0)
	# From the bench a honk is only a honk.
	assert_int(leg.crew.pranks.honk(leg.crew.members[2], leg.crew, leg.boat)).is_equal(-1)


func test_nobody_is_pranked_again_and_again() -> void:
	var leg: LegSim = _leg()
	var pranks: Pranks = leg.crew.pranks
	var done: int = 0
	for tick: int in 3000:
		var joker: CrewMember = _beside(leg, 0 if tick % 2 == 0 else 2, 1)
		if pranks.honk(joker, leg.crew, leg.boat) == 1:
			done += 1
			assert_int(pranks.honk(joker, leg.crew, leg.boat)).is_equal(-1)
		pranks.step(leg.crew, leg.cargo, 0.0)
	assert_int(done).is_equal(Pranks.MOST)


func test_at_the_dock_only_hats_can_be_taken() -> void:
	var leg: LegSim = _leg()
	var pranks: Pranks = leg.crew.pranks
	var joker: CrewMember = _beside(leg, 0, 1)
	leg.crew.members[1].state = CrewMember.State.STANDING
	assert_bool(pranks.grab(joker, leg.crew, leg.cargo, leg.boat, true)).is_false()
	leg.crew.members[1].state = CrewMember.State.SEATED
	assert_bool(pranks.grab(joker, leg.crew, leg.cargo, leg.boat, true)).is_true()


func test_a_crate_nearer_to_the_hands_comes_first() -> void:
	var places: PackedVector2Array = [Vector2(0.0, 1.6), Vector2(0.85, 2.5)]
	var states: PackedByteArray = [CrewMember.State.STANDING, CrewMember.State.SEATED]
	var facing: Vector2 = Vector2(0.7, 0.7)
	assert_int(Pranks.aim(0, facing, places, states, PackedVector2Array())).is_equal(1)
	assert_int(Pranks.aim(0, facing, places, states, [Vector2(0.5, 2.0)])).is_equal(-1)
	assert_int(Pranks.aim(0, -facing, places, states, PackedVector2Array())).is_equal(-1)
	states[1] = CrewMember.State.AWAY
	assert_int(Pranks.aim(0, facing, places, states, PackedVector2Array())).is_equal(-1)
