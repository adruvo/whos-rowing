class_name TroubleRegatta
extends Trouble
## The Haddock regatta: a tub against the boat, from the dock to the line. Whoever overtakes them
## gets their hook into the stern, and only the pole pushes it off. A ram stops them for a while.
##
## Record: place and way of the tub in the world, progress how well the hook still holds (BUSY),
## count above 0 while they are dazed.

const START_AHEAD: float = 5.0
## How much faster than the water they row (m/s), by the number of the crew: about as fast as one
## that loses its time at every fall. How much they hurry behind it and show off before it, and how
## far away they do all of that (m).
const SPEED: PackedFloat32Array = [0.55, 0.72, 0.86, 0.9]
const HURRY: float = 0.7
const SHOW_OFF: float = 0.7
const BAND: float = 22.0
## On the last stretch nobody waits for anybody (m).
const SPRINT: float = 55.0
const HOOK_NEAR: float = 9.0
## They only throw it at a boat that is about to get away (m they may still be ahead).
const HOOK_AHEAD: float = 0.5
const HOOK_PAUSE: int = 10 * 30
const FIRST_HOOK: int = 5 * 30
## What the hook does to the boat, what one push takes off it.
const DRAG: float = 0.978
const PUSH: float = 0.34
## With one person aboard the ducks bite the rope through.
const DUCKS_BITE: float = 1.0 / (6.0 * 30.0)
const DAZED: int = 12
const DAZED_STEP: int = 8
const ASIDE: float = 3.4

var _pause: int = FIRST_HOOK
var _last: Vector2 = Vector2.ZERO
var _daze: int = 0


func _arrive(leg: LegSim, _y: float) -> void:
	var y: float = leg.boat.position.y + START_AHEAD
	now.place = Vector2(leg.river.lane_x_at(y) + now.side() * ASIDE, y)


func _step(leg: LegSim) -> void:
	_last = now.place
	if now.phase == TroubleRecord.Phase.COMING:
		enter(TroubleRecord.Phase.HERE)
		tell(leg, Beat.HERE)
	_daze += 1
	if now.count > 0 and _daze % DAZED_STEP == 0:
		now.count -= 1
	if now.count == 0 and not leg.deeds.hanging:
		_row(leg)
	if now.phase == TroubleRecord.Phase.BUSY:
		_pull(leg)
	else:
		_look_for_a_hook(leg)
	if TroubleRegatta.touches(leg, now.place, _last) and now.count == 0:
		now.count = DAZED
		_let_go(leg)
		tell(leg, Beat.HIT)
	if now.place.y >= leg.river.finish_y():
		finish(leg, TroubleRecord.Phase.WON)


## A crate that hits them dazes them as well as a ram, and swims.
func fed(leg: LegSim, crate: CrateState, slot: int) -> void:
	if now.is_over() or crate.position.distance_to(now.place) > ThrowSim.TUB_REACH:
		return
	now.count = DAZED
	_let_go(leg)
	tell(leg, Beat.HIT, -1, slot)


func _row(leg: LegSim) -> void:
	var y: float = now.place.y
	var ahead: float = y - leg.boat.position.y
	var speed: float = StageDefs.for_crew(SPEED, leg.crew.active_count())
	if leg.river.finish_y() - leg.boat.position.y > SPRINT:
		speed += HURRY * clampf(-ahead / BAND, 0.0, 1.0)
		speed -= SHOW_OFF * clampf(ahead / BAND, 0.0, 1.0)
	if now.phase == TroubleRecord.Phase.BUSY:
		speed = maxf(speed, leg.boat.velocity.y - leg.river.current_at(y) + 0.5)
	var to: float = y + 5.0
	var middle: float = leg.river.lane_x_at(to)
	# Beside the boat, not through it.
	var out: float = ASIDE * clampf(1.5 - absf(ahead) / 9.0, 0.0, 1.0)
	var goal: Vector2 = Vector2(middle + now.side() * out, to)
	var edges: Vector2 = leg.river.edges_at(Vector2(middle, to))
	goal.x = clampf(goal.x, edges.x + 1.1, edges.y - 1.1)
	now.place = y_move(now.place, goal, (leg.river.current_at(y) + speed) * BoatSim.DT)
	var way: Vector2 = now.place - _last
	if way.length() > 0.005:
		now.way = wrapf(lerp_angle(now.way, atan2(way.x, way.y), 0.2), -PI, PI)


static func y_move(from: Vector2, goal: Vector2, step: float) -> Vector2:
	return from + (goal - from).normalized() * step


func _look_for_a_hook(leg: LegSim) -> void:
	_pause -= 1
	if _pause > 0 or now.count > 0 or leg.boat.is_airborne():
		return
	if now.place.distance_to(leg.boat.position) > HOOK_NEAR:
		return
	if now.place.y - leg.boat.position.y > HOOK_AHEAD:
		return
	now.progress = 1.0
	enter(TroubleRecord.Phase.BUSY)
	tell(leg, Beat.HURT)


func _pull(leg: LegSim) -> void:
	leg.boat.velocity *= DRAG
	if leg.is_lone():
		now.progress -= DUCKS_BITE
		if now.progress <= 0.0:
			_let_go(leg)


func poled(leg: LegSim, slot: int) -> void:
	now.progress -= PUSH
	if now.progress <= 0.0:
		_let_go(leg)
		tell(leg, Beat.HIT, -1, slot)


func _let_go(_leg: LegSim) -> void:
	if now.phase == TroubleRecord.Phase.BUSY:
		now.progress = 0.0
		enter(TroubleRecord.Phase.HERE)
	_pause = HOOK_PAUSE


## The boat runs into a tub that is at place now and was at before a tick ago.
static func touches(leg: LegSim, place: Vector2, before: Vector2) -> bool:
	var local: Vector2 = leg.boat.to_local(place)
	if absf(local.x) > TroubleHaddock.TOUCH.x or absf(local.y) > TroubleHaddock.TOUCH.y:
		return false
	var theirs: Vector2 = (place - before) / BoatSim.DT
	var to: Vector2 = (place - leg.boat.position).normalized()
	return (leg.boat.velocity - theirs.limit_length(4.0)).dot(to) > TroubleHaddock.HIT_SPEED
