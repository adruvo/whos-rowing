class_name Pranks
extends RefCounted
## Hands on friends: take a hat, put a crate on a head, throw somebody onto their bench, honk in an
## ear (docs/whose-fault.md). No button of its own: it depends on whom somebody looks at.
## What makes it a joke and no torment is in _may(): a pause after each and few per leg.

enum Trick { NONE, HAT, HAT_BACK, HEAD, TOSS, EAR }

## How far the hands reach (m), and how directly one has to look at the friend.
const REACH: float = 1.45
const FACING: float = 0.45
const HANDS: float = 0.75
const EAR_REACH: float = 1.7
const SAME_BENCH: float = 0.3
## Nobody is pranked again so soon (ticks), and not more often on one leg.
const PAUSE: int = 240
const MOST: int = 3
## How long a crate stays on a head, and the knock (m/s) that brings it down.
const BALANCE: int = 150
const TOPPLE: float = 0.55
## Event value: the trick times this, plus who did it.
const PACK: int = 8

## Per player: who wears their hat. Their own slot when it is where it belongs.
var hat_at: PackedByteArray = PackedByteArray()
## Bare heads: there is nothing to take.
var bare: PackedByteArray = PackedByteArray()

var _pause: PackedInt32Array = PackedInt32Array()
var _count: PackedInt32Array = PackedInt32Array()
var _balance: PackedInt32Array = PackedInt32Array()


static func pack(trick: Trick, by: int) -> float:
	return float(trick * PACK + by)


static func trick_of(value: float) -> Trick:
	return clampi(roundi(value) / PACK, 0, Trick.size() - 1) as Trick


static func author_of(value: float) -> int:
	return maxi(roundi(value), 0) % PACK


func fit(players: int) -> void:
	while hat_at.size() < players:
		hat_at.append(hat_at.size())
		bare.append(0)
		_pause.append(0)
		_count.append(0)
		_balance.append(0)


## Whom the hands of somebody at a point reach, -1 for nobody. Only people sitting or standing in
## the boat, and only when no crate is nearer to the hands. states: CrewMember.State per slot.
static func aim(
	slot: int,
	facing: Vector2,
	places: PackedVector2Array,
	states: PackedByteArray,
	crates: PackedVector2Array
) -> int:
	var here: Vector2 = places[slot]
	var hands: Vector2 = here + facing * HANDS
	var best: int = -1
	var least: float = INF
	for other: int in places.size():
		if other == slot or states[other] > CrewMember.State.STANDING:
			continue
		var way: Vector2 = places[other] - here
		if way.length() > REACH or (way.length() > 0.3 and way.normalized().dot(facing) < FACING):
			continue
		if places[other].distance_to(hands) < least:
			least = places[other].distance_to(hands)
			best = other
	for crate: Vector2 in crates:
		if crate.distance_to(hands) < least and crate.distance_to(here) < CrewSim.GRAB_REACH:
			return -1
	return best


## What the grab key would do to a friend.
static func trick_for(
	slot: int, friend: int, state: int, is_loaded: bool, has_crate: bool, wearer: PackedByteArray
) -> Trick:
	if friend < 0:
		return Trick.NONE
	var sits: bool = state == CrewMember.State.SEATED
	if is_loaded:
		return Trick.HEAD if sits and not has_crate else Trick.NONE
	if slot < wearer.size() and wearer[slot] == friend:
		return Trick.HAT_BACK
	if not sits:
		return Trick.TOSS
	return Trick.HAT if wearer.has(friend) else Trick.NONE


## Somebody pressed grab. True when that was a prank and no crate is to be touched.
func grab(member: CrewMember, crew: CrewSim, cargo: CargoSim, boat: BoatSim, docked: bool) -> bool:
	var places: PackedVector2Array = PackedVector2Array()
	var states: PackedByteArray = PackedByteArray()
	for other: CrewMember in crew.members:
		places.append(other.position)
		states.append(other.state)
	var crates: PackedVector2Array = PackedVector2Array()
	for crate: CrateState in cargo.crates if member.held < 0 else ([] as Array[CrateState]):
		if crate.zone == CrateState.Zone.DECK or (docked and crate.zone == CrateState.Zone.DOCK):
			crates.append(crate.position)
	var friend_slot: int = aim(member.slot, member.facing_vector(), places, states, crates)
	if friend_slot < 0:
		return false
	var friend: CrewMember = crew.members[friend_slot]
	var trick: Trick = trick_for(
		member.slot, friend_slot, friend.state, member.held >= 0, friend.held >= 0, hat_at
	)
	match trick:
		Trick.HAT_BACK:
			hat_at[member.slot] = member.slot
		Trick.HAT:
			if not _may(friend_slot) or not _take_hat(member.slot, friend_slot):
				return false
		Trick.HEAD:
			if docked or not _may(friend_slot):
				return false
			friend.held = member.held
			cargo.crates[friend.held].holder = friend_slot
			member.held = -1
			_balance[friend_slot] = BALANCE
		Trick.TOSS:
			if docked or not _may(friend_slot):
				return false
			_throw(friend, cargo)
		_:
			return false
	if trick != Trick.HAT_BACK:
		_pause[friend_slot] = PAUSE
		_count[friend_slot] += 1
	var at: Vector2 = boat.to_world(friend.position)
	crew.events.append(
		SimEvent.create(SimEvent.Type.PRANK, friend_slot, pack(trick, member.slot), at)
	)
	return true


## Who sits on the same bench, -1 for nobody. A crew of two sits like that all the time: with both
## at the oars nobody has a hand on anybody, unless it works from there.
static func beside(slot: int, places: PackedVector2Array, states: PackedByteArray) -> int:
	if states[slot] != CrewMember.State.SEATED:
		return -1
	for other: int in places.size():
		if other == slot or states[other] != CrewMember.State.SEATED:
			continue
		if absf(places[other].y - places[slot].y) < SAME_BENCH:
			return other
	return -1


## A rower pressed grab: the hat of whoever sits beside them, or the own one back. No oar stops.
func snatch(member: CrewMember, crew: CrewSim, boat: BoatSim) -> bool:
	var places: PackedVector2Array = PackedVector2Array()
	var states: PackedByteArray = PackedByteArray()
	for other: CrewMember in crew.members:
		places.append(other.position)
		states.append(other.state)
	var friend: int = beside(member.slot, places, states)
	var trick: Trick = trick_for(member.slot, friend, CrewMember.State.SEATED, false, false, hat_at)
	if member.held >= 0 or trick == Trick.NONE:
		return false
	if trick == Trick.HAT_BACK:
		hat_at[member.slot] = member.slot
	elif not _may(friend) or not _take_hat(member.slot, friend):
		return false
	else:
		_pause[friend] = PAUSE
		_count[friend] += 1
	var at: Vector2 = boat.to_world(crew.members[friend].position)
	crew.events.append(SimEvent.create(SimEvent.Type.PRANK, friend, pack(trick, member.slot), at))
	return true


## A crate that was thrown came down on a head: it stays there as long as one that was put there.
func crown(slot: int) -> void:
	_balance[slot] = BALANCE


## Somebody honked on their feet. The slot of the rower who had it right in the ear, else -1.
func honk(member: CrewMember, crew: CrewSim, boat: BoatSim) -> int:
	if member.state != CrewMember.State.STANDING:
		return -1
	for friend: CrewMember in crew.members:
		var way: Vector2 = friend.position - member.position
		if friend == member or friend.state != CrewMember.State.SEATED or way.length() > EAR_REACH:
			continue
		if way.normalized().dot(member.facing_vector()) < FACING or not _may(friend.slot):
			continue
		_pause[friend.slot] = PAUSE
		_count[friend.slot] += 1
		var value: float = pack(Trick.EAR, member.slot)
		var at: Vector2 = boat.to_world(friend.position)
		crew.events.append(SimEvent.create(SimEvent.Type.PRANK, friend.slot, value, at))
		return friend.slot
	return -1


## A honk on the river. Whoever has it in the ear loses the stroke.
func startle(member: CrewMember, leg: LegSim) -> void:
	if leg.phase != LegSim.Phase.RIVER:
		return
	var friend: int = honk(member, leg.crew, leg.boat)
	if friend >= 0 and leg.oars[leg.crew.members[friend].seat].startle():
		leg.rhythm.stroke_ended(leg.crew.members[friend].seat)


## One tick: pauses run out and crates come off heads.
func step(crew: CrewSim, cargo: CargoSim, knock: float) -> void:
	for member: CrewMember in crew.members:
		var slot: int = member.slot
		_pause[slot] = maxi(_pause[slot] - 1, 0)
		if member.state != CrewMember.State.SEATED or member.held < 0:
			continue
		_balance[slot] -= 1
		if _balance[slot] <= 0 or knock > TOPPLE:
			unload(member, cargo)


## A crate on a head slides onto the deck, never over the rail.
func unload(member: CrewMember, cargo: CargoSim) -> void:
	if member.held < 0:
		return
	var crate: CrateState = cargo.crates[member.held]
	if not cargo.place_on_deck(crate, member.position * Vector2(0.5, 0.6)):
		var spot: Vector2 = cargo.free_spot(member.position.y)
		if not spot.is_finite() or not cargo.place_on_deck(crate, spot):
			return
	member.held = -1
	cargo.events.append(SimEvent.create(SimEvent.Type.CRATE_DROP, crate.id, 0.0, Vector2.ZERO))


## A thief in the water, or gone: every hat goes home.
func let_go(slot: int) -> void:
	for owner: int in hat_at.size():
		if hat_at[owner] == slot:
			hat_at[owner] = owner


## True when somebody has a hat of somebody else on.
func wears_other(slot: int) -> bool:
	for owner: int in hat_at.size():
		if owner != slot and hat_at[owner] == slot:
			return true
	return false


func _may(slot: int) -> bool:
	return _pause[slot] <= 0 and _count[slot] < MOST


## The own hat of the friend first, else one the friend has taken.
func _take_hat(by: int, friend: int) -> bool:
	var owner: int = friend
	if hat_at[friend] != friend or bare[friend] == 1:
		owner = -1
		for other: int in hat_at.size():
			if hat_at[other] == friend and bare[other] == 0:
				owner = other
	if owner < 0:
		return false
	hat_at[owner] = by
	return true


func _throw(friend: CrewMember, cargo: CargoSim) -> void:
	friend.state = CrewMember.State.SEATED
	friend.position = BoatSpec.seat_position(friend.seat)
	friend.facing = 0.0
	friend.stun = 0
	friend.scoop = 0
	unload(friend, cargo)
