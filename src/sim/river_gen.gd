class_name RiverGen
extends RefCounted
## Builds a River from a river index, a leg index and a seed. Same input, same river,
## on every machine: clients generate the river themselves from the host's seed.

const WAVES: int = 3
const SMOOTH_RADIUS: int = 7
const LANE_CLEARANCE: float = 3.3
const END_STRAIGHT: float = 60.0
const ROCK_TRIES: int = 5
## Fog banks: a gate of stumps every so many meters, with the gap left and right in turn.
const GATE_STEP: float = 36.0
const GATE_GAP: float = 4.2
const GATE_SHIFT_MIN: float = 1.6
const GATE_SHIFT_MAX: float = 3.6
## Floe gates: distance between two of them and how long a door takes to shut and open.
const FLOE_STEP: float = 40.0
## Farthest a floe gap sits from the middle of the river.
const FLOE_SHIFT: float = 1.5
const FLOE_PERIOD_MIN: float = 300.0
const FLOE_PERIOD_MAX: float = 380.0
## Speed of the green wave of a floe stretch (m/s), a steady crew in rhythm.
const FLOE_WAVE_SPEED: float = 2.8
## Whirlpools: distance between two, size, and how far from the middle the eye sits.
const WHIRL_STEP: float = 36.0
const WHIRL_RADIUS: float = 5.2
const WHIRL_OUT: float = 0.42


## stage: the stage of the season it is made for, its rule changes who waits on it.
static func generate(
	river_index: int, leg_index: int, seed_value: int, stage: int = StageDefs.NONE
) -> River:
	var rng: SimRng = SimRng.new(leg_seed(river_index, leg_index, seed_value))
	var river: River = River.new()
	river.river_index = river_index
	river.leg_index = leg_index
	river.seed_value = seed_value
	river.stage = stage
	river.is_night = StageDefs.rule(stage) == StageDefs.Rule.NIGHT
	var plan: PackedInt32Array = RiverDefs.leg_plan(river_index, leg_index)
	var seg_kinds: PackedInt32Array = PackedInt32Array()
	var seg_lengths: PackedFloat32Array = PackedFloat32Array()
	_assemble(plan, rng, seg_kinds, seg_lengths)
	ForkGen.insert(river, rng, seg_kinds, seg_lengths)
	var total: float = 0.0
	for seg_length: float in seg_lengths:
		total += seg_length
	river.length = total
	var samples: int = int(ceilf(total / River.STEP)) + 1
	river.kinds.resize(samples)
	var raw_width: PackedFloat32Array = PackedFloat32Array()
	var raw_current: PackedFloat32Array = PackedFloat32Array()
	raw_width.resize(samples)
	raw_current.resize(samples)
	var seg: int = 0
	var seg_end: float = seg_lengths[0]
	for index: int in samples:
		var y: float = float(index) * River.STEP
		while y > seg_end and seg < seg_kinds.size() - 1:
			seg += 1
			seg_end += seg_lengths[seg]
		var kind: int = seg_kinds[seg]
		river.kinds[index] = kind
		raw_width[index] = RiverDefs.SEG_HALF_WIDTH[kind]
		raw_current[index] = RiverDefs.SEG_CURRENT[kind] * _current_scale(river_index)
	river.half_width = _smooth(raw_width)
	river.current = _smooth(raw_current)
	_shape(river, rng, samples)
	ForkGen.place(river, rng, seg_kinds, seg_lengths)
	_obstacles(river, rng, seg_kinds, seg_lengths)
	river.deeds = Deeds.place(river)
	ForkGen.furnish(river, rng)
	river.troubles = TroubleDealer.deal(river)
	river.ducklings = Ducklings.place(river, leg_seed(river_index, leg_index, seed_value))
	return river


static func leg_seed(river_index: int, leg_index: int, seed_value: int) -> int:
	return SimRng.seed_from_string("%d/%d/%d" % [seed_value, river_index, leg_index])


## Keeps the calm first and last segment, shuffles the rest and varies the lengths.
static func _assemble(
	plan: PackedInt32Array, rng: SimRng, kinds: PackedInt32Array, lengths: PackedFloat32Array
) -> void:
	var middle: Array = []
	for index: int in range(2, plan.size() - 2, 2):
		middle.append(Vector2i(plan[index], plan[index + 1]))
	rng.shuffle(middle)
	kinds.append(plan[0])
	lengths.append(float(plan[1]))
	for item: Vector2i in middle:
		kinds.append(item.x)
		lengths.append(float(item.y) * rng.range_float(1.1, 1.4))
	kinds.append(plan[plan.size() - 2])
	lengths.append(float(plan[plan.size() - 1]))


## Later rivers flow a little faster, up to Thunder Falls. The rivers after it get harder by
## their own rule, not by water a boat cannot row against.
static func _current_scale(river_index: int) -> float:
	return 1.0 + 0.08 * float(mini(river_index, 3))


static func _smooth(values: PackedFloat32Array) -> PackedFloat32Array:
	var result: PackedFloat32Array = PackedFloat32Array()
	result.resize(values.size())
	for index: int in values.size():
		var sum: float = 0.0
		var count: int = 0
		for offset: int in range(-SMOOTH_RADIUS, SMOOTH_RADIUS + 1):
			var at: int = index + offset
			if at >= 0 and at < values.size():
				sum += values[at]
				count += 1
		result[index] = sum / float(count)
	return result


## Centerline bends and the rock-free lane, both sums of seeded sine waves.
static func _shape(river: River, rng: SimRng, samples: int) -> void:
	var amps: PackedFloat32Array = PackedFloat32Array()
	var lengths: PackedFloat32Array = PackedFloat32Array()
	var phases: PackedFloat32Array = PackedFloat32Array()
	for wave: int in WAVES:
		var scale: float = 1.0 / float(wave * wave + 1)
		amps.append(rng.range_float(7.0, 12.0) * scale)
		lengths.append(rng.range_float(170.0, 260.0) * (1.0 / float(wave + 1)))
		phases.append(rng.range_float(0.0, TAU))
	var lane_length: float = rng.range_float(80.0, 130.0)
	var lane_phase: float = rng.range_float(0.0, TAU)
	river.center.resize(samples)
	river.lane.resize(samples)
	for index: int in samples:
		var y: float = float(index) * River.STEP
		var envelope: float = (
			smoothstep(0.0, END_STRAIGHT, y) * smoothstep(0.0, END_STRAIGHT, river.length - y)
		)
		var x: float = 0.0
		for wave: int in WAVES:
			x += sin(y * TAU / lengths[wave] + phases[wave]) * amps[wave]
		river.center[index] = x * envelope
		var room: float = maxf(river.half_width[index] - LANE_CLEARANCE - 1.0, 0.0)
		river.lane[index] = sin(y * TAU / lane_length + lane_phase) * room * 0.6 * envelope


static func _obstacles(
	river: River, rng: SimRng, kinds: PackedInt32Array, lengths: PackedFloat32Array
) -> void:
	var sparse: float = maxf(
		1.7 - 0.22 * float(river.leg_index) - 0.2 * float(river.river_index), 0.8
	)
	var start: float = 0.0
	for seg: int in kinds.size():
		var kind: int = kinds[seg]
		var end: float = start + lengths[seg]
		if kind == RiverDefs.Seg.BRIDGE:
			_bridge(river, (start + end) * 0.5)
		elif kind == RiverDefs.Seg.FALLS:
			river.falls.append(lerpf(start, end, 0.55))
		elif kind == RiverDefs.Seg.FOG:
			_fog(river, rng, start, end)
		elif kind == RiverDefs.Seg.FLOES:
			_floes(river, rng, start, end)
		elif kind == RiverDefs.Seg.WHIRL:
			_whirls(river, rng, start, end)
		var spacing: float = RiverDefs.SEG_ROCK_SPACING[kind] * sparse
		if spacing > 0.0:
			var y: float = start + 8.0
			while y < end - 8.0:
				_rock(river, rng, y)
				y += spacing * rng.range_float(0.6, 1.4)
		start = end
	var sorted: Array = Array(river.rocks)
	sorted.sort_custom(by_y)
	river.rocks = PackedVector3Array(sorted)


static func by_y(a: Vector3, b: Vector3) -> bool:
	return a.y < b.y


static func _rock(river: River, rng: SimRng, y: float) -> void:
	for fall_y: float in river.falls:
		if absf(fall_y - y) < 14.0:
			return
	var half: float = river.half_width_at(y)
	var lane_offset: float = river.lane_x_at(y) - river.center_at(y)
	for attempt: int in ROCK_TRIES:
		var radius: float = rng.range_float(0.8, 1.7)
		var offset: float = rng.range_float(-(half - 1.2), half - 1.2)
		if absf(offset - lane_offset) < radius + LANE_CLEARANCE:
			continue
		river.rocks.append(Vector3(river.center_at(y) + offset, y, radius))
		return


## A fog bank. Gates of stumps leave one gap each; the lane swings from gap to gap.
static func _fog(river: River, rng: SimRng, start: float, end: float) -> void:
	river.fogs.append(Vector2(start, end))
	var side: float = 1.0 if rng.chance(0.5) else -1.0
	var gates: PackedVector2Array = PackedVector2Array()
	var y: float = start + 22.0
	while y < end - 8.0:
		var shift: float = side * rng.range_float(GATE_SHIFT_MIN, GATE_SHIFT_MAX)
		gates.append(Vector2(shift, y))
		_gate(river, rng, shift, y)
		side = -side
		y += GATE_STEP * rng.range_float(0.92, 1.12)
	_steer_lane(river, gates, start, end)


## Bends the rock-free lane through a list of gaps (offset from the centerline, y).
static func _steer_lane(river: River, gates: PackedVector2Array, start: float, end: float) -> void:
	if gates.is_empty():
		return
	var from: Vector2 = Vector2(_lane_at(river, start - 8.0), start - 8.0)
	gates.append(Vector2(_lane_at(river, end + 18.0), end + 18.0))
	for gate: Vector2 in gates:
		for index: int in range(ceili(from.y / River.STEP), floori(gate.y / River.STEP) + 1):
			if index >= 0 and index < river.lane.size():
				var part: float = inverse_lerp(from.y, gate.y, float(index) * River.STEP)
				river.lane[index] = lerpf(from.x, gate.x, smoothstep(0.0, 0.85, part))
		from = gate


static func _lane_at(river: River, y: float) -> float:
	return river.lane_x_at(y) - river.center_at(y)


## Doors of drifting ice near the middle of the river; the lane runs through the gaps. The
## doors of one stretch share a beat and open one after the other like a green wave: a crew
## that keeps rowing at FLOE_WAVE_SPEED meets every door open, a crew that stalls waits once
## and then rides the wave again. The job is the rhythm, not a slalom.
static func _floes(river: River, rng: SimRng, start: float, end: float) -> void:
	var gates: PackedVector2Array = PackedVector2Array()
	var period: float = rng.range_float(FLOE_PERIOD_MIN, FLOE_PERIOD_MAX)
	period = roundf(period * (1.0 - 0.04 * float(river.leg_index)))
	var phase: float = rng.range_float(0.0, 1.0)
	var y: float = start + 18.0
	var first: float = y
	while y < end - 10.0:
		var gap: float = rng.range_float(-FLOE_SHIFT, FLOE_SHIFT)
		var later: float = (y - first) / FLOE_WAVE_SPEED * float(LegSim.TICKS_PER_SECOND)
		river.floe_gates.append(Vector4(y, gap, period, fposmod(phase - later / period, 1.0)))
		gates.append(Vector2(gap, y))
		y += FLOE_STEP * rng.range_float(0.9, 1.15)
	_steer_lane(river, gates, start, end)


## Whirlpools on one side and then the other; the lane passes them on the far side.
static func _whirls(river: River, rng: SimRng, start: float, end: float) -> void:
	var side: float = 1.0 if rng.chance(0.5) else -1.0
	var gates: PackedVector2Array = PackedVector2Array()
	var y: float = start + 22.0
	while y < end - 14.0:
		var half: float = river.half_width_at(y)
		var radius: float = WHIRL_RADIUS + 0.3 * float(mini(river.leg_index, 3))
		var spin: float = 1.0 if rng.chance(0.5) else -1.0
		var eye: float = river.center_at(y) + side * half * WHIRL_OUT
		river.whirls.append(Vector4(eye, y, radius, spin))
		gates.append(Vector2(-side * minf(half - LANE_CLEARANCE - 1.0, half * 0.55), y))
		side = -side
		y += WHIRL_STEP * rng.range_float(0.92, 1.12)
	_steer_lane(river, gates, start, end)


## Stumps on both sides of a gap. Later legs close more of the river.
static func _gate(river: River, rng: SimRng, shift: float, y: float) -> void:
	var half: float = river.half_width_at(y)
	var each: int = 1 + mini(river.leg_index, 2)
	for way: float in [-1.0, 1.0]:
		var at: float = shift + way * GATE_GAP
		for stump: int in each:
			var radius: float = rng.range_float(0.8, 1.15)
			at += way * radius
			if absf(at) < half - 0.4:
				var along: float = y + rng.range_float(-1.2, 1.2)
				river.rocks.append(Vector3(river.center_at(along) + at, along, radius))
			at += way * (radius + 0.5)


## A low bridge on two pillars. The lane is pulled to the middle arch around it.
static func _bridge(river: River, y: float) -> void:
	river.bridges.append(y)
	var half: float = river.half_width_at(y)
	for side: float in [-1.0, 1.0]:
		river.rocks.append(Vector3(river.center_at(y) + side * half * 0.46, y, 0.9))
	var middle: int = roundi(y / River.STEP)
	for offset: int in range(-16, 17):
		var index: int = middle + offset
		if index >= 0 and index < river.lane.size():
			river.lane[index] *= smoothstep(4.0, 16.0, absf(float(offset)))
