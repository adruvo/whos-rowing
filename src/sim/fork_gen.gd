class_name ForkGen
extends RefCounted
## Puts the islands, the piers and what waits in the arms on a river that is being made (RiverGen).
## Everything comes from the seed.

## Meters of river a fork takes, with the water that opens before it and closes after it.
const LENGTH: float = 94.0
## Between the doors of ice there is less time.
const LENGTH_ON_ICE: float = 78.0
## Open water before one when what comes before it takes the eyes.
const CLEAR_VIEW: float = 36.0
## And before the rope or the arm across the river: the last scene has the river to itself.
const GATE_VIEW: float = 34.0
## Open water from one island to the next: out of one arm, then a look at the next sign. A
## leg may be drawn a third shorter.
const BETWEEN: float = (RiverFork.LEAD + RiverFork.OUT) * 1.4
## No fork before the boat is under way.
const FIRST: float = 85.0
## How likely each arm is (RiverFork.Arm), a row per river. The mail river has piers everywhere.
const WEIGHTS: Array[Array] = [
	[0.0, 1.0, 1.0, 1.0, 1.0, 1.0],
	[0.0, 1.2, 1.2, 1.0, 0.7, 1.0],
	[0.0, 1.2, 0.4, 1.0, 1.1, 1.0],
	[0.0, 1.3, 1.0, 1.0, 1.0, 1.0],
	[0.0, 1.0, 1.1, 1.0, 1.0, 0.8],
	[0.0, 1.0, 1.0, 0.9, 1.1, 1.2],
]
## The arms a new crew meets first: pairs of the second, third and fourth leg of the first river.
const LESSONS: PackedInt32Array = [
	RiverFork.Arm.SHORT_CUT,
	RiverFork.Arm.VILLAGE,
	RiverFork.Arm.MILL,
	RiverFork.Arm.SHORT_CUT,
	RiverFork.Arm.CAVE,
	RiverFork.Arm.CREEK,
]
const PIERS_PER_LEG: int = 3
## Where the piers of the mail river are looked for (share of the way), and how far around.
## The late post: twice as many.
const PIER_SHARES_LATE: PackedFloat32Array = [0.14, 0.28, 0.42, 0.56, 0.7, 0.84]
const PIER_SHARES: PackedFloat32Array = [0.2, 0.47, 0.76]
const PIER_SEARCH: float = 3.0
const PIER_STEPS: int = 24
## The head of a pier stands so far out in the water (m).
const PIER_OUT: float = 2.4
const PIER_APART: float = 46.0
## Stones in the arms: distance of two in the short cut and of two walls of them in the cave.
const SPLASH_STEP: float = 18.0
const CAVE_STEP: float = 17.0
const STONE_ROOM: float = 4.2
const CAVE_ROOM: float = 4.3
## Crates in the arms: beside the lane, in reach of somebody at the rail.
const FIND_ASIDE: float = 2.7


## Draws the plain stretches of a leg and gives islands the place of the longest of them.
static func insert(
	river: River, rng: SimRng, kinds: PackedInt32Array, lengths: PackedFloat32Array
) -> void:
	if river.river_index + river.leg_index == 0:
		return
	var row: Array = RiverDefs.PLAIN[clampi(river.river_index, 0, RiverDefs.PLAIN.size() - 1)]
	var weights: PackedFloat32Array = PackedFloat32Array(row)
	for index: int in range(1, kinds.size() - 1):
		if kinds[index] <= RiverDefs.Seg.GORGE:
			kinds[index] = rng.weighted_index(weights)
	var left: int = RiverDefs.fork_count(river.river_index, river.leg_index)
	while left > 0:
		left -= 1
		var at: int = _longest_plain(kinds, lengths)
		if at < 0:
			at = _second_of_a_kind(kinds)
		if at < 0:
			at = kinds.size() - 1
			kinds.insert(at, RiverDefs.Seg.FORK)
			lengths.insert(at, 0.0)
		kinds[at] = RiverDefs.Seg.FORK
		var size: float = LENGTH_ON_ICE if RiverDefs.is_frosty(river.river_index) else LENGTH
		lengths[at] = size * rng.range_float(0.94, 1.08)
	for index: int in range(kinds.size() - 1, 0, -1):
		if kinds[index] == RiverDefs.Seg.FORK and _takes_the_eyes(kinds[index - 1]):
			var is_second: bool = kinds[index - 1] == RiverDefs.Seg.FORK
			kinds.insert(index, RiverDefs.Seg.CALM)
			lengths.insert(index, BETWEEN if is_second else CLEAR_VIEW)
	var last: int = kinds.size() - 1
	if kinds[last - 1] == RiverDefs.Seg.FORK:
		# The two arms meet well before the yard, and before the gate of a big one.
		var clear: float = CLEAR_VIEW
		if StageRules.has_gate(river.stage, river.leg_index):
			clear = StageRules.GATE + GATE_VIEW
		lengths[last] = maxf(lengths[last], clear + River.FINISH_MARGIN)


static func _takes_the_eyes(kind: int) -> bool:
	# One sees the sign over ice and over a whirlpool, not through a bridge, a fall or fog.
	return (
		kind in [RiverDefs.Seg.BRIDGE, RiverDefs.Seg.FALLS, RiverDefs.Seg.FOG, RiverDefs.Seg.FORK]
	)


## A leg without a plain stretch gives the second of two alike, so it does not get longer.
static func _second_of_a_kind(kinds: PackedInt32Array) -> int:
	for index: int in range(kinds.size() - 2, 1, -1):
		var is_free: bool = (
			kinds[index] != RiverDefs.Seg.FORK and kinds[index] != RiverDefs.Seg.FALLS
		)
		is_free = is_free and kinds[index - 1] != RiverDefs.Seg.FORK
		is_free = is_free and kinds[index + 1] != RiverDefs.Seg.FORK
		if is_free and kinds.find(kinds[index], 1) < index and index > 2:
			return index
	return -1


static func _longest_plain(kinds: PackedInt32Array, lengths: PackedFloat32Array) -> int:
	var found: int = -1
	var from: float = 0.0
	for index: int in range(1, kinds.size() - 1):
		from += lengths[index - 1]
		if from < FIRST or kinds[index - 1] == RiverDefs.Seg.FORK:
			continue
		if kinds[index + 1] == RiverDefs.Seg.FORK:
			continue
		if kinds[index] <= RiverDefs.Seg.GORGE and (found < 0 or lengths[index] > lengths[found]):
			found = index
	return found


## The islands, once the banks are known.
static func place(
	river: River, rng: SimRng, kinds: PackedInt32Array, lengths: PackedFloat32Array
) -> void:
	var from: float = 0.0
	var number: int = 0
	for index: int in kinds.size():
		var to: float = from + lengths[index]
		if kinds[index] == RiverDefs.Seg.FORK:
			var pair: Vector2i = arms_of(
				river.river_index, river.leg_index, number, river.seed_value
			)
			var fork: RiverFork = RiverFork.new()
			fork.left = pair.x as RiverFork.Arm
			fork.right = pair.y as RiverFork.Arm
			fork.sway = rng.range_float(0.0, TAU)
			if _measure(river, fork, from - 20.0, to + 20.0):
				river.forks.append(fork)
			number += 1
		from = to


## Finds the two ends of an island. False when the river is nowhere wide enough.
static func _measure(river: River, fork: RiverFork, from: float, to: float) -> bool:
	var y: float = from
	fork.start = -1.0
	while y <= to:
		var middle: float = river.center_at(y)
		var half: float = river.half_width_at(y)
		var land: Vector2 = fork.island(middle - half, middle + half)
		if land.y - land.x >= RiverFork.TIP:
			if fork.start < 0.0:
				fork.start = y
			fork.end = y
		y += 0.5
	return fork.start >= 0.0 and fork.end - fork.start > 60.0


## The two arms of an island. Never the pair of the one before it.
static func arms_of(river: int, leg: int, number: int, seed_value: int) -> Vector2i:
	var rng: SimRng = SimRng.new(SimRng.seed_from_string("arms/%d/%d" % [seed_value, river]))
	var before: Vector2i = Vector2i.ZERO
	for at_leg: int in RiverDefs.LEGS_PER_RIVER:
		for at_number: int in RiverDefs.fork_count(river, at_leg):
			var pair: Vector2i = _draw(river, at_leg, before, rng)
			if at_leg == leg and at_number == number:
				return pair
			before = pair
	return before


static func _draw(river: int, leg: int, before: Vector2i, rng: SimRng) -> Vector2i:
	var first: int = RiverFork.Arm.NONE
	var second: int = RiverFork.Arm.NONE
	if river == 0:
		first = LESSONS[(leg - 1) * 2]
		second = LESSONS[(leg - 1) * 2 + 1]
	else:
		for attempt: int in 12:
			var weights: PackedFloat32Array = PackedFloat32Array(WEIGHTS[river] as Array)
			first = rng.weighted_index(weights)
			weights[first] = 0.0
			second = rng.weighted_index(weights)
			var is_old: bool = (
				(first == before.x or first == before.y)
				and (second == before.x or second == before.y)
			)
			if not is_old:
				break
	return Vector2i(first, second) if rng.chance(0.5) else Vector2i(second, first)


## Stones, crates and piers in the arms and along the mail river. After the jams and before the
## troubles, who keep away from all of it.
static func furnish(river: River, rng: SimRng) -> void:
	for fork: RiverFork in river.forks:
		_clear(river, fork.start - RiverFork.LEAD, fork.end + RiverFork.BACK)
		var tip: Vector2 = tip_of(river, fork)
		river.rocks.append(Vector3(tip.x, tip.y, RiverFork.TIP_RADIUS))
		for side: int in [-1, 1]:
			match fork.arm(side):
				RiverFork.Arm.SHORT_CUT:
					_stones(river, fork, side, rng)
				RiverFork.Arm.VILLAGE:
					_pier(river, fork.pier_y(), side)
				RiverFork.Arm.MILL:
					var chute: Vector2 = _beside(river, fork, side, fork.gate_y() + 3.0, -5.0)
					var sack: int = CrateDefs.index_of("flour")
					river.finds.append(Vector4(chute.x, chute.y, float(sack), RiverFork.Arm.MILL))
				RiverFork.Arm.CAVE:
					_cave(river, fork, side, rng)
				RiverFork.Arm.CREEK:
					_finds(river, fork, side, 2, rng)
	if river.river_index == RiverDefs.index_of(RiverDefs.MAIL_RIVER):
		_mail_piers(river, rng)
	river.piers = _by_y(river.piers)
	for index: int in river.piers.size():
		river.piers[index].w = float(index % 3 + 1)
	river.finds = _by_y(river.finds)
	var sorted: Array = Array(river.rocks)
	sorted.sort_custom(RiverGen.by_y)
	river.rocks = PackedVector3Array(sorted)


static func tip_of(river: River, fork: RiverFork) -> Vector2:
	var middle: float = river.center_at(fork.start)
	var half: float = river.half_width_at(fork.start)
	var land: Vector2 = fork.island(middle - half, middle + half)
	return Vector2((land.x + land.y) * 0.5, fork.start + 0.4)


static func _by_y(list: PackedVector4Array) -> PackedVector4Array:
	var sorted: Array = Array(list)
	sorted.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.y < b.y)
	return PackedVector4Array(sorted)


static func _clear(river: River, from: float, to: float) -> void:
	var kept: PackedVector3Array = PackedVector3Array()
	for rock: Vector3 in river.rocks:
		if rock.y < from or rock.y > to:
			kept.append(rock)
	river.rocks = kept


static func _lane(river: River, fork: RiverFork, side: int, y: float) -> float:
	var middle: float = river.center_at(y)
	var half: float = river.half_width_at(y)
	return fork.lane(side, middle - half, middle + half, y)


## A place so far from the lane of an arm toward the outer bank (m), negative toward the island.
static func _beside(river: River, fork: RiverFork, side: int, y: float, out: float) -> Vector2:
	return Vector2(_lane(river, fork, side, y) + float(side) * out, y)


static func _stones(river: River, fork: RiverFork, side: int, rng: SimRng) -> void:
	# Nobody meets a stone before the boat lies straight in the new current.
	var y: float = fork.start + 32.0
	var half: float = RiverFork.HALF[fork.arm(side)]
	var turn: float = 1.0
	while y < fork.end - 8.0:
		var radius: float = rng.range_float(0.8, 1.3)
		var lane: float = _lane(river, fork, side, y)
		var edges: Vector2 = river.edges_at(Vector2(lane, y))
		var x: float = lane + turn * (radius + STONE_ROOM + rng.range_float(0.0, 0.8))
		if x > edges.x + 0.4 and x < edges.y - 0.4 and half > 0.0:
			river.rocks.append(Vector3(x, y, radius))
		turn = -turn
		y += SPLASH_STEP * rng.range_float(0.75, 1.2)


## Walls of stones with one gap each, and what somebody lost between them.
static func _cave(river: River, fork: RiverFork, side: int, rng: SimRng) -> void:
	var y: float = fork.start + RiverFork.DARK_FROM + 8.0
	while y < fork.end - RiverFork.DARK_TO:
		var lane: float = _lane(river, fork, side, y)
		var edges: Vector2 = river.edges_at(Vector2(lane, y))
		for way: float in [-1.0, 1.0]:
			var radius: float = rng.range_float(0.85, 1.15)
			var x: float = lane + way * (CAVE_ROOM + radius)
			if x > edges.x + 0.2 and x < edges.y - 0.2:
				river.rocks.append(Vector3(x, y + rng.range_float(-0.8, 0.8), radius))
		y += CAVE_STEP * rng.range_float(0.9, 1.15)
	_finds(river, fork, side, 2, rng)


static func _finds(river: River, fork: RiverFork, side: int, count: int, rng: SimRng) -> void:
	var kind: RiverFork.Arm = fork.arm(side)
	var weights: PackedFloat32Array = CrateDefs.weights(river.river_index, river.leg_index)
	var turn: float = 1.0 if rng.chance(0.5) else -1.0
	for index: int in count:
		var share: float = (float(index) + 1.0) / (float(count) + 1.0)
		var y: float = lerpf(fork.start + 14.0, fork.end - 8.0, share)
		var type: int = rng.weighted_index(weights)
		if kind == RiverFork.Arm.CREEK:
			# Nobody smuggles socks.
			for attempt: int in 3:
				var other: int = rng.weighted_index(weights)
				if CrateDefs.VALUES[other] > CrateDefs.VALUES[type]:
					type = other
		elif kind == RiverFork.Arm.CAVE and index == 0:
			# What somebody lost in the dark and did not come back for: the first one is a cheap one.
			var other: int = rng.weighted_index(weights)
			if CrateDefs.VALUES[other] < CrateDefs.VALUES[type]:
				type = other
		var at: Vector2 = Vector2(_lane(river, fork, side, y) + turn * FIND_ASIDE, y)
		_clear_spot(river, at)
		river.finds.append(Vector4(at.x, at.y, float(type), float(kind)))
		turn = -turn


static func _clear_spot(river: River, at: Vector2) -> void:
	var kept: PackedVector3Array = PackedVector3Array()
	for rock: Vector3 in river.rocks:
		if Vector2(rock.x, rock.y).distance_to(at) > rock.z + 1.3:
			kept.append(rock)
	river.rocks = kept


## A pier on the outer bank. side: -1 for the left one.
static func _pier(river: River, y: float, side: int) -> void:
	var edge: float = river.center_at(y) + float(side) * river.half_width_at(y)
	river.piers.append(Vector4(edge - float(side) * PIER_OUT, y, float(side), 1.0))


static func _mail_piers(river: River, rng: SimRng) -> void:
	var is_late: bool = StageDefs.rule(river.stage) == StageDefs.Rule.POST
	for share: float in PIER_SHARES_LATE if is_late else PIER_SHARES:
		var wanted: float = lerpf(River.DOCK_Y, river.finish_y(), share)
		var side: int = 1 if rng.chance(0.5) else -1
		for step: int in PIER_STEPS:
			var y: float = (
				wanted + float((step + 1) / 2) * PIER_SEARCH * (1.0 if step % 2 else -1.0)
			)
			if _is_free(river, y):
				var middle: float = river.center_at(y)
				var edge: Vector2 = Vector2(middle + float(side) * river.half_width_at(y), y)
				var kept: PackedVector3Array = PackedVector3Array()
				for rock: Vector3 in river.rocks:
					if Vector2(rock.x, rock.y).distance_to(edge) > 9.0:
						kept.append(rock)
				river.rocks = kept
				_pier(river, y, side)
				break


static func _is_free(river: River, y: float) -> bool:
	if y < 44.0 or y > river.finish_y() - 30.0 or not Deeds.is_open_water(river, y):
		return false
	if Deeds.is_near(river, y, 26.0):
		return false
	for pier: Vector4 in river.piers:
		if absf(pier.y - y) < PIER_APART:
			return false
	return true
