class_name TroubleNet
extends Trouble
## The Haddocks' net, with a gap on one side of the river. Who rows into it hangs by the bow and the
## river swings the boat around it. Back strokes loosen it, forward strokes pull it tight, and only
## a loose one can be unhooked at the bow.
##
## Record: place where the net has its middle, then where the boat hangs; way how far the gap is
## from the middle of the river (m); progress how tight it is; count how far the third brother
## has come to help himself, 0..15; goods the crate he took.

const GAP: float = 2.3
const TIGHT: float = 0.6
const PULLED: float = 0.13
const LOOSENED: float = 0.17
## What it gives by itself per second, and more when only ducks are there to row back.
const GIVES: float = 0.02
const GIVES_LONE: float = 0.09
const LOOSE: float = 0.3
## Where the bow is, in boat axes, and how near one has to be.
const BOW: Vector2 = Vector2(0.0, BoatSpec.HALF_LENGTH)
const REACH: float = 2.3
const SLACK: float = 0.7
## How far the river swings the boat around the bow (rad), and how fast.
const SWING: float = 0.95
const SWING_PULL: float = 0.9

var _patience: float = 0.0


## True when the net is there at this place across the river.
static func is_net_at(river: River, record: TroubleRecord, x: float) -> bool:
	return absf(x - gap_x(river, record)) > GAP


static func gap_x(river: River, record: TroubleRecord) -> float:
	return river.center_at(record.place.y) + record.way


## How far from the middle of the river the gap is (m).
static func gap(river: River, record: TroubleRecord, y: float) -> float:
	var far: float = 4.6 if record.is_variant() else 3.0
	return record.side() * minf(river.half_width_at(y) - GAP - 0.6, far)


func _arrive(leg: LegSim, y: float) -> void:
	now.place = Vector2(leg.river.center_at(y), y)
	now.way = gap(leg.river, now, y)


func _step(leg: LegSim) -> void:
	var bow: Vector2 = leg.boat.to_world(BOW)
	if now.phase == TroubleRecord.Phase.COMING:
		if bow.y < now.place.y:
			return
		if not is_net_at(leg.river, now, bow.x):
			finish(leg, TroubleRecord.Phase.BEATEN)
			return
		now.place = Vector2(bow.x, now.place.y)
		now.progress = TIGHT
		enter(TroubleRecord.Phase.HERE)
		tell(leg, Beat.HERE)
	_hold(leg.boat, bow)
	var gives: float = GIVES_LONE if leg.is_lone() else GIVES
	now.progress = maxf(now.progress - gives * BoatSim.DT, 0.0)
	_patience = minf(_patience + pace(), 1.0)
	now.count = clampi(floori(_patience * 15.0), 0, 15)
	if _patience >= 1.0:
		var crate: CrateState = pick(leg, price)
		if crate != null:
			take(crate)
			now.goods = crate.id
		finish(leg, TroubleRecord.Phase.WON)


func adopt(leg: LegSim, picture: TroubleRecord, rng: SimRng) -> void:
	super(leg, picture, rng)
	_patience = float(now.count) / 15.0


func stroked(_leg: LegSim, _seat: int, is_forward: bool) -> void:
	if now.phase == TroubleRecord.Phase.HERE:
		now.progress = clampf(now.progress + (PULLED if is_forward else -LOOSENED), 0.0, 1.0)


func grabbed(leg: LegSim, member: CrewMember) -> bool:
	if now.phase != TroubleRecord.Phase.HERE or member.position.distance_to(BOW) > REACH:
		return false
	if now.progress > LOOSE:
		tell(leg, Beat.SLIP, member.slot)
		return true
	finish(leg, TroubleRecord.Phase.BEATEN, member.slot)
	return true


func fed(leg: LegSim, crate: CrateState, slot: int) -> void:
	if now.phase == TroubleRecord.Phase.HERE:
		super(leg, crate, slot)


## The bow goes no farther than the net gives, and the river turns the rest around it.
func _hold(boat: BoatSim, bow: Vector2) -> void:
	var over: Vector2 = bow - now.place
	var room: float = SLACK * (1.6 - now.progress)
	if over.length() > room:
		var back: Vector2 = over - over.limit_length(room)
		boat.position -= back
		var out: Vector2 = over.normalized()
		boat.velocity -= out * maxf(boat.velocity.dot(out), 0.0)
	var goal: float = now.side() * SWING * now.progress
	boat.turn_rate += (goal - boat.heading) * SWING_PULL * BoatSim.DT
