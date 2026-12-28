class_name TroubleCustoms
extends Trouble
## The inspector of the river customs. His boat goes ahead of the crew's, and every now and then he
## lifts his telescope: whoever then puts an oar in the water or walks about has something to hide.
## Too many marks in his book and he takes a crate. A crate over the rail makes him forget two.
##
## Record: place and way of his boat in the world, phase HERE while he looks somewhere else and BUSY
## while the telescope is up, progress how far that has come, count the marks, who the last sinner.

## How far ahead of the boat he keeps (m).
const AHEAD: float = 8.5
const ASIDE: float = 2.8
## He lifts the telescope for so long before he sees anything (ticks).
const LIFTS: int = 42
## How long he looks, and somewhere else, at least and at most (ticks).
const LOOKS: Vector2i = Vector2i(75, 125)
const RESTS: Vector2i = Vector2i(210, 330)
## So many marks and it is over, by the number of the crew.
const MARKS: PackedFloat32Array = [4.0, 4.0, 5.0, 5.0]
const FORGETS: int = 2
## Somebody who has moved so far across the deck was not standing still (m).
const STILL: float = 0.45
const TURN: float = 0.12

var _until: int = RESTS.x
var _spots: PackedVector2Array = PackedVector2Array()
var _is_marked: bool = false


func _arrive(leg: LegSim, _y: float) -> void:
	now.place = _post(leg)
	now.who = TroubleRecord.NOBODY


func adopt(leg: LegSim, picture: TroubleRecord, rng: SimRng) -> void:
	super(leg, picture, rng)
	_until = LIFTS + LOOKS.x if now.phase == TroubleRecord.Phase.BUSY else RESTS.x


static func marks(players: int) -> int:
	return roundi(StageDefs.for_crew(MARKS, players))


## True once nobody may move.
static func is_looking(record: TroubleRecord) -> bool:
	return record.phase == TroubleRecord.Phase.BUSY and record.progress >= 1.0


func _step(leg: LegSim) -> void:
	_row_ahead(leg)
	match now.phase:
		TroubleRecord.Phase.COMING:
			enter(TroubleRecord.Phase.HERE)
			tell(leg, Beat.HERE)
			_until = RESTS.x
		TroubleRecord.Phase.HERE:
			now.progress = 0.0
			# Nobody can stand still in a waterfall, or while everybody leans over one.
			if ticks >= _until and not leg.boat.is_airborne() and not leg.deeds.hanging:
				_until = LIFTS + _rng.range_int(LOOKS.x, LOOKS.y)
				_is_marked = false
				_spots.clear()
				enter(TroubleRecord.Phase.BUSY)
				tell(leg, Beat.MOVES)
		TroubleRecord.Phase.BUSY:
			now.progress = minf(float(ticks) / float(LIFTS), 1.0)
			if ticks >= _until:
				_until = _rng.range_int(RESTS.x, RESTS.y)
				enter(TroubleRecord.Phase.HERE)
				if not _is_marked:
					tell(leg, Beat.HIT)
			elif is_looking(now):
				_watch_the_deck(leg)


func stroked(leg: LegSim, seat: int, _is_forward: bool) -> void:
	if is_looking(now) and not leg.is_duck_at(seat):
		_mark(leg, DoubleOar.rower_of(leg, seat))


func _watch_the_deck(leg: LegSim) -> void:
	var is_first: bool = _spots.size() != leg.crew.members.size()
	if is_first:
		_spots.resize(leg.crew.members.size())
	for member: CrewMember in leg.crew.members:
		if is_first:
			_spots[member.slot] = member.position
		elif member.state != CrewMember.State.STANDING or member.stun > 0:
			_spots[member.slot] = member.position
		elif member.position.distance_to(_spots[member.slot]) > STILL:
			_mark(leg, member.slot)


## One mark for a look, whoever else moves.
func _mark(leg: LegSim, slot: int) -> void:
	if _is_marked or now.is_over():
		return
	_is_marked = true
	now.who = slot
	now.count += 1
	tell(leg, Beat.SLIP, slot)
	if now.count >= marks(leg.crew.active_count()):
		_confiscate(leg)


func _confiscate(leg: LegSim) -> void:
	var best: CrateState = null
	for crate: CrateState in leg.cargo.crates:
		if crate.zone == CrateState.Zone.DECK:
			if best == null or CrateDefs.VALUES[crate.type] > CrateDefs.VALUES[best.type]:
				best = crate
	if best != null:
		take(best)
		now.goods = best.id
	finish(leg, TroubleRecord.Phase.WON)


## A present for the inspector.
func fed(leg: LegSim, crate: CrateState, slot: int) -> void:
	take(crate)
	now.count = maxi(now.count - FORGETS, 0)
	tell(leg, Beat.HELP, -1, slot)


func _post(leg: LegSim) -> Vector2:
	var y: float = leg.boat.position.y + AHEAD
	var x: float = leg.river.lane_x_at(y) + now.side() * ASIDE
	var edges: Vector2 = leg.river.edges_at(Vector2(x, y))
	return Vector2(clampf(x, edges.x + 1.2, edges.y - 1.2), y)


func _row_ahead(leg: LegSim) -> void:
	var before: Vector2 = now.place
	now.place = now.place.lerp(_post(leg), 0.08)
	var step_now: Vector2 = now.place - before
	if step_now.length() > 0.01:
		var to: float = clampf(atan2(step_now.x, step_now.y), -0.9, 0.9)
		now.way = lerpf(now.way, to, TURN)
