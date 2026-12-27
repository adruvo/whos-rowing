class_name DoubleOar
extends RefCounted
## Whoever sits beside an empty bench has both oars (docs/stations.md). They pull weaker than two
## people and are in time with nobody, but the boat goes on while the other one works.

## Share of a full stroke that each of the two oars has.
const PULL: float = 0.7
## Left or right held this far eases an oar, all the way lifts it.
const EASE_FROM: float = 0.25


## The other seat of a bench.
static func mate_of(seat: int) -> int:
	return seat ^ 1


## The seat whose rower pulls the oar of this seat: itself, the other one of the bench, or -1 when
## nobody does.
static func hands_on(leg: LegSim, seat: int) -> int:
	if leg.is_duck_at(seat) or _sits(leg, seat):
		return seat
	if leg.crew.taken_seats & (1 << seat):
		return -1
	var mate: int = mate_of(seat)
	if mate >= leg.oars.size() or not (leg.is_duck_at(mate) or _sits(leg, mate)):
		return -1
	return mate


## The slot of the player who pulls the oar of this seat, -1 for a duck or nobody.
static func rower_of(leg: LegSim, seat: int) -> int:
	var hands: int = hands_on(leg, seat)
	return -1 if hands < 0 or leg.is_duck_at(hands) else leg.seat_owner[hands]


## Somebody has both oars of this bench.
static func is_double(leg: LegSim, seat: int) -> bool:
	var mate: int = mate_of(seat)
	if mate >= leg.oars.size():
		return false
	var here: int = hands_on(leg, seat)
	return here >= 0 and here == hands_on(leg, mate)


## Left and right while somebody has both oars, 1 for an oar that pulls as it is pulled.
static func ease_of(leg: LegSim, seat: int, input: PlayerInput) -> float:
	if absf(input.move.x) <= EASE_FROM or not is_double(leg, seat):
		return 1.0
	return eased(1.0, BoatSpec.seat_side(seat), input.move.x)


## Share of a full stroke an oar has.
static func strength(leg: LegSim, seat: int) -> float:
	return PULL if is_double(leg, seat) and not leg.kits.is_one_two() else 1.0


## The same as is_double out of a picture of the leg.
static func is_shown(snapshot: LegSnapshot, seat: int) -> bool:
	var mate: int = mate_of(seat)
	if maxi(seat, mate) >= snapshot.oar_owner.size() or snapshot.phase != LegSim.Phase.RIVER:
		return false
	if snapshot.is_taken(seat) or snapshot.is_taken(mate):
		return false
	return _shown_at(snapshot, seat) != _shown_at(snapshot, mate)


## What one hand does with an oar on a side (-1 or 1) while the player leans to steer: the oar on
## the side the boat should turn to rests.
static func eased(power: float, side: int, steer: float) -> float:
	var over: float = maxf(steer * float(side) - EASE_FROM, 0.0) / (1.0 - EASE_FROM)
	return power * clampf(1.0 - over * 1.2, 0.0, 1.0)


static func _sits(leg: LegSim, seat: int) -> bool:
	var slot: int = leg.seat_owner[seat]
	return slot >= 0 and leg.crew.members[slot].state == CrewMember.State.SEATED


static func _shown_at(snapshot: LegSnapshot, seat: int) -> bool:
	var slot: int = snapshot.oar_owner[seat]
	return slot < 0 or snapshot.player_state[slot] == CrewMember.State.SEATED
