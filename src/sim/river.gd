class_name River
extends RefCounted
## One generated river leg: sampled centerline, width and current, plus obstacles.
## Sim space is 2D: x is across the river, y is the distance downstream in meters.

const STEP: float = 2.0
const DOCK_Y: float = 12.0
const FINISH_MARGIN: float = 22.0
const FALL_DROP: float = 5.0
## Ice floes: every gate is a row of floes from each bank toward a gap that opens and closes.
const FLOE_RADIUS: float = 1.6
## Half of the gap when the door is wide open. Closed, the floes of both sides touch.
## Ahead of a floe gate the water draws toward the door: from this far (m), this much per
## metre off the door (1/s), at most this fast (m/s).
const FLOE_DRAW: float = 18.0
const FLOE_PULL: float = 0.3
const FLOE_PULL_MAX: float = 1.0
const FLOE_GAP: float = 5.0
## Gap that a boat fits through.
const FLOE_PASS: float = 1.9
## Whirlpools: speed of the water around the eye (m/s), the pull toward it and how fast
## the water turns a boat that lies in it (rad/s at the eye).
const WHIRL_SPEED: float = 2.4
const WHIRL_PULL: float = 0.55
const WHIRL_TURN: float = 1.15

var length: float = 0.0
var river_index: int = 0
var leg_index: int = 0
## The voyage seed it was made from, so a view can build the next leg ahead of time.
var seed_value: int = 0
## The stage of the season it is made for (StageDefs), NONE for none.
var stage: int = StageDefs.NONE
## The difficulty and the day of its voyage (VoyageRiver), for the leg after this one.
var level: int = DifficultyDefs.Level.NORMAL
var day: int = -1
## Dark from the dock to the yard.
var is_night: bool = false
## The floe door the ice bell keeps shut, -1 for none, and half of its gap (TroubleBell).
var shut: int = -1
var shut_gap: float = 0.0
var center: PackedFloat32Array = PackedFloat32Array()
var half_width: PackedFloat32Array = PackedFloat32Array()
var current: PackedFloat32Array = PackedFloat32Array()
## Offset from the centerline of a lane that is free of rocks. Bots steer along it.
var lane: PackedFloat32Array = PackedFloat32Array()
## RiverDefs.Seg per sample.
var kinds: PackedByteArray = PackedByteArray()
## Rocks as (x, y, radius), sorted by y.
var rocks: PackedVector3Array = PackedVector3Array()
var bridges: PackedFloat32Array = PackedFloat32Array()
var falls: PackedFloat32Array = PackedFloat32Array()
## What waits for the whole crew as (Deeds.Kind, x, y), in order. See Deeds.
var deeds: PackedVector3Array = PackedVector3Array()
## Who makes trouble where, as (TroubleDefs.Kind, twist, y, second of a pair), see TroubleDealer.
var troubles: PackedVector4Array = PackedVector4Array()
## Fog banks as (start, end), in order. Rocks inside are stumps only the wisp shows.
var fogs: PackedVector2Array = PackedVector2Array()
## Floe gates as (y, offset of the gap from the centerline, period in ticks, phase 0..1),
## sorted by y.
var floe_gates: PackedVector4Array = PackedVector4Array()
## Whirlpools as (x, y, radius, spin): spin 1 turns the water toward +x at its downstream
## side, -1 the other way. Sorted by y.
var whirls: PackedVector4Array = PackedVector4Array()
## Lost ducklings beside the lane, see Ducklings. Sorted by y.
var ducklings: PackedVector2Array = PackedVector2Array()
## Islands, in order.
var forks: Array[RiverFork] = []
## Piers with somebody on them as (x of the head, y, side of the bank, mark 1..3), sorted by y.
var piers: PackedVector4Array = PackedVector4Array()
## Crates that wait in the arms as (x, y, type, RiverFork.Arm), sorted by y.
var finds: PackedVector4Array = PackedVector4Array()
## The arm the boat is in: -1 left, 1 right, 0 on the undivided river. See notice().
var side: int = 0
## The arm it is going for, while there still is a choice.
var wish: int = 1
## Tick of the leg. Floes move with it; a guest takes it from the snapshot.
var clock: float = 0.0


## How far down the leg a place is, 0 at the dock and 1 at the finish.
func share_at(y: float) -> float:
	return (y - DOCK_Y) / maxf(finish_y() - DOCK_Y, 1.0)


## Bridges and waterfalls as shares of the way, for the progress bar.
func marks() -> PackedFloat32Array:
	var found: PackedFloat32Array = PackedFloat32Array()
	for y: float in bridges + falls:
		found.append(share_at(y))
	return found


func finish_y() -> float:
	return length - FINISH_MARGIN


func center_at(y: float) -> float:
	return _sample(center, y)


func half_width_at(y: float) -> float:
	return _sample(half_width, y)


## The water where the boat is, at y: in an arm it has a speed of its own.
func current_at(y: float) -> float:
	return _current_on(y, side)


## Where the water is free of rocks at y, in the arm of the boat or the one it wants.
func lane_x_at(y: float) -> float:
	var usual: float = _sample(center, y) + _sample(lane, y)
	for fork: RiverFork in forks:
		if y < fork.start - RiverFork.LEAD or y > fork.end + RiverFork.OUT:
			continue
		var way: int = side if side != 0 else wish
		var middle: float = _sample(center, y)
		var half: float = _sample(half_width, y)
		var inner: float = fork.lane(way, middle - half, middle + half, y)
		var share: float = smoothstep(fork.start - RiverFork.LEAD, fork.start - 6.0, y)
		return lerpf(
			usual, inner, share * (1.0 - smoothstep(fork.end, fork.end + RiverFork.OUT, y))
		)
	return usual


## The island at y, null for none.
func fork_at(y: float) -> RiverFork:
	for fork: RiverFork in forks:
		if fork.holds(y):
			return fork
	return null


## The next island whose tip is ahead of y within reach (m), null for none.
func fork_ahead(y: float, reach: float) -> RiverFork:
	for fork: RiverFork in forks:
		if fork.start > y and fork.start - y < reach:
			return fork
	return null


## -1 or 1 for a point beside an island, 0 on the undivided river.
func side_at(point: Vector2) -> int:
	var fork: RiverFork = fork_at(point.y)
	if fork == null:
		return 0
	var middle: float = _sample(center, point.y)
	var half: float = _sample(half_width, point.y)
	var land: Vector2 = fork.island(middle - half, middle + half)
	return -1 if point.x < (land.x + land.y) * 0.5 else 1


## Left and right edge of the water a point is in.
func edges_at(point: Vector2) -> Vector2:
	var middle: float = _sample(center, point.y)
	var half: float = _sample(half_width, point.y)
	var edges: Vector2 = Vector2(middle - half, middle + half)
	var fork: RiverFork = fork_at(point.y)
	if fork == null:
		return edges
	var land: Vector2 = fork.island(edges.x, edges.y)
	if point.x < (land.x + land.y) * 0.5:
		return Vector2(edges.x, land.x)
	return Vector2(land.y, edges.y)


func arm_at(point: Vector2) -> RiverFork.Arm:
	var fork: RiverFork = fork_at(point.y)
	return fork.arm(side_at(point)) if fork != null else RiverFork.Arm.NONE


## Tells the river where the boat is. Every machine does it, before it asks for the lane or current.
func notice(boat: Vector2) -> void:
	side = side_at(boat)
	if side != 0:
		wish = side


## Black as a boot: inside a cave.
func is_dark(point: Vector2) -> bool:
	if is_night:
		return point.y > DOCK_Y + 14.0 and point.y < finish_y() - 6.0
	var fork: RiverFork = fork_at(point.y)
	return fork != null and fork.is_dark(point.y) and arm_at(point) == RiverFork.Arm.CAVE


## True beside an island, or so near to one that nothing else should begin.
func is_forked(y: float, room: float = 0.0) -> bool:
	for fork: RiverFork in forks:
		if y > fork.start - room and y < fork.end + room:
			return true
	return false


## How fast the water runs at a point, whichever arm it is in.
func speed_at(point: Vector2) -> float:
	return _current_on(point.y, side_at(point))


func _current_on(y: float, at_side: int) -> float:
	var speed: float = _sample(current, y)
	if at_side == 0:
		return speed
	var fork: RiverFork = fork_at(y)
	return fork.current(at_side, y, speed) if fork != null else speed


func kind_at(y: float) -> int:
	if kinds.is_empty():
		return RiverDefs.Seg.CALM
	return kinds[clampi(roundi(y / STEP), 0, kinds.size() - 1)]


## Index of the fog bank at y, -1 in clear air.
func fog_at(y: float) -> int:
	for index: int in fogs.size():
		if y >= fogs[index].x and y <= fogs[index].y:
			return index
	return -1


func has_trouble(kind: int) -> bool:
	for place: Vector4 in troubles:
		if roundi(place.x) == kind:
			return true
	return false


## Unit vector along the river at y.
func tangent_at(y: float) -> Vector2:
	var slope: float = (center_at(y + STEP) - center_at(y - STEP)) / (2.0 * STEP)
	return Vector2(slope, 1.0).normalized()


## Velocity of the water at a point: the current, and around a whirlpool its swirl.
func water_velocity(point: Vector2) -> Vector2:
	var flow: Vector2 = tangent_at(point.y) * speed_at(point)
	for whirl: Vector4 in whirls:
		if absf(point.y - whirl.y) >= whirl.z:
			continue
		var apart: Vector2 = point - Vector2(whirl.x, whirl.y)
		var distance: float = apart.length()
		if distance >= whirl.z or distance < 0.01:
			continue
		var strength: float = sin(PI * distance / whirl.z)
		var around: Vector2 = Vector2(apart.y, -apart.x) / distance * whirl.w
		flow += (around * WHIRL_SPEED - apart / distance * WHIRL_PULL) * strength
	# Ahead of a floe gate the water squeezes through the door and draws a boat toward it.
	for gate: Vector4 in floe_gates:
		var ahead: float = gate.x - point.y
		if ahead <= 0.0 or ahead >= FLOE_DRAW:
			continue
		var door: float = center_at(gate.x) + gate.y
		var pull: float = clampf((door - point.x) * FLOE_PULL, -FLOE_PULL_MAX, FLOE_PULL_MAX)
		flow.x += pull * (1.0 - ahead / FLOE_DRAW)
	return flow


## How fast the water turns a boat at a point (rad/s, positive toward +x), 0 off the whirls.
func swirl_at(point: Vector2) -> float:
	for whirl: Vector4 in whirls:
		var distance: float = point.distance_to(Vector2(whirl.x, whirl.y))
		if distance < whirl.z:
			return whirl.w * WHIRL_TURN * (1.0 - distance / whirl.z)
	return 0.0


## Index of the whirlpool that holds a point, -1 for none.
func whirl_at(point: Vector2) -> int:
	for index: int in whirls.size():
		var whirl: Vector4 = whirls[index]
		if point.distance_to(Vector2(whirl.x, whirl.y)) < whirl.z:
			return index
	return -1


## Half of the gap of a floe gate at a tick: 0 shut, FLOE_GAP wide open. The door stays
## shut and open for a while, it does not only swing.
func floe_gap(gate: int, at_tick: float) -> float:
	if gate == shut:
		return shut_gap
	var data: Vector4 = floe_gates[gate]
	var wave: float = sin(TAU * (at_tick / maxf(data.z, 1.0) + data.w))
	return FLOE_GAP * clampf(0.9 + 0.8 * wave, 0.0, 1.0)


## True when a boat fits through the gate at that tick.
func floe_open(gate: int, at_tick: float) -> bool:
	return floe_gap(gate, at_tick) >= FLOE_PASS


## Floes of the gates near y as (x, y, radius), at the clock plus ahead ticks.
func floes_near(y: float, reach: float, ahead: float = 0.0) -> PackedVector3Array:
	var result: PackedVector3Array = PackedVector3Array()
	for gate: int in floe_gates.size():
		var data: Vector4 = floe_gates[gate]
		if absf(data.x - y) > reach:
			continue
		var middle: float = center_at(data.x) + data.y
		var gap: float = floe_gap(gate, clock + ahead)
		var bank: float = half_width_at(data.x) + FLOE_RADIUS
		for side: float in [-1.0, 1.0]:
			var at: float = middle + side * (gap + FLOE_RADIUS)
			while absf(at - center_at(data.x)) < bank:
				result.append(Vector3(at, data.x, FLOE_RADIUS))
				at += side * FLOE_RADIUS * 1.9
	return result


## Sideways speed of the floes of a gate on the side of x (m/s).
func floe_speed(gate: int, x: float) -> float:
	var data: Vector4 = floe_gates[gate]
	var change: float = floe_gap(gate, clock + 1.0) - floe_gap(gate, clock - 1.0)
	var side: float = signf(x - center_at(data.x) - data.y)
	return side * change * 0.5 * 30.0


## Index of the first floe gate at or after y, floe_gates.size() when there is none.
func next_floe_gate(y: float) -> int:
	for index: int in floe_gates.size():
		if floe_gates[index].x >= y:
			return index
	return floe_gates.size()


## Height of the water surface: every waterfall passed lowers it.
func height_at(y: float) -> float:
	var height: float = 0.0
	for fall_y: float in falls:
		if y > fall_y:
			height -= FALL_DROP
	return height


## Index of the first rock with y >= from_y (rocks are sorted by y).
func first_rock_at(from_y: float) -> int:
	var low: int = 0
	var high: int = rocks.size()
	while low < high:
		var middle: int = (low + high) >> 1
		if rocks[middle].y < from_y:
			low = middle + 1
		else:
			high = middle
	return low


func _sample(values: PackedFloat32Array, y: float) -> float:
	var last: int = values.size() - 1
	if last < 0:
		return 0.0
	var position: float = clampf(y / STEP, 0.0, float(last))
	var index: int = mini(int(position), last - 1) if last > 0 else 0
	if last == 0:
		return values[0]
	return lerpf(values[index], values[index + 1], position - float(index))
