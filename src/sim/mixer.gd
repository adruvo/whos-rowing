class_name Mixer
extends RefCounted
## Mixes the stretches of the open river (docs/open-river.md) out of what the game has. After every
## stretch there are two ways on. On most of them one is quiet and the other has a big one and a
## prize; every third stretch has a big one on both. What this crew has not met yet waits at these
## gates and is not handed out before, so there is something new on the tenth evening as well.

const WAYS: int = 2
## Every so many stretches nobody gets around a big one.
const GATE: int = 3
## From this stretch on the river has a big one at all.
const BIG_FROM: int = 2
## A lifebuoy is drawn on every so many stretches.
const BUOY_EVERY: int = 4
## The first stretch that is high water, and how many stretches one step of it lasts.
const TIDE_FROM: int = 2
## Crates that have to arrive: half of them, and so much more on every stretch from there on.
const NEEDS: float = 0.5
const NEEDS_FROM: int = 2
const NEEDS_MORE: float = 0.08
const NEEDS_MOST: float = 0.95
## How often a gate behind the first has something new on its quiet way as well.
const BOTH_NEW: float = 0.55
## What it costs to offer again what hung at the last crossroads, or hangs on the other post here:
## the same river or the same two guests. The same big one costs less than something new is worth.
const AGAIN: int = 20
const BIG_AGAIN: int = 5
const TRIES: int = 200


## The seed of the water of a stretch.
static func seed_of(run_seed: int, number: int, tries: int) -> int:
	return SimRng.seed_from_string("open/%d/%d/%d" % [run_seed, number, tries]) & 0x7FFFFFFF


## How high the water is (DifficultyDefs).
static func level(number: int) -> int:
	var step: int = clampi(number - TIDE_FROM + 1, 0, DifficultyDefs.count() - 1)
	return DifficultyDefs.clamp_level(DifficultyDefs.Level.NORMAL + step + (1 if step > 0 else 0))


## Share of the crates that has to arrive.
static func share(number: int) -> float:
	return minf(NEEDS + NEEDS_MORE * float(maxi(number - NEEDS_FROM, 0)), NEEDS_MOST)


## The ways on (MixCode). seen: the pairings this crew has met (MixCode.pairing), rowed: the
## stretches of this voyage, the last one at the end, last: the ways of the crossroads before.
static func ways(
	run_seed: int,
	number: int,
	tries: int,
	seen: PackedInt32Array,
	rowed: PackedInt32Array,
	last: PackedInt32Array = PackedInt32Array()
) -> PackedInt32Array:
	var rng: SimRng = SimRng.new(seed_of(run_seed, number, tries) + 1)
	var found: PackedInt32Array = PackedInt32Array()
	var is_gate: bool = number % GATE == 0
	for way: int in WAYS:
		var has_big: bool = is_gate or way == 1 and number >= BIG_FROM
		var not_this: PackedInt32Array = found + rowed.slice(-3)
		var wants_new: bool = way == 1 or number == GATE or rng.chance(BOTH_NEW)
		var fresh: PackedInt32Array = found + last
		found.append(_draw(rng, number, has_big, seen, is_gate and wants_new, [not_this, fresh]))
	return found


## The ways with somebody on them this crew has not met, where there is room; when all are old
## friends one of them comes again.
static func invite(
	given: PackedInt32Array, seen: PackedInt32Array, seed_value: int
) -> PackedInt32Array:
	var rng: SimRng = SimRng.new(seed_value + 2)
	var found: PackedInt32Array = PackedInt32Array()
	for code: int in given:
		var fresh: PackedInt32Array = PackedInt32Array()
		var old: PackedInt32Array = PackedInt32Array()
		for who: int in VisitorDefs.count():
			if not VisitorDefs.fits(who, MixCode.rule(code), MixCode.big(code)):
				continue
			if seen.has(VisitorDefs.MET_FROM + who):
				old.append(who)
			else:
				fresh.append(who)
		var some: PackedInt32Array = fresh if not fresh.is_empty() else old
		if some.is_empty():
			found.append(code)
		else:
			found.append(MixCode.with_visitor(code, some[rng.pick_index(some.size())]))
	return found


static func _draw(
	rng: SimRng,
	number: int,
	has_big: bool,
	seen: PackedInt32Array,
	wants_new: bool,
	near: Array[PackedInt32Array]
) -> int:
	var not_this: PackedInt32Array = near[0]
	var best: int = 0
	var least: int = 1000
	for attempt: int in TRIES:
		var place: Vector2i = Vector2i(
			rng.pick_index(RiverDefs.count()), rng.pick_index(RiverDefs.LEGS_PER_RIVER)
		)
		var rule: int = MixCode.RULES[rng.pick_index(MixCode.RULES.size())]
		var big: int = TroubleDefs.Kind.NONE
		if rule == StageDefs.Rule.POST:
			place.x = RiverDefs.index_of(RiverDefs.MAIL_RIVER)
		if has_big:
			big = MixCode.BIGS[rng.pick_index(MixCode.BIGS.size())]
		if not not_this.is_empty() and place.y == MixCode.leg(not_this[-1]):
			# Never the same leg twice in a row: pictures of it are told apart by its number.
			continue
		if not MixCode.fits(place, rule, big):
			continue
		var pair: int = -1
		# Where a big one lets nobody else come, nobody is promised.
		var has_guests: bool = rule != StageDefs.Rule.PAIRS and big not in StageRules.ALONE
		if has_guests and rng.chance(0.5):
			pair = rng.pick_index(DailyDefs.PAIRS.size())
		var code: int = MixCode.make(place, rule, big, pair, _prize(rng, number, has_big), number)
		var cost: int = _likeness(code, not_this) + _again(code, near[1])
		cost += 8 if has_big and seen.has(MixCode.pairing(code)) == wants_new else 0
		if cost < least:
			least = cost
			best = code
		if cost == 0:
			break
	return best


static func _prize(rng: SimRng, number: int, has_big: bool) -> int:
	if not has_big:
		return MixCode.Prize.HULL if rng.chance(0.3) else MixCode.Prize.NONE
	if number % BUOY_EVERY == 0:
		return MixCode.Prize.BUOY
	return MixCode.Prize.COINS if rng.chance(0.5) else MixCode.Prize.KIT


## How much one is like those: the same big one, rule or river twice in a row is dull.
static func _likeness(code: int, others: PackedInt32Array) -> int:
	var like: int = 0
	for other: int in others:
		var big: int = MixCode.big(code)
		like += 6 if big != TroubleDefs.Kind.NONE and big == MixCode.big(other) else 0
		like += 3 if MixCode.rule(code) == MixCode.rule(other) else 0
		like += 2 if MixCode.river(code) == MixCode.river(other) else 0
	return like


static func _again(code: int, others: PackedInt32Array) -> int:
	var cost: int = 0
	for other: int in others:
		var big: int = MixCode.big(code)
		var pair: int = MixCode.pair_index(code)
		cost += AGAIN if MixCode.river(code) == MixCode.river(other) else 0
		cost += AGAIN if pair >= 0 and pair == MixCode.pair_index(other) else 0
		cost += BIG_AGAIN if big != TroubleDefs.Kind.NONE and big == MixCode.big(other) else 0
	return cost
