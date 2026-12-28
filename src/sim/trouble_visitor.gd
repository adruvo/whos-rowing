class_name TroubleVisitor
extends Trouble
## Somebody who floats by on the open river once (VisitorDefs): they want one thing of the crew and
## give something for it. Nobody is worse off for not doing it.
##
## Record: place and way in the world, count who it is, progress how much of the wish is done, who
## the one that spoiled it.

## So near it begins, and so far behind the boat it is over (m, in boat axes).
const NEAR: float = 17.0
const PAST: float = -6.5
## They drift along with the boat for a while: the share of its speed.
const DRIFT: float = 0.45
## Where those stay who have to be reached from the rail, in boat axes, and how they keep up.
const BESIDE: Vector2 = Vector2(3.0, 0.6)
const KEEP_UP: float = 1.6
const RAIL: float = 0.45
const REACH: Vector2 = Vector2(4.6, 3.4)
const HONKS: int = 3
## Everybody within so many ticks.
const TOGETHER: int = 60
## Blades out of the water for so long (s).
const STILL: float = 2.5
const OUT: float = 3.6
const CROSSING: float = 1.1
const COINS: int = 45
const PER_CRATE: int = 80
const HULL: float = 30.0
const PUSH: float = 3.2
const MEND: float = 0.35

var _last_honk: PackedInt32Array = PackedInt32Array()


## Coins a crew gets of one.
static func tip_of(who: int) -> int:
	var tip: int = COINS if VisitorDefs.gift(who) == VisitorDefs.Gift.COINS else 0
	return tip + (PER_CRATE if VisitorDefs.want(who) == VisitorDefs.Want.CRATE else 0)


## The crew of this leg came as far as its visitor.
static func was_met(leg: LegSim) -> bool:
	for entry: int in leg.troubles.diary:
		if entry / 16 == TroubleDefs.Kind.VISITOR:
			return true
	for here: Trouble in leg.troubles.active:
		if here is TroubleVisitor and here.now.phase != TroubleRecord.Phase.COMING:
			return true
	return false


func want() -> VisitorDefs.Want:
	return VisitorDefs.want(now.count)


func _arrive(leg: LegSim, y: float) -> void:
	now.count = maxi(MixCode.visitor(leg.river.stage), 0)
	now.place = spot_of(leg.river, now, y)
	now.way = PI
	linger = LAST


## Beside the way of the boat, and not on the land.
static func spot_of(river: River, record: TroubleRecord, y: float) -> Vector2:
	return Vector2(_inside(river, river.lane_x_at(y) + record.side() * OUT, y), y)


static func _inside(river: River, x: float, y: float) -> float:
	var edges: Vector2 = river.edges_at(Vector2(x, y))
	return clampf(x, edges.x + 1.4, maxf(edges.y - 1.4, edges.x + 1.4))


func _step(leg: LegSim) -> void:
	var local: Vector2 = leg.boat.to_local(now.place)
	if now.phase == TroubleRecord.Phase.COMING:
		if local.y < NEAR:
			enter(TroubleRecord.Phase.HERE)
			tell(leg, Beat.HERE)
		return
	_drift(leg, local)
	if want() == VisitorDefs.Want.OARS_UP:
		now.progress = minf(now.progress + BoatSim.DT / STILL, 1.0)
		if now.progress >= 1.0:
			_thank(leg, -1)
			return
	if local.y < PAST or float(ticks) * BoatSim.DT > TroubleDefs.SECONDS[now.kind] * ease:
		if want() == VisitorDefs.Want.QUIET:
			_thank(leg, -1)
		else:
			finish(leg, TroubleRecord.Phase.WON)


func honked(leg: LegSim, slot: int) -> void:
	if now.phase != TroubleRecord.Phase.HERE:
		return
	match want():
		VisitorDefs.Want.HONK:
			now.progress = minf(now.progress + 1.0 / float(HONKS) + 0.01, 1.0)
			tell(leg, Beat.HIT, -1, slot)
			if now.progress >= 1.0:
				_thank(leg, slot)
		VisitorDefs.Want.ALL:
			_salute(leg, slot)
		VisitorDefs.Want.QUIET:
			now.who = slot
			finish(leg, TroubleRecord.Phase.WON)


func stroked(leg: LegSim, seat: int, _is_forward: bool) -> void:
	if now.phase != TroubleRecord.Phase.HERE or want() != VisitorDefs.Want.OARS_UP:
		return
	var rower: int = leg.seat_owner[seat] if seat < leg.seat_owner.size() else -1
	if rower >= 0 and now.progress > 0.3:
		tell(leg, Beat.MOVES, rower)
	now.progress = 0.0


func grabbed(leg: LegSim, member: CrewMember) -> bool:
	if now.phase != TroubleRecord.Phase.HERE or want() != VisitorDefs.Want.HANDS:
		return false
	var local: Vector2 = leg.boat.to_local(now.place)
	if absf(local.x) > REACH.x or absf(local.y - member.position.y) > REACH.y:
		return false
	if member.position.x * signf(local.x) < RAIL:
		return false
	_thank(leg, member.slot)
	return true


## Only who is hungry takes a crate, and pays for it.
func fed(leg: LegSim, crate: CrateState, slot: int) -> void:
	if now.phase != TroubleRecord.Phase.HERE or want() != VisitorDefs.Want.CRATE:
		return
	take(crate)
	now.goods = crate.id
	_thank(leg, slot)


func _salute(leg: LegSim, slot: int) -> void:
	_last_honk.resize(leg.crew.members.size())
	_last_honk[slot] = ticks + 1
	var heard: int = 0
	var here: PackedInt32Array = people(leg)
	for one: int in here:
		heard += 1 if _last_honk[one] > 0 and ticks - _last_honk[one] < TOGETHER else 0
	now.progress = float(heard) / float(maxi(here.size(), 1))
	tell(leg, Beat.HIT, -1, slot)
	if heard >= here.size():
		_thank(leg, slot)


func _drift(leg: LegSim, local: Vector2) -> void:
	var before: Vector2 = now.place
	var is_reached: bool = want() in [VisitorDefs.Want.HANDS, VisitorDefs.Want.CRATE]
	if is_reached and local.y < NEAR * 0.5:
		var goal: Vector2 = leg.boat.to_world(Vector2(now.side() * BESIDE.x, BESIDE.y))
		var speed: float = leg.boat.velocity.length() + KEEP_UP
		now.place = before.move_toward(goal, speed * BoatSim.DT)
	else:
		now.place.y += maxf(leg.boat.velocity.y, 0.0) * DRIFT * BoatSim.DT
		if now.count == VisitorDefs.Who.MOOSE:
			# It swims to the other side, and stops in the middle to think.
			var lane: float = leg.river.lane_x_at(now.place.y) - now.side() * OUT
			now.place.x = move_toward(now.place.x, lane, CROSSING * BoatSim.DT)
	# The boat pushes them aside.
	var off: Vector2 = leg.boat.to_local(now.place)
	if absf(off.x) < BESIDE.x and absf(off.y) < BoatSpec.HALF_LENGTH + 0.8:
		var side: float = signf(off.x) if not is_zero_approx(off.x) else now.side()
		now.place += leg.boat.to_world(Vector2(side, 0.0)) * 0.12 - leg.boat.position * 0.12
	now.place.x = _inside(leg.river, now.place.x, now.place.y)
	now.way = wrapf(lerp_angle(now.way, PI, 0.1), -PI, PI)


func _thank(leg: LegSim, slot: int) -> void:
	now.progress = 1.0
	leg.mail.earned += tip_of(now.count)
	match VisitorDefs.gift(now.count):
		VisitorDefs.Gift.HULL:
			leg.boat.hull = minf(leg.boat.hull + HULL, leg.spec.hull_max)
		VisitorDefs.Gift.DRY:
			leg.bilge.level = 0.0
		VisitorDefs.Gift.PUSH:
			leg.boat.velocity += leg.river.tangent_at(leg.boat.position.y) * PUSH
		VisitorDefs.Gift.FREIGHT:
			for crate: CrateState in leg.cargo.crates:
				if crate.is_aboard():
					crate.condition = minf(crate.condition + MEND, 1.0)
	finish(leg, TroubleRecord.Phase.PLEASED, slot)
