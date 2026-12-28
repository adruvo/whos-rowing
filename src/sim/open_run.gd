class_name OpenRun
extends RefCounted
## A voyage on the open river (docs/open-river.md): stretch after stretch, each harder than the one
## before, until the crew has lost its last boat. A stretch that is lost costs a lifebuoy, and the
## crew stands at a new crossroads as far down the river as before.

const BUOYS: int = 2
const MOST_BUOYS: int = 3
## A boat that was pulled off the ground has so much of its hull.
const RAISED: float = 0.5
const COINS: int = 120
const NO_WEEK: int = -1

var seed_value: int = 0
## The week it belongs to (week_of), NO_WEEK for a river of this evening.
var week: int = NO_WEEK
## The stretch rowed now or next, from 1, and how often it was tried.
var number: int = 1
var tries: int = 0
var buoys: int = BUOYS
## The ways on from here (MixCode), and the one the crew wants.
var ways: PackedInt32Array = PackedInt32Array()
var way: int = 0
## Every stretch of this voyage, and the pairings the captain's crew had met before it.
var rowed: PackedInt32Array = PackedInt32Array()
var seen: PackedInt32Array = PackedInt32Array()
## Stretches since this crew met something new, a pairing with a big one or a visitor.
var dry: int = 0
## The last stretch was lost, or its prize is waiting.
var is_lost: bool = false
## The kit that grew with the last stretch, "" for none. Not saved: only the pay slip tells it.
var kit: String = ""


static func start(new_seed: int, new_week: int, met: PackedInt32Array, waited: int = 0) -> OpenRun:
	var run: OpenRun = OpenRun.new()
	run.week = maxi(new_week, NO_WEEK)
	run.seed_value = new_seed if new_week < 0 else OpenRun.seed_of_week(new_week)
	# The river of the week is the same for everybody, whatever they have met.
	run.seen = met.duplicate() if new_week < 0 else PackedInt32Array()
	run.dry = waited if new_week < 0 else 0
	run.look_ahead()
	return run


## Weeks since the first Monday of 1970, in UTC, so it is the same one everywhere.
static func week_of(unix: int) -> int:
	return maxi(unix / DailyDefs.DAY_SECONDS - 4, 0) / 7


static func seed_of_week(new_week: int) -> int:
	return SimRng.seed_from_string("open week %d" % new_week) & 0x7FFFFFFF


func look_ahead() -> void:
	# What was offered a moment ago is not offered again, taken or not.
	ways = Mixer.ways(seed_value, number, tries, seen, rowed, ways)
	if dry >= VisitorDefs.AFTER:
		ways = Mixer.invite(ways, seen, Mixer.seed_of(seed_value, number, tries))
	way = 0


## Nothing has been rowed yet.
func is_fresh() -> bool:
	return rowed.is_empty()


func code() -> int:
	return ways[clampi(way, 0, ways.size() - 1)]


## How many stretches the crew has behind it.
func behind() -> int:
	return number - 1


func water() -> int:
	return Mixer.seed_of(seed_value, number, tries * Mixer.WAYS + way)


func pick(index: int) -> bool:
	if index < 0 or index >= ways.size():
		return false
	way = index
	return true


## After a stretch. has_met: the crew came as far as the visitor. Returns true when the voyage goes
## on.
func finish(is_won: bool, has_met: bool = true) -> bool:
	var done: int = code()
	rowed.append(done)
	dry += 1
	if not seen.has(MixCode.pairing(done)):
		seen.append(MixCode.pairing(done))
		dry = 0 if MixCode.big(done) != TroubleDefs.Kind.NONE else dry
	var who: int = MixCode.visitor(done)
	if who >= 0 and has_met:
		dry = 0
		if not seen.has(VisitorDefs.MET_FROM + who):
			seen.append(VisitorDefs.MET_FROM + who)
	is_lost = not is_won
	kit = ""
	if is_won:
		number = mini(number + 1, MixCode.MOST)
		tries = 0
		if MixCode.prize(done) == MixCode.Prize.BUOY:
			buoys = mini(buoys + 1, MOST_BUOYS)
	else:
		buoys -= 1
		tries += 1
	look_ahead()
	return buoys > 0


## What the last stretch gave, NONE for one that was lost.
func prize() -> int:
	return MixCode.Prize.NONE if is_lost or rowed.is_empty() else MixCode.prize(rowed[-1])


## What everybody aboard has to know.
func to_state() -> Dictionary:
	return {
		"week": week,
		"number": number,
		"behind": behind(),
		"buoys": buoys,
		"is_lost": is_lost,
		"prize": prize(),
		"kit": kit,
		"ways": Array(ways),
		"met": Array(seen),
		"dry": dry,
	}


func to_dict() -> Dictionary:
	return {
		"seed": seed_value,
		"week": week,
		"number": number,
		"tries": tries,
		"buoys": buoys,
		"ways": Array(ways),
		"way": way,
		"rowed": Array(rowed),
		"seen": Array(seen),
		"dry": dry,
	}


## Null for unusable data.
static func from_dict(data: Dictionary) -> OpenRun:
	var run: OpenRun = OpenRun.new()
	run.ways = codes(data, "ways", Mixer.WAYS)
	if run.ways.size() != Mixer.WAYS:
		return null
	run.seed_value = Loose.number(data, "seed")
	run.week = maxi(Loose.number(data, "week"), NO_WEEK)
	run.number = clampi(Loose.number(data, "number"), 1, MixCode.MOST)
	run.tries = maxi(Loose.number(data, "tries"), 0)
	run.buoys = clampi(Loose.number(data, "buoys"), 1, MOST_BUOYS)
	run.way = clampi(Loose.number(data, "way"), 0, Mixer.WAYS - 1)
	run.rowed = codes(data, "rowed", 200)
	run.seen = pairings_in(data.get("seen"))
	run.dry = maxi(Loose.number(data, "dry"), 0)
	return run


## The stretches of a list that this build can row.
static func codes(data: Dictionary, key: String, most: int) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for one: int in _numbers(data.get(key)):
		if found.size() < most and MixCode.is_mix(one):
			found.append(one)
	return found


## What a crew has met, without what this build does not know.
static func pairings_in(raw: Variant) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for one: int in _numbers(raw):
		if MixCode.is_known(one) and not found.has(one):
			found.append(one)
	return found


static func _numbers(raw: Variant) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	if raw is PackedInt32Array:
		return raw
	if raw is Array:
		var list: Array = raw
		for one: Variant in list:
			if one is int or one is float:
				var number_of: float = one
				found.append(int(number_of))
	return found
