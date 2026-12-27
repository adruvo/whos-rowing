class_name TroubleHaddock
extends Trouble
## The Haddock brothers in their tub. They come up from behind, hook a crate off the deck and run
## for it. Tear the hook off, ram them, catch them up, or hit them with a crate.
##
## Record: place and way of the tub in the world, goods the crate on the hook or on their deck,
## progress of the hook, later of their flight, who tore at the hook last.

const BEHIND: float = 21.0
## Where they come up beside the boat, in boat axes, and how much faster than it (m/s).
const BESIDE: Vector2 = Vector2(3.5, 1.6)
const CATCH_UP: float = 2.6
## So fast they can follow a boat that swings (m/s): one that turns into them hits them.
const FOLLOW: float = 0.9
const HOOK_REACH: float = 1.5
## Two hulls that touch: half of the room both need, in boat axes.
const TOUCH: Vector2 = Vector2(2.35, 4.2)
## The boat has to come at them this fast (m/s), else they only rub along it.
const HIT_SPEED: float = 0.55
const HIT_FLEEING: float = 0.2
## Where the bank leaves no room beside the boat they go on before its bow.
const AHEAD: float = 6.4
## Their flight: so much faster than the water (m/s), for so many seconds. First they push off,
## faster and out of reach for a moment.
const FLIGHT: float = 1.75
const PUSH: float = 2.6
const PUSH_TICKS: int = 48
const FLIGHT_SECONDS: float = 17.0
const WEAVE: float = 1.7
## A thrown crate hits them this near (m).
const THROW: float = 9.0
const WAIT_LIMIT: int = 14 * 30

var _last: Vector2 = Vector2.ZERO


func _arrive(leg: LegSim, _y: float) -> void:
	var y: float = maxf(leg.boat.position.y - BEHIND, 4.0)
	var out: float = minf(BESIDE.x, leg.river.half_width_at(y) - 2.0)
	now.place = Vector2(leg.boat.position.x + now.side() * out, y)


func _step(leg: LegSim) -> void:
	_last = now.place
	match now.phase:
		TroubleRecord.Phase.COMING:
			_come_up(leg)
		TroubleRecord.Phase.HERE:
			_hook(leg)
		TroubleRecord.Phase.BUSY:
			_flee(leg)
	if not now.is_over() and _touches(leg):
		_ram(leg)


func grabbed(leg: LegSim, member: CrewMember) -> bool:
	if now.phase != TroubleRecord.Phase.HERE or now.goods < 0:
		return false
	var crate: CrateState = leg.cargo.crates[now.goods]
	var rail: Vector2 = Vector2(now.side() * BoatSpec.HALF_WIDTH, crate.position.y)
	var is_near: bool = member.position.distance_to(crate.position) < HOOK_REACH
	if not is_near and member.position.distance_to(rail) > HOOK_REACH:
		return false
	now.goods = TroubleRecord.NOBODY
	finish(leg, TroubleRecord.Phase.BEATEN, member.slot)
	return true


## Only a hit counts, and it costs them everything they have aboard.
func fed(leg: LegSim, crate: CrateState, slot: int) -> void:
	if now.place.distance_to(leg.boat.position) > THROW:
		return
	crate.position = now.place + Vector2(-now.side() * 1.6, 0.6)
	_lose_goods(leg)
	finish(leg, TroubleRecord.Phase.PLEASED, slot)


func _come_up(leg: LegSim) -> void:
	var goal: Vector2 = _station(leg)
	_move(leg, goal, leg.boat.velocity.length() + CATCH_UP)
	if now.place.distance_to(goal) < 0.9:
		enter(TroubleRecord.Phase.HERE)
		_aim(leg)
		tell(leg, Beat.HERE)
	elif ticks > WAIT_LIMIT:
		finish(leg, TroubleRecord.Phase.BEATEN)


func _hook(leg: LegSim) -> void:
	_move(leg, _station(leg), leg.boat.velocity.length() + FOLLOW)
	var is_there: bool = now.goods >= 0
	if is_there:
		var hooked: CrateState = leg.cargo.crates[now.goods]
		is_there = hooked.zone == CrateState.Zone.DECK and not hooked.guarded
	if not is_there:
		now.progress *= 0.5
		_aim(leg)
		if now.goods < 0:
			# Everything is in somebody's arms: they row beside the boat and make faces.
			if ticks > WAIT_LIMIT:
				finish(leg, TroubleRecord.Phase.BEATEN)
			return
	now.progress = minf(now.progress + pace(), 1.0)
	if now.progress < 1.0:
		return
	take(leg.cargo.crates[now.goods])
	now.progress = 0.0
	enter(TroubleRecord.Phase.BUSY)
	tell(leg, Beat.HURT)


func _flee(leg: LegSim) -> void:
	now.progress = minf(now.progress + BoatSim.DT / (FLIGHT_SECONDS / ease), 1.0)
	var ahead: float = now.place.y + 5.0
	var goal: Vector2 = Vector2(
		leg.river.lane_x_at(ahead) + sin(float(ticks) * 0.06) * WEAVE, ahead
	)
	var push: float = PUSH if ticks < PUSH_TICKS else 0.0
	_move(leg, goal, leg.river.current_at(now.place.y) + FLIGHT + push)
	if now.progress >= 1.0 or now.place.y > leg.river.finish_y() - 4.0:
		finish(leg, TroubleRecord.Phase.WON)


func _aim(leg: LegSim) -> void:
	var rail: Vector2 = Vector2(now.side() * 1.0, 0.4)
	var crate: CrateState = pick(
		leg, func(one: CrateState) -> float: return -one.position.distance_to(rail)
	)
	now.goods = crate.id if crate != null else TroubleRecord.NOBODY


func _station(leg: LegSim) -> Vector2:
	var goal: Vector2 = leg.boat.to_world(Vector2(now.side() * BESIDE.x, BESIDE.y))
	# The water the boat is in: they do not row over an island.
	var edges: Vector2 = leg.river.edges_at(Vector2(leg.boat.position.x, goal.y))
	var x: float = clampf(goal.x, edges.x + 1.2, edges.y - 1.2)
	if absf(x - leg.boat.position.x) > TOUCH.x:
		return Vector2(x, goal.y)
	return Vector2(x, leg.boat.position.y + AHEAD)


func _move(leg: LegSim, goal: Vector2, speed: float) -> void:
	var before: Vector2 = now.place
	now.place = before.move_toward(goal, speed * BoatSim.DT)
	var way: Vector2 = now.place - before
	var heading: float = leg.boat.heading
	if now.phase != TroubleRecord.Phase.HERE and way.length() > 0.01:
		heading = atan2(way.x, way.y)
	now.way = lerp_angle(now.way, heading, 0.2)
	now.way = wrapf(now.way, -PI, PI)


func _touches(leg: LegSim) -> bool:
	if now.phase == TroubleRecord.Phase.BUSY and ticks < PUSH_TICKS:
		return false
	var local: Vector2 = leg.boat.to_local(now.place)
	if absf(local.x) > TOUCH.x or absf(local.y) > TOUCH.y:
		return false
	# How fast the boat comes at them, seen from their tub.
	var theirs: Vector2 = (now.place - _last) / BoatSim.DT
	var to: Vector2 = (now.place - leg.boat.position).normalized()
	var closing: float = (leg.boat.velocity - theirs.limit_length(4.0)).dot(to)
	var need: float = HIT_FLEEING if now.phase == TroubleRecord.Phase.BUSY else HIT_SPEED
	# On their way they bump along the boat: only a tub that has come can be rammed.
	if closing > need and now.phase != TroubleRecord.Phase.COMING:
		return true
	now.place.x += signf(to.x) * 0.05
	return false


func _ram(leg: LegSim) -> void:
	_lose_goods(leg)
	finish(leg, TroubleRecord.Phase.BEATEN)


## What was theirs swims.
func _lose_goods(leg: LegSim) -> void:
	if now.phase == TroubleRecord.Phase.BUSY and now.goods >= 0:
		var crate: CrateState = leg.cargo.crates[now.goods]
		if crate.zone == CrateState.Zone.LOST:
			leg.cargo.drop_in_water(crate, now.place + Vector2(now.side() * 0.6, -1.2))
	now.goods = TroubleRecord.NOBODY
