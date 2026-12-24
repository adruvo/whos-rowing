class_name TroubleKraken
extends Trouble
## Auntie. One arm holds one oar. Whoever sits there can only just hold it alone; strokes in sync
## with somebody else win it back, and a third one may tickle the arm. She likes crates too, and
## when she has eaten she gives back what was lost.
##
## Record: who the seat, place the arm in boat axes, progress who is winning (1 the crew), goods
## the crate she ate, count the crate she gives back + 1.

const RISES: int = 120
const START: float = 0.45
## What a stroke of the held oar is worth, one in sync with it, and what she takes per second.
const STROKE: float = 0.055
const TOGETHER: float = 0.085
const PULL: float = 0.075
## She pulls harder and harder.
const PULL_MORE: float = 0.05
const TICKLE: float = 0.1
const TICKLE_PAUSE: int = 32
const REACH: float = 1.9
const SLOWS: float = 0.965
const BURP: int = 60

var _tickled: int = 0


func _arrive(leg: LegSim, _y: float) -> void:
	now.who = 0
	var seats: PackedInt32Array = PackedInt32Array()
	for member: CrewMember in leg.crew.members:
		if member.state == CrewMember.State.SEATED:
			seats.append(member.seat)
	if not seats.is_empty():
		now.who = seats[_rng.pick_index(seats.size())]
	now.is_aboard = true
	now.place = BoatSpec.seat_position(now.who) * Vector2(2.6, 1.0)
	now.progress = START
	linger = LAST + BURP


func _step(leg: LegSim) -> void:
	if now.phase == TroubleRecord.Phase.COMING:
		if ticks >= RISES and not leg.boat.is_airborne():
			enter(TroubleRecord.Phase.HERE)
			tell(leg, Beat.HERE, now.who)
		return
	_tickled = maxi(_tickled - 1, 0)
	leg.boat.velocity *= SLOWS
	var tired: float = float(ticks) / float(LegSim.TICKS_PER_SECOND)
	tired /= TroubleDefs.SECONDS[now.kind]
	var pull: float = (PULL + PULL_MORE * tired) / ease
	now.progress = clampf(now.progress - pull * BoatSim.DT, 0.0, 1.0)
	if now.progress <= 0.0:
		leg.troubles.broken |= 1 << now.who
		finish(leg, TroubleRecord.Phase.WON)


func step(leg: LegSim) -> void:
	super(leg)
	if now.phase == TroubleRecord.Phase.PLEASED and ticks == BURP and now.count > 0:
		var crate: CrateState = leg.cargo.crates[now.count - 1]
		if crate.zone == CrateState.Zone.LOST:
			var spot: Vector2 = leg.cargo.free_spot(0.0)
			if not spot.is_finite() or not leg.cargo.place_on_deck(crate, spot):
				leg.cargo.drop_in_water(crate, leg.boat.to_world(Vector2(2.4, 1.0)))
			tell(leg, Beat.HELP)


func stroked(leg: LegSim, seat: int, _is_forward: bool) -> void:
	if now.phase == TroubleRecord.Phase.HERE and seat == now.who:
		_win(leg, STROKE, -1)


func synced(leg: LegSim, _seat: int) -> void:
	if now.phase == TroubleRecord.Phase.HERE:
		_win(leg, TOGETHER, -1)


func grabbed(leg: LegSim, member: CrewMember) -> bool:
	var arm: Vector2 = BoatSpec.seat_position(now.who)
	if now.phase != TroubleRecord.Phase.HERE or member.position.distance_to(arm) > REACH:
		return false
	if _tickled > 0:
		return true
	_tickled = TICKLE_PAUSE
	tell(leg, Beat.HIT, -1, member.slot)
	_win(leg, TICKLE, member.slot)
	return true


func is_gripped(seat: int) -> bool:
	return now.phase == TroubleRecord.Phase.HERE and seat == now.who


func fed(leg: LegSim, crate: CrateState, slot: int) -> void:
	if now.phase != TroubleRecord.Phase.HERE:
		return
	for lost: CrateState in leg.cargo.crates:
		if lost.zone == CrateState.Zone.LOST:
			now.count = mini(lost.id + 1, 15)
			break
	super(leg, crate, slot)


func _win(leg: LegSim, part: float, slot: int) -> void:
	now.progress = minf(now.progress + part, 1.0)
	if now.progress >= 1.0:
		finish(leg, TroubleRecord.Phase.BEATEN, slot)
