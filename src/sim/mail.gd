class_name Mail
extends RefCounted
## The parcels of a leg (docs/forks.md): which crate is for which pier, what the people there do
## with what is thrown at them, and what they pay. One crate per pier carries its mark.

## What a client pays on top of the worth of a crate: a share of it, and coins.
const EXTRA: float = 0.2
const TIP: int = 6
## A village waits for its parcel longer than anybody on the mail river.
const VILLAGE_TIP: int = 22
## Until the client has turned round and throws something back (ticks).
const TURN: int = 24
const WRONG_TURN: int = 9
## Farther than this (m) nobody on a pier throws after a boat.
const REACH: float = 17.0
## From here on (m) hands look for the parcel of the next pier.
const NEAR: float = 45.0

## Per crate the mark on it: 0 for none, 1..3 like the piers of the river.
var marks: PackedByteArray = PackedByteArray()
## One bit per pier that got its parcel.
var served: int = 0
var earned: int = 0
## Marked crates that came down where nobody could catch them, and all others that did.
var tries: int = 0
var hits: int = 0

## What the people on the piers hold: (crate, pier, ticks left).
var _hands: Array[Vector3i] = []


func setup(river: River, crates: int) -> void:
	marks.resize(crates)
	marks.fill(0)
	var rng: SimRng = SimRng.new(river.seed_value + river.leg_index * 31 + 5)
	for index: int in mini(river.piers.size(), crates):
		var id: int = rng.range_int(0, crates - 1)
		while marks[id] != 0:
			id = (id + 1) % crates
		marks[id] = mark_of(river, index)


static func mark_of(river: River, pier: int) -> int:
	return clampi(roundi(river.piers[pier].w), 1, 3)


## Whoever stays on the dock gives the mark to a crate that sails.
func cast_off(cargo: CargoSim) -> void:
	for id: int in mini(marks.size(), cargo.crates.size()):
		if marks[id] == 0 or cargo.crates[id].is_aboard():
			continue
		for other: int in marks.size():
			if marks[other] == 0 and cargo.crates[other].is_aboard():
				marks[other] = marks[id]
				break
		marks[id] = 0


## The pier within reach of a place, -1 for none.
static func pier_near(river: River, at: Vector2, reach: float) -> int:
	for index: int in river.piers.size():
		var pier: Vector4 = river.piers[index]
		if at.distance_to(Vector2(pier.x, pier.y)) <= reach:
			return index
	return -1


## The next pier down the river that still waits, -1 for none. Those in the other arm do not count.
func next_pier(river: River, y: float) -> int:
	for index: int in river.piers.size():
		var pier: Vector4 = river.piers[index]
		if pier.y < y or served & (1 << index) != 0:
			continue
		if river.is_forked(pier.y) and river.side_at(Vector2(pier.x, pier.y)) != river.wish:
			continue
		return index
	return -1


## The crate for a pier, -1 when nobody has it any more.
func crate_for(river: River, pier: int, cargo: CargoSim) -> int:
	for id: int in mini(marks.size(), cargo.crates.size()):
		if marks[id] == mark_of(river, pier) and cargo.crates[id].is_aboard():
			return id
	return -1


## Somebody on a pier has caught a crate. Returns true when it was the right one.
func caught(river: River, crate: CrateState, pier: int) -> bool:
	var is_right: bool = (
		marks[crate.id] == mark_of(river, pier) if crate.id < marks.size() else false
	)
	if is_right:
		served |= 1 << pier
		earned += worth(crate, river.is_forked(river.piers[pier].y))
		marks[crate.id] = 0
		hits += 1
	_hands.append(Vector3i(crate.id, pier, TURN if is_right else WRONG_TURN))
	return is_right


static func worth(crate: CrateState, is_village: bool = false) -> int:
	var tip: int = VILLAGE_TIP if is_village else TIP
	return roundi(float(CrateDefs.payout(crate.type, crate.condition)) * (1.0 + EXTRA)) + tip


## One tick: throws back what the people on the piers hold.
func step(leg: LegSim, rng: SimRng) -> void:
	var next: int = next_pier(leg.river, leg.boat.position.y - 5.0)
	var is_near: bool = next >= 0 and leg.river.piers[next].y - leg.boat.position.y < NEAR
	leg.cargo.wanted = crate_for(leg.river, next, leg.cargo) if is_near else -1
	for index: int in range(_hands.size() - 1, -1, -1):
		var hand: Vector3i = _hands[index]
		hand.z -= 1
		_hands[index] = hand
		if hand.z > 0:
			continue
		_hands.remove_at(index)
		var crate: CrateState = leg.cargo.crates[hand.x]
		var pier: Vector4 = leg.river.piers[hand.y]
		var at: Vector2 = Vector2(pier.x, pier.y)
		if served & (1 << hand.y) != 0:
			crate.type = rng.weighted_index(
				CrateDefs.weights(leg.river.river_index, leg.river.leg_index)
			)
			crate.condition = 1.0
			crate.stress = 0.0
		leg.throws.from_pier(leg, crate, hand.y, at, rng)


func packed() -> int:
	var bits: int = 0
	for id: int in mini(marks.size(), 16):
		bits |= marks[id] << (id * 2)
	return bits


static func mark_in(bits: int, id: int) -> int:
	return (bits >> (id * 2)) & 3 if id < 16 else 0


## Goes on from a picture.
func adopt(bits: int, new_served: int, new_earned: int) -> void:
	for id: int in marks.size():
		marks[id] = Mail.mark_in(bits, id)
	served = new_served
	earned = new_earned
	_hands.clear()
