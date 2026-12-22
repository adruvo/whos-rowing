class_name RiverCamera
extends Camera3D
## Chase camera. Stays behind the boat, closer at the dock, and swings around to the side
## when the boat goes over a waterfall so the jump is seen from where it looks best.

## The swing starts this many meters before the lip.
const FALL_LEAD: float = 5.0
const FALL_SWING: float = 1.8
const FALL_LINGER: float = 0.55
## The camera keeps this high (m) over the water at its place, and rises so far before a lip.
const LIP_ROOM: float = 3.0
const LIP_AHEAD: float = 3.0
## When a leg is over the camera rises and steps back for a look at the whole boat, above
## the finish line, and keeps that view behind the panels.
const DONE_BACK: float = 3.5
const DONE_UP: float = 5.0
const DONE_SECONDS: float = 1.2

## A mishap pulls the camera in for a moment, so the faces are seen: how much closer (part of
## the distance), how long, and the quiet time until the next one.
const CLOSER: float = 0.3
const PUNCH_SECONDS: float = 1.5
const PUNCH_REST: float = 20.0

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
var _punch: float = 0.0
var _punch_rest: float = 0.0


func reset() -> void:
	_ready_once = false
	_swing = 0.0
	_linger = 0.0
	_done = 0.0
	_punch = 0.0
	_punch_rest = 0.0


## One soft swing, for a waterfall or a boat that tips over. Knocks leave the camera alone.
func nudge(power: float) -> void:
	_shake.nudge(power)


## Closer to the crew for a moment. Not with reduced motion.
func punch() -> void:
	if _punch_rest <= 0.0 and not Juice.reduced_motion:
		_punch = PUNCH_SECONDS
		_punch_rest = PUNCH_REST


## How far the camera is pulled in, 0..1: fast in, slowly out.
func closeness() -> float:
	var age: float = PUNCH_SECONDS - _punch
	return smoothstep(0.0, 0.18, age) * smoothstep(0.0, 0.7, _punch)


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
	var rise: float = smoothstep(0.0, 1.0, _done) * (1.0 - part)
	var back: float = lerpf(9.6 if docked else 12.2, 10.5, part) + DONE_BACK * rise
	var up: float = lerpf(5.6 if docked else 6.2, 4.2, part) + DONE_UP * rise
	var ahead: float = lerpf(2.0 if docked else 8.5, 0.0, part)
	_punch = maxf(_punch - delta, 0.0)
	_punch_rest = maxf(_punch_rest - delta, 0.0)
	var near: float = closeness() * (1.0 - part) * (1.0 - rise)
	back *= 1.0 - CLOSER * near
	up *= 1.0 - CLOSER * 0.8 * near
	ahead = lerpf(ahead, 4.0, near)
	var sideways: float = lerpf((-2.2 if docked else 0.0) + side, 0.0, part)
	if not _ready_once:
		_yaw = yaw
		_focus = boat
	_yaw = lerp_angle(_yaw, yaw, minf(delta * 1.6, 1.0))
	# The height follows softly: the boat drops out of the picture a little, then the
	# camera catches up.
	_focus = Vector3(boat.x, lerpf(_focus.y, boat.y, minf(delta * 5.0, 1.0)), boat.z)
	var turn: float = _yaw + part * FALL_SWING * _swing_side
	var view: Vector3 = Vector3(sin(turn), 0.0, -cos(turn))
	var right: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
	var wanted: Vector3 = _focus + Vector3.UP * up * distance + right * sideways
	wanted -= view * back * distance
	# Never inside the wall of a gorge.
	var room: float = (
		river.half_width_at(-wanted.z) + lerpf(40.0, 0.5, RiverScenery.gorge(river, -wanted.z))
	)
	# At a fall it hangs over the edge of the water: from the bank a third of the picture was grass.
	room = lerpf(room, minf(room, river.half_width_at(-wanted.z) + 2.5), part)
	var middle: float = river.center_at(-wanted.z)
	wanted.x = clampf(wanted.x, middle - room, middle + room)
	# Swinging back behind a boat that is slow below a fall it passes the boulders of the lip.
	var land: float = RiverScenery.surface_height(river, -wanted.z - LIP_AHEAD)
	wanted.y = maxf(wanted.y, land + lerpf(LIP_ROOM, 2.2, part))
	if _ready_once:
		wanted = position.lerp(wanted, minf(delta * 9.0, 1.0))
	position = wanted
	var look: Vector3 = _focus + view * ahead + right * sideways * 0.8
	look_at(look + Vector3.UP * part * 0.8, Vector3.UP)
	fov = lerpf(52.0, 60.0, part)
	_ready_once = true
	_shake.strength = Settings.data.screen_shake
	var offset: Vector2 = _shake.update(delta) * 0.012
	h_offset = offset.x
	v_offset = offset.y


func _update_swing(river: River, snapshot: LegSnapshot, delta: float) -> void:
	var y: float = snapshot.boat_position.y
	var near: bool = snapshot.air_ticks > 0
	for fall_y: float in river.falls:
		if y > fall_y - FALL_LEAD and y <= fall_y:
			near = true
			if _swing <= 0.01:
				# Look from the side with more water between the boat and the bank.
				_swing_side = signf(river.center_at(fall_y) - snapshot.boat_position.x + 0.01)
	if near:
		_linger = FALL_LINGER
	_linger = maxf(_linger - delta, 0.0)
	var wanted: float = 1.0 if _linger > 0.0 and not Juice.reduced_motion else 0.0
	_swing = move_toward(_swing, wanted, delta * (1.5 if wanted > 0.0 else 1.1))
