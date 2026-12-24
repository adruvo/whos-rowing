class_name TroubleGoose
extends Trouble
## Lady Gertrude. She takes a bench, throws whoever sits there off it and rows, backwards. She
## stares at whoever honked last and bites whoever stands before her: somebody has to call her while
## somebody else takes her from behind. Or she gets a crate to hatch.
##
## Record: who the seat, way where she looks (rad, boat axes), goods the crate she hatches or
## carries off, progress the time she has been here.

const CIRCLES: int = 105
const REACH: float = 1.7
const TURN: float = 5.0
## She looks at whoever honked for so long.
const STARE: int = 80
## In front of her: this near, and this far off to a side (rad), for so many ticks.
const BITE_REACH: float = 1.5
const BITE_ANGLE: float = 0.9
const BITE_TICKS: int = 14
const BITE_PAUSE: int = 50
const BITE_STUN: int = 13
## From here on (rad off her beak) it is behind her.
const BEHIND: float = 1.15
## She rows once in so many ticks, for so long, so hard.
const STROKE_EVERY: int = 84
const STROKE: int = 17
const POWER: float = -0.75
## The restless one tries another bench after so long.
const MOVE_EVERY: int = 260
## A crate this near to her bench is a nest.
const NEST: float = 1.5
const HATCHING: int = 280
## She drops what she carried off so far down the river (m).
const DROP_AHEAD: float = 24.0
## Alone, a duck calls her this often.
const DUCK_CALLS: int = 130

var _stare: int = 0
var _stare_at: Vector2 = Vector2.ZERO
var _near: int = 0
var _pause: int = 0


## Where a duck stands while she sits on its bench.
static func duck_spot(seat: int) -> Vector2:
	return BoatSpec.seat_position(seat) * Vector2(-0.55, 0.55)


func _arrive(leg: LegSim, _y: float) -> void:
	now.who = _bench(leg)
	now.is_aboard = true
	now.place = BoatSpec.seat_position(now.who)
	now.way = PI


func _step(leg: LegSim) -> void:
	if now.phase == TroubleRecord.Phase.COMING:
		if ticks >= CIRCLES and not leg.boat.is_airborne():
			_sit_down(leg)
		return
	now.progress = minf(now.progress + pace(), 1.0)
	if now.progress >= 1.0:
		_fly_off(leg)
		return
	if now.is_variant() and ticks % MOVE_EVERY == 0:
		now.who = (now.who + 1) % leg.oars.size()
		now.place = BoatSpec.seat_position(now.who)
		_throw_off(leg)
		tell(leg, Beat.MOVES, now.who)
	_look(leg)
	_bite(leg)


func step(leg: LegSim) -> void:
	super(leg)
	# What she carried off falls out of the sky, where the crew can still get it.
	if now.phase == TroubleRecord.Phase.WON and ticks == linger and now.goods >= 0:
		var y: float = minf(leg.boat.position.y + DROP_AHEAD, leg.river.finish_y() - 6.0)
		var at: Vector2 = Vector2(leg.river.lane_x_at(y), y)
		if leg.cargo.crates[now.goods].zone == CrateState.Zone.LOST:
			leg.cargo.drop_in_water(leg.cargo.crates[now.goods], at)


func honked(leg: LegSim, slot: int) -> void:
	if now.phase != TroubleRecord.Phase.HERE:
		return
	_stare = STARE
	_stare_at = leg.crew.members[slot].position
	if leg.crew.members[slot].state == CrewMember.State.SWIMMING:
		_stare_at = leg.boat.to_local(_stare_at)
	tell(leg, Beat.HIT, -1, slot)


func grabbed(leg: LegSim, member: CrewMember) -> bool:
	if now.phase != TroubleRecord.Phase.HERE:
		return false
	var to: Vector2 = member.position - now.place
	if to.length() > REACH:
		return false
	if _off(to) < BEHIND:
		_hurt(leg, member, Beat.SLIP)
		return true
	finish(leg, TroubleRecord.Phase.BEATEN, member.slot)
	return true


func placed(leg: LegSim, crate: CrateState, slot: int) -> void:
	if now.phase != TroubleRecord.Phase.HERE or crate.position.distance_to(now.place) > NEST:
		return
	now.goods = crate.id
	now.place = crate.position
	linger = HATCHING
	crate.condition = maxf(crate.condition - CrateDefs.CRACK_STEP, CrateDefs.CONDITION_FLOOR)
	finish(leg, TroubleRecord.Phase.PLEASED, slot)


func oar(seat: int) -> float:
	if not is_taken(now, seat):
		return FREE
	return POWER if posmod(ticks - 40, STROKE_EVERY) < STROKE else 0.0


## An empty bench, else that of a rower, alone the one of a duck.
func _bench(leg: LegSim) -> int:
	var rowers: PackedInt32Array = PackedInt32Array()
	for member: CrewMember in leg.crew.members:
		if member.state == CrewMember.State.AWAY:
			continue
		if member.state != CrewMember.State.SEATED and not leg.is_lone():
			return member.seat
		rowers.append(member.seat)
	if leg.is_lone() or rowers.is_empty():
		for seat: int in leg.oars.size():
			if not rowers.has(seat):
				return seat
	if rowers.is_empty():
		return 0
	# She likes the bow, where she has the whole crew before her eyes.
	var seat: int = rowers[_rng.pick_index(rowers.size())]
	if BoatSpec.seat_position(seat).y < 0.0:
		seat = rowers[_rng.pick_index(rowers.size())]
	return seat


func _sit_down(leg: LegSim) -> void:
	enter(TroubleRecord.Phase.HERE)
	_throw_off(leg)
	tell(leg, Beat.HERE, now.who)


func _throw_off(leg: LegSim) -> void:
	for member: CrewMember in leg.crew.members:
		if member.seat == now.who and member.state == CrewMember.State.SEATED:
			member.state = CrewMember.State.STANDING
			member.position = CrewMotion.stand_spot(member.seat) * 0.8
			_hurt(leg, member, Beat.HURT)


func _hurt(leg: LegSim, member: CrewMember, beat: Beat) -> void:
	member.stun = BITE_STUN
	member.slide = -member.position.normalized() * 0.9
	_pause = BITE_PAUSE
	_near = 0
	tell(leg, beat, member.slot, -1, leg.boat.to_world(member.position))


## Radians between her beak and a way in boat axes.
func _off(to: Vector2) -> float:
	return absf(wrapf(atan2(to.x, to.y) - now.way, -PI, PI))


func _look(leg: LegSim) -> void:
	_stare = maxi(_stare - 1, 0)
	if leg.is_lone() and ticks % DUCK_CALLS == DUCK_CALLS / 2:
		# The duck on the other side knows what to do.
		for seat: int in leg.oars.size():
			if leg.is_duck_at(seat):
				_stare = STARE
				_stare_at = BoatSpec.seat_position(seat)
				# The only duck is the one she threw off: it calls from the other side of the deck.
				if seat == now.who:
					_stare_at = duck_spot(seat)
				tell(leg, Beat.HELP, seat)
				break
	var goal: Vector2 = _stare_at
	if _stare == 0:
		var least: float = INF
		goal = Vector2(0.0, now.place.y * 0.2)
		for member: CrewMember in leg.crew.members:
			var away: float = member.position.distance_to(now.place)
			if member.state == CrewMember.State.STANDING and away < least:
				least = away
				goal = member.position
	var way: Vector2 = goal - now.place
	if way.length() > 0.05:
		now.way = rotate_toward(now.way, atan2(way.x, way.y), TURN * BoatSim.DT)
	now.way = wrapf(now.way, -PI, PI)


func _bite(leg: LegSim) -> void:
	_pause = maxi(_pause - 1, 0)
	var is_near: bool = false
	for member: CrewMember in leg.crew.members:
		if member.state != CrewMember.State.STANDING or member.stun > 0:
			continue
		var to: Vector2 = member.position - now.place
		if to.length() > BITE_REACH or _off(to) > BITE_ANGLE:
			continue
		is_near = true
		if _near >= BITE_TICKS and _pause == 0:
			_hurt(leg, member, Beat.HURT)
			return
	_near = _near + 1 if is_near else 0


func _fly_off(leg: LegSim) -> void:
	var crate: CrateState = pick(leg, lightness)
	if crate != null:
		take(crate)
		now.goods = crate.id
	finish(leg, TroubleRecord.Phase.WON)
