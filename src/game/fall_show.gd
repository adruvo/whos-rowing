class_name FallShow
extends RefCounted
## The scene of a waterfall, told to everybody who plays a part in it (camera, faces, sound,
## spray): somebody looks over the shoulder, then all of them do, the crew holds its breath while
## the boat hangs over the edge, it drops, it hits the pool, it is alive. Follows from what is on
## the screen alone, so it is the same for the host and every guest.

signal beat(which: Beat)

## NOTICE: one looks back and sees it. ALL_SEE: everybody has. EDGE: over the lip, hanging.
## PLUNGE: down it goes. POOL: the splash. ALIVE: a breath later.
enum Beat { NONE, NOTICE, ALL_SEE, EDGE, PLUNGE, POOL, ALIVE }

## Seconds before the lip in which it is noticed, by the first one and by all.
const NOTICE_SECONDS: float = 3.1
const ALL_SECONDS: float = 1.7
## A slow boat notices this far from the lip at the latest, and nothing is noticed farther off (m).
const NOTICE_NEAR: float = 4.0
const NOTICE_FAR: float = 17.0
## The part of the flight in which the boat hangs in the air before it finds out.
const HANG: float = 0.36
const LIP_RISE: float = 0.5
const ALIVE_SECONDS: float = 1.15

## The beat the scene has come to.
var now: Beat = Beat.NONE
## Seconds since that beat began.
var age: float = 0.0
## The lip the scene is about, in meters down the river.
var lip: float = -1000.0

var _river: River


func begin(river: River) -> void:
	_river = river
	_reach(Beat.NONE)
	lip = -1000.0


func update(snapshot: LegSnapshot, delta: float) -> void:
	if _river == null or _river.falls.is_empty():
		return
	age += delta
	if snapshot.phase != LegSim.Phase.RIVER:
		_reach(Beat.NONE)
		return
	if snapshot.air_ticks > 0:
		lip = CrewPose.lip_of(_river, snapshot)
		_reach(Beat.EDGE if CrewPose.flight(snapshot) < HANG else Beat.PLUNGE)
	elif DeedSim.is_hanging(snapshot.deeds):
		# On the edge and not over it: the crew has something to do.
		_reach(Beat.NOTICE)
	elif now == Beat.EDGE or now == Beat.PLUNGE:
		_reach(Beat.POOL)
	elif now == Beat.POOL:
		if age > ALIVE_SECONDS:
			_reach(Beat.ALIVE)
	else:
		_look_ahead(snapshot)


## True from the first look back until the boat floats in the pool.
func is_near() -> bool:
	return now != Beat.NONE and now != Beat.ALIVE


## True while the crew stares back at whoever watches: from the last look until the splash.
func is_breathless() -> bool:
	return (
		now == Beat.EDGE or now == Beat.PLUNGE or (now == Beat.ALL_SEE and age > FallCrew.ALL_LOOK)
	)


func _look_ahead(snapshot: LegSnapshot) -> void:
	var y: float = snapshot.boat_position.y
	var next: float = INF
	for fall_y: float in _river.falls:
		if fall_y > y:
			next = minf(next, fall_y)
	var away: float = next - y
	var speed: float = maxf(snapshot.boat_velocity.y, 0.1)
	if away > NOTICE_FAR or (away > NOTICE_NEAR and away / speed > NOTICE_SECONDS):
		if now != Beat.ALIVE or age > 3.0:
			_reach(Beat.NONE)
		return
	lip = next
	if now != Beat.ALL_SEE:
		_reach(Beat.ALL_SEE if away / speed < ALL_SECONDS else Beat.NOTICE)


func _reach(next: Beat) -> void:
	if next == now:
		return
	now = next
	age = 0.0
	beat.emit(next)


## 0 while the boat hangs over the edge, then 0 to 1 on the way down.
static func plunge_at(part: float) -> float:
	return clampf((part - HANG) / (1.0 - HANG), 0.0, 1.0)


## Height against the lip in the air. drop: how high the fall is.
static func height_at(part: float, drop: float) -> float:
	var hang: float = sin(minf(part / HANG, 1.0) * PI * 0.5) * LIP_RISE
	var down: float = plunge_at(part)
	return hang - (drop + LIP_RISE) * pow(down, 1.9)


## Bow up over the edge, level and a little shy of it for a moment, then nose first, and up again
## before the water.
static func pitch_at(part: float) -> float:
	if part < HANG:
		var t: float = part / HANG
		return 0.24 * sin(t * PI) + 0.05 * sin(t * TAU * 1.5) * t
	var down: float = plunge_at(part)
	return -0.92 * smoothstep(0.0, 0.42, down) + 0.5 * smoothstep(0.6, 1.0, down)
