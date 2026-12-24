class_name BoatRide
extends RefCounted
## Where the hull is drawn and how it lies: on the waves, over a waterfall, deep in the pool below
## it, going down for good, and with a jerk under every stroke. Only for the eye.

## A sunk boat goes this deep (m) over SINK_SECONDS, bow up, the crew still aboard.
const SINK_DEPTH: float = 0.95
const SINK_SECONDS: float = 1.6
## A stroke pushes the hull ahead of where the rules have it, at once and by so much at most (m),
## and lets it come back while the real speed arrives. A guest feels its own oar bite long before
## the host has answered. Strokes of a crew in time add up to JERK_MOST.
const JERK: float = 0.19
## What the others at the oars add, against the own stroke.
const JERK_OTHERS: float = 0.45
const JERK_MOST: float = 0.34
const JERK_RISE: float = 26.0
const JERK_FALL: float = 3.4
## The side that pulls turns the bow a little away from it, and dips (rad).
const JERK_TURN: float = 0.022
const JERK_ROLL: float = 0.04
## Out of the pool: how deep the hull dives (m), how fast it bobs (rad/s) and calms down (1/s).
const DIVE: float = 0.95
const BOB: float = 6.4
const BOB_CALM: float = 1.5
const BOB_SECONDS: float = 2.6

## Where to put the boat.
var place: Transform3D = Transform3D.IDENTITY
## The same without the jerk of the strokes: the camera follows this, so the jerk is seen.
var anchor: Vector3 = Vector3.ZERO
## A knock that still goes through the wood, 0..1.
var jolt: float = 0.0
## 0 afloat, 1 sunk (only after a leg that ended with the boat sinking).
var sink: float = 0.0

var _time: float = 0.0
var _pitch: float = 0.0
## The bow lifts a little on every stroke.
var _surge: float = 0.0
## Way ahead, turn and roll of the jerk: where they are and where the strokes want them.
var _jerk: Vector3 = Vector3.ZERO
var _jerk_goal: Vector3 = Vector3.ZERO
## Seconds since the last landing.
var _landed: float = BOB_SECONDS
var _flew: bool = false


func reset() -> void:
	sink = 0.0
	jolt = 0.0
	_landed = BOB_SECONDS
	_flew = false
	_jerk = Vector3.ZERO
	_jerk_goal = Vector3.ZERO


## A blade bites. own: the one of the player at this screen, which is felt most.
func stroke(seat: int, forward: bool, own: bool = true) -> void:
	var power: float = 1.0 if own else JERK_OTHERS
	var way: float = power if forward else -0.7 * power
	var side: float = float(BoatSpec.seat_side(seat))
	_surge = 1.0 if forward else -0.6
	_jerk_goal += Vector3(JERK, -side * JERK_TURN, side * JERK_ROLL) * Vector3(way, way, power)
	_jerk_goal.x = clampf(_jerk_goal.x, -JERK_MOST, JERK_MOST)


## How far the hull is drawn ahead of the rules right now (m).
func jerk() -> float:
	return _jerk.x


func pose(river: River, snapshot: LegSnapshot, delta: float) -> void:
	_time += delta
	jolt = move_toward(jolt, 0.0, delta * 2.5)
	_landed += delta
	var calm: bool = Juice.reduced_motion
	# The hull rides the drawn waves: bow, stern and both sides feel the water under them.
	var bow: float = WaterShape.height(river, snapshot.local_to_world(Vector2(0.0, 2.6)))
	var stern: float = WaterShape.height(river, snapshot.local_to_world(Vector2(0.0, -2.6)))
	var left: float = WaterShape.height(river, snapshot.local_to_world(Vector2(-1.2, 0.0)))
	var right: float = WaterShape.height(river, snapshot.local_to_world(Vector2(1.2, 0.0)))
	var at: Vector3 = RiverScenery.to_world(
		river, snapshot.boat_position, (bow + stern + left + right) * 0.25
	)
	anchor = at
	_surge = move_toward(_surge, 0.0, delta * 2.6)
	_follow_jerk(delta)
	var pitch: float = (bow - stern) / 5.2 * 0.8
	var roll: float = clampf(-snapshot.boat_turn * 0.2, -0.36, 0.36)
	# A racing shell rocks toward the side that pulled alone.
	roll -= snapshot.roll * 0.3
	var yaw: float = -snapshot.boat_heading
	var ahead: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	if not calm:
		pitch += sin(_surge * PI) * 0.034
		roll += (right - left) / 2.4 * 0.7 + sin(_time * 31.0) * jolt * 0.08
	var pace: float = 9.0
	if snapshot.air_ticks > 0:
		_flew = true
		var part: float = CrewPose.flight(snapshot)
		at.y = height_over(river, snapshot.boat_position.y, part)
		pitch = FallShow.pitch_at(part)
		pace = 13.0
	elif DeedSim.is_hanging(snapshot.deeds):
		pitch = DeedView.teeter(snapshot, _time)
		pace = 4.0
	else:
		if _flew:
			_flew = false
			_landed = 0.0
		if not calm:
			at += ahead * _jerk.x
			yaw += _jerk.y
			roll += _jerk.z
			var bob: float = bob_at(_landed)
			at.y += bob
			pitch -= bob * 0.32
	_pitch = lerpf(_pitch, pitch, minf(delta * pace, 1.0))
	var sinking: bool = (
		snapshot.phase == LegSim.Phase.DONE and snapshot.outcome == LegResult.Outcome.SUNK
	)
	sink = move_toward(sink, 1.0 if sinking else 0.0, delta / SINK_SECONDS)
	var down: float = smoothstep(0.0, 1.0, sink)
	at.y -= SINK_DEPTH * down
	place = Transform3D(Basis.from_euler(Vector3(_pitch + 0.2 * down, yaw, roll + 0.22 * down)), at)
	WaterShape.tell(at, snapshot.boat_heading, 0.0 if snapshot.air_ticks > 0 else 1.0 - down)


func _follow_jerk(delta: float) -> void:
	_jerk = _jerk.lerp(_jerk_goal, 1.0 - exp(-JERK_RISE * delta))
	_jerk_goal *= exp(-JERK_FALL * delta)


## Height of a boat in the air: it hangs over the lip for a moment, then it drops.
static func height_over(river: River, y: float, part: float) -> float:
	var index: int = maxi(RiverScenery.fall_behind(river, y + 0.5), 0)
	if river.falls.is_empty():
		return 0.0
	var lip: float = RiverScenery.surface_height(river, river.falls[index] - 1.0)
	return lip + FallShow.height_at(part, RiverScenery.fall_drop(river, index))


## Under and up again like a cork, so many seconds after the hull hit the pool.
static func bob_at(seconds: float) -> float:
	if seconds >= BOB_SECONDS:
		return 0.0
	var rest: float = 1.0 - seconds / BOB_SECONDS
	return -DIVE * sin(seconds * BOB) * exp(-BOB_CALM * seconds) * rest
