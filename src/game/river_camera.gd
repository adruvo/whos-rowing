class_name RiverCamera
extends Camera3D
## Chase camera. Stays behind the boat, closer at the dock, and drifts a little to the side when
## the boat goes over a waterfall. It never shakes, zooms or follows the waves.

## The camera drifts a little to the side for a waterfall: it starts this many meters before the
## lip, turns by FALL_SWING at most (rad) and takes SWING_SECONDS there and BACK_SECONDS back.
## Slow on purpose: a picture that whips around makes people sick.
const FALL_LEAD: float = 13.0
const FALL_SWING: float = 0.62
const SWING_SECONDS: float = 2.6
const BACK_SECONDS: float = 3.4
const FALL_LINGER: float = 0.9
## The camera keeps this high (m) over the water at its place, and rises so far before a lip.
const LIP_ROOM: float = 3.0
const LIP_AHEAD: float = 3.0
## When a leg is over the camera rises and steps back for a look at the whole boat, above
## the finish line, and keeps that view behind the panels.
const DONE_BACK: float = 3.5
const DONE_UP: float = 5.0
const DONE_SECONDS: float = 2.2

## The height follows the still water, never the waves, and goes down slower than up (per second).
const RISE_RATE: float = 4.0
const SINK_RATE: float = 1.7
const FOCUS_RATE: float = 2.4
## How fast it turns to what it looks at (per second), and at most (rad/s).
const AIM_RATE: float = 6.0
const TILT_MOST: float = 0.16
const TURN_MOST: float = 0.5
## From the view at the dock to the one on the river (s).
const SAIL_SECONDS: float = 2.0

## Extra pull back and side step, for the menu backdrop.
var distance: float = 1.0
var side: float = 0.0

var _shake: ScreenShake = ScreenShake.new()
var _yaw: float = 0.0
var _ready_once: bool = false
var _swing: float = 0.0
var _linger: float = 0.0
var _swing_side: float = 1.0
var _focus: Vector3 = Vector3.ZERO
var _done: float = 0.0
## 0 the view at the dock, 1 the one on the river.
var _sail: float = 0.0


func reset() -> void:
	_ready_once = false
	_swing = 0.0
	_linger = 0.0
	_done = 0.0


## One soft swing, for a waterfall or a boat that tips over. Knocks leave the camera alone.
func nudge(power: float) -> void:
	_shake.nudge(power)


## 0 = behind the boat, 1 = the waterfall view.
func swing() -> float:
	return _swing


func follow(river: River, snapshot: LegSnapshot, boat: Vector3, delta: float) -> void:
	var tangent: Vector2 = river.tangent_at(snapshot.boat_position.y + 6.0)
	var yaw: float = atan2(tangent.x, tangent.y)
	var docked: bool = snapshot.phase == LegSim.Phase.DOCK
	_update_swing(river, snapshot, delta)
	var part: float = smoothstep(0.0, 1.0, _swing)
	var over: bool = snapshot.phase == LegSim.Phase.DONE
	_done = move_toward(_done, 1.0 if over else 0.0, delta / DONE_SECONDS)
	_sail = move_toward(_sail, 0.0 if docked else 1.0, delta / SAIL_SECONDS)
	if not _ready_once:
		_sail = 0.0 if docked else 1.0
	var sail: float = smoothstep(0.0, 1.0, _sail)
	var rise: float = smoothstep(0.0, 1.0, _done) * (1.0 - part)
	var back: float = lerpf(lerpf(9.6, 12.2, sail), 11.6, part) + DONE_BACK * rise
	var up: float = lerpf(5.6, 6.2, sail) + DONE_UP * rise
	var ahead: float = lerpf(lerpf(2.0, 8.5, sail), 5.0, part)
	var sideways: float = lerpf(lerpf(-2.2, 0.0, sail) + side, 0.0, part)
	var still: Vector3 = Vector3(
		boat.x, RiverScenery.surface_height(river, snapshot.boat_position.y), boat.z
	)
	if not _ready_once:
		_yaw = yaw
		_focus = still
	_yaw = lerp_angle(_yaw, yaw, minf(delta * 1.6, 1.0))
	# Waves and knocks move the boat in the picture, not the picture. Down a fall it follows late,
	# so the drop is seen.
	_focus = Vector3(still.x, lerpf(_focus.y, still.y, 1.0 - exp(-FOCUS_RATE * delta)), still.z)
	var turn: float = _yaw + part * FALL_SWING * _swing_side
	var view: Vector3 = Vector3(sin(turn), 0.0, -cos(turn))
	var right: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
	var wanted: Vector3 = _focus + Vector3.UP * up * distance + right * sideways
	wanted -= view * back * distance
	# Never inside the wall of a gorge.
	var room: float = (
		river.half_width_at(-wanted.z) + lerpf(40.0, 0.5, RiverScenery.gorge(river, -wanted.z))
	)
	# At a fall it stays over the water: from the bank a third of the picture was grass.
	room = lerpf(room, minf(room, river.half_width_at(-wanted.z) + 0.5), part)
	var middle: float = river.center_at(-wanted.z)
	wanted.x = clampf(wanted.x, middle - room, middle + room)
	# Swinging back behind a boat that is slow below a fall it passes the boulders of the lip.
	var land: float = RiverScenery.surface_height(river, -wanted.z - LIP_AHEAD)
	wanted.y = maxf(wanted.y, land + LIP_ROOM)
	if _ready_once:
		var rate: float = RISE_RATE if wanted.y > position.y else SINK_RATE
		var height: float = lerpf(position.y, wanted.y, 1.0 - exp(-rate * delta))
		wanted = position.lerp(wanted, 1.0 - exp(-9.0 * delta))
		wanted.y = height
	position = wanted
	var look: Vector3 = _focus + view * ahead + right * sideways * 0.8
	_aim(look, delta)
	fov = lerpf(52.0, 56.0, part)
	_ready_once = true
	_shake.strength = Settings.data.screen_shake
	var offset: Vector2 = _shake.update(delta) * 0.012
	h_offset = offset.x
	v_offset = offset.y


## Turns to a point, never faster than TILT_MOST and TURN_MOST however fast the point moves.
func _aim(at: Vector3, delta: float) -> void:
	var way: Vector3 = at - position
	var tilt: float = atan2(way.y, Vector2(way.x, way.z).length())
	var turn: float = atan2(-way.x, -way.z)
	if _ready_once:
		var share: float = 1.0 - exp(-AIM_RATE * delta)
		var up: float = (tilt - rotation.x) * share
		var around: float = angle_difference(rotation.y, turn) * share
		tilt = rotation.x + clampf(up, -TILT_MOST * delta, TILT_MOST * delta)
		turn = rotation.y + clampf(around, -TURN_MOST * delta, TURN_MOST * delta)
	rotation = Vector3(tilt, turn, 0.0)


func _update_swing(river: River, snapshot: LegSnapshot, delta: float) -> void:
	var y: float = snapshot.boat_position.y
	var near: bool = snapshot.air_ticks > 0
	for fall_y: float in river.falls:
		if y > fall_y - FALL_LEAD and y <= fall_y:
			near = true
			if _swing <= 0.01:
				# To the side with more water, so it never has to dodge the bank.
				_swing_side = signf(snapshot.boat_position.x - river.center_at(fall_y) + 0.01)
	if near:
		_linger = FALL_LINGER
	_linger = maxf(_linger - delta, 0.0)
	var wanted: float = 1.0 if _linger > 0.0 and not Juice.reduced_motion else 0.0
	var seconds: float = SWING_SECONDS if wanted > 0.0 else BACK_SECONDS
	_swing = move_toward(_swing, wanted, delta / seconds)
