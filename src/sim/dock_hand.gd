class_name DockHand
extends RefCounted
## The ducks help with the loading: while people carry crates, every duck of the boat throws one
## aboard now and then. A lone rower is on the water in a third of the time.

## Time between two crates of one duck, and before its first one (ticks).
const EVERY: int = 54
const FIRST: int = 40
## Ducks stop here: a boat stacked higher only loses it again.
const ENOUGH: int = 8


## One tick at the dock.
static func step(leg: LegSim) -> void:
	for seat: int in leg.oars.size():
		var since: int = leg.tick - FIRST - seat * (EVERY / 3)
		if leg.is_duck_at(seat) and since >= 0 and since % EVERY == 0:
			_throw(leg, seat)


## Takes the crate farthest from everybody, so nobody loses the one they are about to grab.
static func _throw(leg: LegSim, seat: int) -> void:
	if leg.cargo.aboard_count() >= ENOUGH:
		return
	var best: CrateState = null
	var most: float = -1.0
	for crate: CrateState in leg.cargo.crates:
		if crate.zone != CrateState.Zone.DOCK:
			continue
		var room: float = INF
		for member: CrewMember in leg.crew.members:
			room = minf(room, member.position.distance_to(crate.position))
		if room > most:
			most = room
			best = crate
	if best == null:
		return
	var spot: Vector2 = leg.cargo.free_spot(best.position.y)
	if spot != Vector2.INF and leg.cargo.place_on_deck(best, spot):
		leg.events.append(
			SimEvent.create(SimEvent.Type.DUCK_LOAD, seat, float(best.id), leg.boat.to_world(spot))
		)
