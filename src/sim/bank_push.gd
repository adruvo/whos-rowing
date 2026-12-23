class_name BankPush
extends RefCounted
## The quick way off a bank or a rock: a boat that leans on it and gets nowhere is pushed free by
## the next stroke anybody starts, the way a rower plants the oar on the land. No button of its
## own and nothing to wait for: who rows gets off.

## So long (ticks) the boat leans before an oar can be planted. A touch in passing does not count.
const LEAN_TICKS: int = 18
## Contacts this close together (ticks) are one: a hull on a bank bounces a little.
const GRACE: int = 14
## A boat that made this much way (m) since the first touch is not stuck.
const HOLD: float = 1.4
## Until the next push (ticks): one stroke, one push.
const REST: int = 26
## Somebody alone: the ducks are at the pole at once, the boat goes off more down the river than
## out and hardly whirls, so it is under way again with the push itself.
const LONE_LEAN: int = 6
const LONE_DOWN: float = 1.9
const LONE_SPIN: float = 0.5
const LONE_WHIRL: float = 0.8
## Speed of the boat after a push (m/s): away from the land and down the river.
const OUT: float = 1.8
const DOWN: float = 0.5
## The boat swings round the planted oar, bow away from the land and past it (rad/s), for so long
## (s): off at once, but not tidy. The current and the next strokes bring it round again.
const SPIN: float = 1.4
const WHIRL: float = 2.4

## How much smaller the rocks are for a boat that was just pushed, and how much more with every
## push that did not get it out of the same corner (up to EASE_MOST).
const EASE: float = 0.35
const EASE_MORE: float = 0.25
const EASE_MOST: float = 0.85
## A push within this distance (m) of the last one is in the same corner.
const CORNER: float = 4.0

## Only one person is aboard (BoatSim.lone).
var lone: bool = false

var _ticks: int = 0
var _seen: int = 0
var _rest: int = 0
var _at: Vector2 = Vector2.ZERO
var _away: Vector2 = Vector2.ZERO
var _pushed_at: Vector2 = Vector2.INF
var _tries: int = 0


## After every step of the boat on the river.
func step(boat: BoatSim) -> void:
	lone = boat.lone
	_rest = maxi(_rest - 1, 0)
	_seen = maxi(_seen - 1, 0)
	if boat.touch != Vector2.ZERO:
		_seen = GRACE
		_away = boat.touch.normalized()
	if _seen == 0 or boat.is_airborne() or boat.position.distance_to(_at) > HOLD:
		_ticks = 0
		_at = boat.position
		return
	_ticks += 1


## True while the boat hangs on the land and a stroke would push it off.
func is_leaning() -> bool:
	return _ticks >= (LONE_LEAN if lone else LEAN_TICKS) and _rest == 0


## Somebody started a stroke. Returns true when it pushed the boat off.
func stroke(boat: BoatSim, river: River) -> bool:
	if not is_leaning():
		return false
	var lane: float = river.lane_x_at(boat.position.y + 4.0) - boat.position.x
	_tries = _tries + 1 if boat.position.distance_to(_pushed_at) < CORNER else 0
	_pushed_at = boat.position
	# Round the rock on the side the boat lies on, or toward the open lane from a rock dead ahead
	# and on every second try.
	var side: float = signf(_away.x)
	if absf(_away.x) < 0.3 or _tries % 2 == 1:
		side = signf(lane)
	boat.ease = minf(EASE + EASE_MORE * float(_tries), EASE_MOST)
	var down: float = LONE_DOWN if lone else DOWN
	boat.velocity = Vector2(side * OUT, 0.0) + river.tangent_at(boat.position.y) * down
	boat.turn_rate = side * (LONE_SPIN if lone else SPIN)
	boat.whirl = LONE_WHIRL if lone else WHIRL
	_rest = REST
	_ticks = 0
	_at = boat.position
	return true
