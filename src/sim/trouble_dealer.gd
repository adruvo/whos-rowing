class_name TroubleDealer
extends RefCounted
## Deals the troubles of a leg when the river is made (docs/trouble.md): who comes and where, from
## the seed of the voyage, so every machine knows the same. It fills the stretches on which nothing
## else asks the crew for a decision, never with the same characters twice in a row.

## The first one comes when the crew has found its rhythm (m from the dock).
const FIRST: float = 40.0
## Meters from the beginning of one to the next, per river: what a crew rows in about 45 seconds.
## The first river is gentle, and its first leg has more room still.
const STEP: PackedFloat32Array = [112.0, 104.0, 98.0, 96.0, 94.0, 94.0]
const STEP_FIRST_LEG: float = 150.0
const LAST: float = 62.0
const SEARCH: float = 3.0
## How far a kind is looked for before another one gets the place (m).
const PATIENCE: float = 40.0
## Nothing begins so shortly before a waterfall, and nobody stands in the pool after it.
const BEFORE_FALL: float = 26.0
const AFTER_FALL: float = 10.0
## A jam is a piece of work of its own.
const BEFORE_JAM: float = 52.0
const AFTER_JAM: float = 12.0
## Rocks this near to somebody who stands in the river are gone.
const CLEAR: float = 9.0
## Outside of her home the kraken comes on one voyage in so many, from this leg on.
const KRAKEN_VOYAGES: int = 8
const KRAKEN_FROM: int = 8
## The goose joins the troll from this river on, on the last leg.
const PAIR_FROM_RIVER: int = 2
const PAIR_AHEAD: float = 7.0


## The troubles of a leg as (TroubleDefs.Kind, twist, y, 1 for the second one of a pair), by y.
static func deal(river: River) -> PackedVector4Array:
	var found: PackedVector4Array = PackedVector4Array()
	var stage: int = TroubleDefs.stage(river.river_index, river.leg_index)
	var rng: SimRng = SimRng.new(
		SimRng.seed_from_string("trouble/%d/%d" % [river.seed_value, stage])
	)
	var openers: PackedInt32Array = openers_of(river.river_index, river.seed_value)
	var leg: int = posmod(river.leg_index, RiverDefs.LEGS_PER_RIVER)
	var after: int = openers[leg + 1] if leg + 1 < openers.size() else TroubleDefs.Kind.NONE
	var step: float = STEP[river.river_index] if stage > 0 else STEP_FIRST_LEG
	var kind: int = openers[leg]
	var before: int = TroubleDefs.Kind.NONE
	var y: float = FIRST if stage > 0 else FIRST + 90.0
	var last: float = river.finish_y() - LAST
	while y < last:
		if before != TroubleDefs.Kind.NONE:
			# Whoever opens the next leg does not close this one.
			var is_last: bool = y + step >= last
			kind = _draw(river.river_index, stage, before, after if is_last else 0, rng)
		var at: float = _place(river, kind, y, last)
		if at < 0.0:
			kind = _boarder(before, rng, stage)
			at = _place(river, kind, y, last)
		if at < 0.0:
			y += PATIENCE
			continue
		found.append(Vector4(float(kind), float(rng.range_int(0, 3)), at, 0.0))
		before = kind
		y = at + step
	if found.is_empty():
		# No leg without anybody: a boarder comes wherever there is no waterfall.
		var middle: float = lerpf(FIRST, last, 0.6)
		found.append(Vector4(float(_boarder(before, rng, stage)), 0.0, middle, 0.0))
	_meet_the_kraken(river, stage, found)
	_pair(river, found)
	for place: Vector4 in found:
		if TroubleDefs.HAS_PLACE[roundi(place.x)] == 1:
			clear(river, place.z)
	return found


## Who opens each leg of a voyage: whoever is new there, else somebody who did not open the leg
## before it.
static func openers_of(river_index: int, seed_value: int) -> PackedInt32Array:
	var rng: SimRng = SimRng.new(
		SimRng.seed_from_string("openers/%d/%d" % [seed_value, river_index])
	)
	var list: PackedInt32Array = PackedInt32Array()
	var before: int = TroubleDefs.Kind.NONE
	for leg: int in RiverDefs.LEGS_PER_RIVER:
		var stage: int = TroubleDefs.stage(river_index, leg)
		var kind: int = TroubleDefs.debut(stage)
		if kind == TroubleDefs.Kind.NONE or kind == TroubleDefs.Kind.KRAKEN:
			kind = _draw(river_index, stage, before, 0, rng)
		list.append(kind)
		before = kind
	return list


## True where a jam, a fall or the end of the river is too near for anybody to begin.
static func is_quiet(river: River, y: float) -> bool:
	for fall: float in river.falls:
		if y > fall - BEFORE_FALL and y < fall + AFTER_FALL:
			return false
	for deed: Vector3 in river.deeds:
		if y > deed.z - BEFORE_JAM and y < deed.z + AFTER_JAM:
			return false
	return true


static func _draw(river_index: int, stage: int, before: int, after: int, rng: SimRng) -> int:
	var weights: PackedFloat32Array = PackedFloat32Array()
	for kind: int in TroubleDefs.count():
		var family: int = TroubleDefs.FAMILIES[kind]
		var is_same: bool = kind > 0 and family == TroubleDefs.FAMILIES[before]
		is_same = is_same or (after > 0 and family == TroubleDefs.FAMILIES[after])
		var is_out: bool = is_same or not TroubleDefs.is_known(kind, stage)
		weights.append(0.0 if is_out else TroubleDefs.weight(kind, river_index))
	for weight: float in weights:
		if weight > 0.0:
			return rng.weighted_index(weights)
	return TroubleDefs.Kind.BEAVERS


## Somebody who needs no place on the river.
static func _boarder(before: int, rng: SimRng, stage: int) -> int:
	if stage == 0 or before == TroubleDefs.Kind.GOOSE:
		return TroubleDefs.Kind.BEAVERS
	if before == TroubleDefs.Kind.BEAVERS:
		return TroubleDefs.Kind.GOOSE
	return TroubleDefs.Kind.GOOSE if rng.chance(0.5) else TroubleDefs.Kind.BEAVERS


static func _place(river: River, kind: int, from: float, last: float) -> float:
	var is_placed: bool = TroubleDefs.HAS_PLACE[kind] == 1
	var y: float = from + (TroubleDefs.AHEAD[kind] * 0.5 if is_placed else 0.0)
	while y < minf(last, from + PATIENCE + TroubleDefs.AHEAD[kind]):
		if is_quiet(river, y) and (not is_placed or Deeds.is_open_water(river, y)):
			return y
		y += SEARCH
	return -1.0


## The last leg of the last river ends with her, and once in a while she is somewhere else.
static func _meet_the_kraken(river: River, stage: int, found: PackedVector4Array) -> void:
	if found.size() < 2:
		return
	var home: int = TroubleDefs.FROM_LEG[TroubleDefs.Kind.KRAKEN]
	var index: int = found.size() - 1
	if stage != home:
		var rng: SimRng = SimRng.new(
			SimRng.seed_from_string("auntie/%d/%d" % [river.seed_value, river.river_index])
		)
		var is_her_voyage: bool = rng.range_int(1, KRAKEN_VOYAGES) == 1
		var leg: int = rng.range_int(1, 2)
		var is_near_home: bool = river.river_index == home / RiverDefs.LEGS_PER_RIVER
		if not is_her_voyage or is_near_home or stage < KRAKEN_FROM or river.leg_index != leg:
			return
		index = found.size() / 2
	found[index] = Vector4(float(TroubleDefs.Kind.KRAKEN), found[index].y, found[index].z, 0.0)


## On the last leg the goose may drop in while the troll wants his song.
static func _pair(river: River, found: PackedVector4Array) -> void:
	if river.river_index < PAIR_FROM_RIVER or river.leg_index != RiverDefs.LEGS_PER_RIVER - 1:
		return
	for index: int in found.size():
		if roundi(found[index].x) != TroubleDefs.Kind.TROLL:
			continue
		var goose: int = TroubleDefs.Kind.GOOSE
		for near: int in [index - 1, index + 1]:
			if near >= 0 and near < found.size() and roundi(found[near].x) == goose:
				return
		var y: float = found[index].z - PAIR_AHEAD
		found.insert(index + 1, Vector4(float(goose), found[index].y, y, 1.0))
		return


static func clear(river: River, y: float) -> void:
	var kept: PackedVector3Array = PackedVector3Array()
	for rock: Vector3 in river.rocks:
		if absf(rock.y - y) > CLEAR:
			kept.append(rock)
	river.rocks = kept
