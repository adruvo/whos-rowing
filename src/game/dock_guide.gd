class_name DockGuide
extends RefCounted
## Where the arrow at the first dock of a voyage points: a crate to fetch, the place on
## the deck to put it, and in the end the own seat. Says it all without a word.

const NOWHERE: Vector2 = Vector2.INF


## A point in boat axes, NOWHERE when the player needs no help.
static func target(snapshot: LegSnapshot, slot: int) -> Vector2:
	if snapshot.phase != LegSim.Phase.DOCK or snapshot.leg > 0:
		return NOWHERE
	if slot < 0 or slot >= snapshot.player_state.size():
		return NOWHERE
	if snapshot.player_state[slot] != CrewMember.State.STANDING:
		return NOWHERE
	if snapshot.player_held[slot] >= 0:
		return CargoSim.deck_slot(snapshot.crate_zone.count(CrateState.Zone.DECK))
	var here: Vector2 = snapshot.player_position[slot]
	var best: Vector2 = NOWHERE
	for id: int in snapshot.crate_zone.size():
		if snapshot.crate_zone[id] != CrateState.Zone.DOCK:
			continue
		var at: Vector2 = snapshot.crate_position[id]
		if here.distance_to(at) < here.distance_to(best):
			best = at
	return best if best.is_finite() else BoatSpec.seat_position(slot)
