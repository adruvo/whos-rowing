class_name TroubleDealer
extends RefCounted
## Deals the troubles of a leg when the river is made (docs/trouble.md): who comes and where, from
## the seed of the voyage, so every machine knows the same. It fills the stretches on which nothing
## else asks the crew for a decision, never with the same characters twice in a row.

## The first one comes when the crew has found its rhythm (m from the dock).
const FIRST: float = 40.0
## Meters from the beginning of one to the next, per river: what a crew rows in about 45 seconds.
## The first river is gentle, and its first leg begins later.
const STEP: PackedFloat32Array = [112.0, 102.0, 92.0, 92.0, 90.0, 90.0]
const STEP_FIRST_LEG: float = 110.0
const LAST: float = 50.0
const SEARCH: float = 3.0
## Another one comes at the end when this much of a step is left over.
const ROUND_UP: float = 0.62
## Two are never nearer to each other than this (m), pairs that are meant aside.
const LEAST: float = 64.0
## How far a kind is looked for before another one gets the place (m).
const PATIENCE: float = 40.0
## Nothing begins so shortly before a waterfall, and nobody stands in the pool after it.
const BEFORE_FALL: float = 26.0
const AFTER_FALL: float = 10.0
## A jam is a piece of work of its own.
const BEFORE_JAM: float = 52.0
const AFTER_JAM: float = 12.0
## An island is a question of its own, and so is a pier.
const BEFORE_FORK: float = 62.0
const AFTER_FORK: float = 4.0
const BEFORE_PIER: float = 34.0
## Rocks this near to somebody who stands in the river are gone.
const CLEAR: float = 9.0
## Outside of her home the kraken comes on one voyage in so many, from this leg on.
const KRAKEN_VOYAGES: int = 8
const KRAKEN_FROM: int = 8
## The goose joins the troll from this river on, on the last leg.
const PAIR_FROM_RIVER: int = 2
const PAIR_AHEAD: float = 7.0
## A visitor of the open river comes behind this share of the leg, and has the water to himself.
const VISITOR_FROM: float = 0.3
## No jam and no bridge from here to there around him, or nobody would see him (m).
const VISITOR_CLEAR: Vector2 = Vector2(-34.0, 26.0)


## The troubles of a leg as (TroubleDefs.Kind, twist, y, 1 for the second one of a pair), by y.
static func deal(river: River) -> PackedVector4Array:
	var big: int = StageDefs.big_kind(river.stage, river.leg_index)
	if big in StageRules.ALONE:
		return StageRules.deal(river, big)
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
	var y: float = FIRST if stage > 0 else FIRST + 50.0
	var last: float = river.finish_y() - LAST
	while y <= last:
		var is_opener: bool = before == TroubleDefs.Kind.NONE
		var not_them: PackedInt32Array = PackedInt32Array([before])
		if y + step + PATIENCE >= last and after != TroubleDefs.Kind.NONE:
			not_them.append(after)
		if not is_opener:
			kind = _draw(river.river_index, stage, not_them, rng)
		# Whoever opens is known to the leg before this one, so there the search goes on longer.
		var at: float = _place(river, kind, y, last, PATIENCE * (3.0 if is_opener else 1.0))
		if at < 0.0:
			if is_opener:
				not_them = PackedInt32Array([_last_before(river)])
			kind = _boarder(not_them, rng, stage)
			at = _place(river, kind, y, last, PATIENCE)
		if at < 0.0:
			y += PATIENCE
			continue
		found.append(Vector4(float(kind), float(rng.range_int(0, 3)), at, 0.0))
		before = kind
		y = _next(at, last, step)
	if found.is_empty():
		# No leg without anybody: a boarder comes wherever there is no waterfall.
		var middle: float = lerpf(FIRST, last, 0.6)
		found.append(Vector4(float(openers[leg]), 0.0, middle, 0.0))
	_part(river, found, after, stage, rng)
	_meet_the_kraken(river, stage, found)
	_pair(river, found)
	if big == TroubleDefs.Kind.LUNCH:
		found = StageRules.make_room(river, found)
	elif big == TroubleDefs.Kind.BELL or big == TroubleDefs.Kind.CATFISH:
		found.insert(0, Vector4(float(big), 0.0, StageRules.FROM, 0.0))
	elif StageDefs.rule(river.stage) == StageDefs.Rule.PAIRS:
		found = StageRules.pair_up(found)
	else:
		found = StageRules.thin_out(river.stage, river.leg_index, found)
	found = _welcome(river, found)
	for place: Vector4 in found:
		if TroubleDefs.HAS_PLACE[roundi(place.x)] == 1:
			clear(river, place.z)
	return found


## Where the next one begins. What is left of the leg is shared out evenly, so no long stretch
## without anybody is left over at its end.
static func _next(at: float, last: float, step: float) -> float:
	var more: int = floori((last - at) / step + ROUND_UP)
	if more > 0 and (last - at) / float(more) < LEAST:
		more -= 1
	return at + (last - at) / float(more) if more > 0 else INF


## Who the leg before this one ended with. Only asked when the opener finds no place, for the river
## before has to be made for it.
static func _last_before(river: River) -> int:
	if posmod(river.leg_index, RiverDefs.LEGS_PER_RIVER) == 0:
		return TroubleDefs.Kind.NONE
	var before: River = RiverGen.generate(river.river_index, river.leg_index - 1, river.seed_value)
	return roundi(before.troubles[-1].x)


## The last one of a leg is only known when all have their places: if it opens the next leg as
## well, somebody else comes, or nobody.
static func _part(
	river: River, found: PackedVector4Array, after: int, stage: int, rng: SimRng
) -> void:
	if found.size() < 2 or after == TroubleDefs.Kind.NONE:
		return
	var last: Vector4 = found[-1]
	if TroubleDefs.FAMILIES[roundi(last.x)] != TroubleDefs.FAMILIES[after]:
		return
	var not_them: PackedInt32Array = PackedInt32Array([after, roundi(found[-2].x)])
	var kind: int = _draw(river.river_index, stage, not_them, rng)
	var at: float = _place(river, kind, last.z, river.finish_y() - LAST, PATIENCE)
	if at < 0.0:
		kind = _boarder(not_them, rng, stage)
		at = last.z
	if kind == TroubleDefs.Kind.NONE:
		found.remove_at(found.size() - 1)
	else:
		found[-1] = Vector4(float(kind), last.y, at, 0.0)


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
			kind = _draw(river_index, stage, PackedInt32Array([before]), rng)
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
	for fork: RiverFork in river.forks:
		if y > fork.start - BEFORE_FORK and y < fork.end + AFTER_FORK:
			return false
	for pier: Vector4 in river.piers:
		if y > pier.y - BEFORE_PIER and y < pier.y + AFTER_FORK:
			return false
	return true


static func _draw(river_index: int, stage: int, not_them: PackedInt32Array, rng: SimRng) -> int:
	var weights: PackedFloat32Array = PackedFloat32Array()
	for kind: int in TroubleDefs.count():
		var is_out: bool = not TroubleDefs.is_known(kind, stage)
		for other: int in not_them:
			is_out = is_out or TroubleDefs.FAMILIES[kind] == TroubleDefs.FAMILIES[other]
		weights.append(0.0 if is_out else TroubleDefs.weight(kind, river_index))
	for weight: float in weights:
		if weight > 0.0:
			return rng.weighted_index(weights)
	return TroubleDefs.Kind.NONE


## Somebody who needs no place on the river, NONE when both would come twice in a row.
static func _boarder(not_them: PackedInt32Array, rng: SimRng, stage: int) -> int:
	var free: PackedInt32Array = PackedInt32Array()
	for kind: int in [TroubleDefs.Kind.BEAVERS, TroubleDefs.Kind.GOOSE]:
		if not not_them.has(kind) and TroubleDefs.is_known(kind, stage):
			free.append(kind)
	return free[rng.pick_index(free.size())] if not free.is_empty() else TroubleDefs.Kind.NONE


## -1 when there is no room for this one within patience meters.
static func _place(river: River, kind: int, from: float, last: float, patience: float) -> float:
	if kind == TroubleDefs.Kind.NONE:
		return -1.0
	var is_placed: bool = TroubleDefs.HAS_PLACE[kind] == 1
	var y: float = from + (TroubleDefs.AHEAD[kind] * 0.5 if is_placed else 0.0)
	while y <= minf(last, from + patience + TroubleDefs.AHEAD[kind]):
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


## The visitor of a stretch (MixCode.visitor) between the others. Whoever is too near stays at home.
static func _welcome(river: River, found: PackedVector4Array) -> PackedVector4Array:
	if MixCode.visitor(river.stage) < 0:
		return found
	var kind: int = TroubleDefs.Kind.VISITOR
	var last: float = river.finish_y() - LAST
	var at: float = _in_sight(river, river.finish_y() * VISITOR_FROM, last)
	at = _in_sight(river, FIRST, last) if at < 0.0 else at
	at = _squeeze_in(river, last) if at < 0.0 else at
	if at < 0.0:
		return found
	var after: PackedVector4Array = PackedVector4Array()
	var twist: float = float(posmod(river.seed_value, 4))
	for place: Vector4 in found:
		if place.z > at and (after.is_empty() or after[-1].z < at):
			_put(after, Vector4(float(kind), twist, at, 0.0))
		if TroubleDefs.is_big(roundi(place.x)) or absf(place.z - at) > LEAST:
			after.append(place)
	_put(after, Vector4(float(kind), twist, at, 0.0))
	return after


static func _in_sight(river: River, from: float, last: float) -> float:
	var y: float = from
	while y > 0.0 and y < last:
		y = _place(river, TroubleDefs.Kind.VISITOR, y, last, last)
		var is_hidden: bool = false
		for bridge: float in river.bridges:
			is_hidden = is_hidden or bridge > y + VISITOR_CLEAR.x and bridge < y + VISITOR_CLEAR.y
		for deed: Vector3 in river.deeds:
			is_hidden = is_hidden or deed.z > y + VISITOR_CLEAR.x and deed.z < y + VISITOR_CLEAR.y
		if y > 0.0 and not is_hidden:
			return y
		y += SEARCH if y > 0.0 else 0.0
	return -1.0


## A leg without an empty stretch: nobody has to stop for him, so fog and a pier near by will do.
static func _squeeze_in(river: River, last: float) -> float:
	var y: float = FIRST
	while y < last:
		var is_full: bool = river.is_forked(y, 20.0) or river.half_width_at(y) < 4.5
		for deed: Vector3 in river.deeds:
			is_full = is_full or deed.z > y - 14.0 and deed.z < y + 24.0
		for fall: float in river.falls:
			is_full = is_full or fall > y - 12.0 and fall < y + 26.0
		for bridge: float in river.bridges:
			is_full = is_full or absf(bridge - y) < 10.0
		for gate: Vector4 in river.floe_gates:
			is_full = is_full or absf(gate.x - y) < River.FLOE_DRAW + 4.0
		if not is_full:
			return y
		y += SEARCH
	return -1.0


static func _put(found: PackedVector4Array, visitor: Vector4) -> void:
	for place: Vector4 in found:
		if place.x == visitor.x:
			return
	found.append(visitor)


static func clear(river: River, y: float) -> void:
	var kept: PackedVector3Array = PackedVector3Array()
	for rock: Vector3 in river.rocks:
		if absf(rock.y - y) > CLEAR:
			kept.append(rock)
	river.rocks = kept
