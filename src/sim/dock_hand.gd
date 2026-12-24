class_name DockHand
extends RefCounted
## Help with the loading. While people carry crates, every duck of the boat throws one aboard now
## and then. Whoever sits at an oar works the rope of the crane instead: rowing at the dock hoists
## crates aboard, so the first one who is ready has something to do and shortens the wait.

## Time between two crates of one duck, and before its first one (ticks).
const EVERY: int = 54
const FIRST: int = 40
## Nobody hoists more than this: a boat stacked higher only loses it again. More goes by hand.
const ENOUGH: int = 8
const ALL: int = 99
## Strokes of the crew for one crate.
const STROKES: int = 2
## The boat does not leave under a crew that is still hoisting: so long after a stroke (ticks).
const PAUSE: int = 32
## Once half of the crew sits, the others have this long (ticks).
const LAST_CALL: int = 20 * LegSim.TICKS_PER_SECOND

## Strokes since the last crate, and the ticks since the last stroke.
var _strokes: int = 0
var _since: int = PAUSE


## One tick at the dock: the help and the countdown. Returns true when the boat leaves.
func is_leaving(leg: LegSim, inputs: Array[PlayerInput]) -> bool:
	var is_hoisting: bool = _help(leg, inputs)
	leg.dock_ticks_left -= 1
	if leg.crew.seated_count() * 2 >= leg.crew.active_count() and leg.cargo.aboard_count() > 0:
		leg.dock_ticks_left = mini(leg.dock_ticks_left, LAST_CALL)
	if leg.crew.all_seated() and leg.cargo.aboard_count() > 0 and not is_hoisting:
		if leg.cast_off_ticks < 0:
			leg.cast_off_ticks = LegSim.CAST_OFF_TICKS
		leg.cast_off_ticks -= 1
	else:
		leg.cast_off_ticks = -1
	if leg.cast_off_ticks != 0 and leg.dock_ticks_left > 0:
		return false
	# What is left tells a new captain how long the crew stood here (LegResume).
	leg.dock_ticks_left = maxi(LegSim.DOCK_SECONDS * LegSim.TICKS_PER_SECOND - leg.tick, 0)
	return true


## Returns true while the crew hoists crates.
func _help(leg: LegSim, inputs: Array[PlayerInput]) -> bool:
	for seat: int in leg.oars.size():
		if not leg.is_duck_at(seat):
			_row(leg, seat, inputs[leg.seat_owner[seat]])
			continue
		var since: int = leg.tick - FIRST - seat * (EVERY / 3)
		if since >= 0 and since % EVERY == 0:
			_throw(leg, seat)
	_since += 1
	return _since < PAUSE and _has_work(leg)


## How many crates are hoisted. A crew that promised every single one gets help with all of them.
static func enough(contract: String) -> int:
	return ALL if contract == "full_load" else ENOUGH


## Whether rowing at the dock still brings a crate.
static func _has_work(leg: LegSim) -> bool:
	return (
		leg.cargo.aboard_count() < enough(leg.contract)
		and leg.cargo.count_in(CrateState.Zone.DOCK) > 0
	)


func _row(leg: LegSim, seat: int, input: PlayerInput) -> void:
	var member: CrewMember = leg.crew.members[leg.seat_owner[seat]]
	var is_seated: bool = member.state == CrewMember.State.SEATED
	var oar: OarSim = leg.oars[seat]
	var change: OarSim.Change = oar.step(
		input.row if is_seated else 0.0, input.back if is_seated else 0.0
	)
	if change != OarSim.Change.STARTED:
		return
	var at: Vector2 = leg.boat.to_world(BoatSpec.seat_position(seat) * Vector2(2.4, 1.0))
	leg.events.append(SimEvent.create(SimEvent.Type.STROKE, seat, float(oar.direction), at))
	if not _has_work(leg):
		return
	_since = 0
	_strokes += 1
	if _strokes >= STROKES:
		_strokes = 0
		_throw(leg, seat)


## Takes the crate farthest from everybody, so nobody loses the one they are about to grab.
static func _throw(leg: LegSim, seat: int) -> void:
	if leg.cargo.aboard_count() >= enough(leg.contract):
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
		var type: SimEvent.Type = (
			SimEvent.Type.DUCK_LOAD if leg.is_duck_at(seat) else SimEvent.Type.HOIST
		)
		leg.events.append(SimEvent.create(type, seat, float(best.id), leg.boat.to_world(spot)))
