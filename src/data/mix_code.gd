class_name MixCode
extends RefCounted
## One stretch of the open river (docs/open-river.md) as a single number: which leg of which
## river, the
## rule of a client on it, the big one, the pair of guests, what it pays, and the how manieth it is.
## It stands where a stage of the season stands (River.stage, the "stage" of a voyage), so every
## machine makes the same stretch from it.

## What a stretch gives beside its pay: nothing, more coins, a step of a kit, a mended hull, and
## a lifebuoy, which is one more boat to lose.
enum Prize { NONE, COINS, KIT, HULL, BUOY }

const FLAG: int = 1 << 26
const MOST: int = 63
## Above the flag: the visitor of the stretch (VisitorDefs), 0 for none.
const VISITOR_AT: int = 27
const WHOLE: int = 1 << 31
## The clients' rules that go on any river, by StageDefs.Rule.
const RULES: PackedByteArray = [
	StageDefs.Rule.FRAGILE,
	StageDefs.Rule.POST,
	StageDefs.Rule.ANIMALS,
	StageDefs.Rule.MELTS,
	StageDefs.Rule.NIGHT,
	StageDefs.Rule.HUSH,
	StageDefs.Rule.PAIRS,
]
const BIGS: PackedByteArray = [
	TroubleDefs.Kind.WEDDING,
	TroubleDefs.Kind.REGATTA,
	TroubleDefs.Kind.BELL,
	TroubleDefs.Kind.LUNCH,
	TroubleDefs.Kind.CUSTOMS,
	TroubleDefs.Kind.CATFISH,
]


static func make(place: Vector2i, rule: int, big: int, pair: int, prize: int, number: int) -> int:
	var code: int = FLAG | rule & 15 | (big & 15) << 4 | (pair + 1 & 15) << 8
	code |= clampi(number, 1, MOST) << 12 | (prize & 7) << 18
	return code | (place.x & 7) << 21 | (place.y & 3) << 24


## True for a number this build can row.
static func is_mix(code: int) -> bool:
	if code & FLAG == 0 or code >= WHOLE or code < 0 or visitor(code) >= VisitorDefs.count():
		return false
	var is_whole: bool = river(code) < RiverDefs.count() and prize(code) < Prize.size()
	is_whole = is_whole and RULES.has(rule(code)) and pair_index(code) < DailyDefs.PAIRS.size()
	return is_whole and (big(code) == TroubleDefs.Kind.NONE or BIGS.has(big(code)))


static func rule(code: int) -> int:
	return code & 15


static func big(code: int) -> int:
	return code >> 4 & 15


## DailyDefs.PAIRS, -1 for whoever the river brings.
static func pair_index(code: int) -> int:
	return (code >> 8 & 15) - 1


static func number(code: int) -> int:
	return code >> 12 & MOST


static func prize(code: int) -> int:
	return code >> 18 & 7


static func river(code: int) -> int:
	return code >> 21 & 7


static func leg(code: int) -> int:
	return code >> 24 & 3


## Who floats by there (VisitorDefs), -1 for nobody and on every stage of the map.
static func visitor(code: int) -> int:
	return (code >> VISITOR_AT & 15) - 1 if code & FLAG != 0 and code > 0 else -1


## The same stretch with somebody on it, who needs the room of the two guests.
static func with_visitor(code: int, who: int) -> int:
	return code & (1 << VISITOR_AT) - 1 & ~(15 << 8) | who + 1 << VISITOR_AT


## The rule and the big one together: what makes one stretch another evening than the next.
static func pairing(code: int) -> int:
	return code & 255


## What a crew can have met: the pairings and the visitors, by their numbers in the save file.
static func is_known(one: int) -> bool:
	var who: int = one - VisitorDefs.MET_FROM
	return who >= 0 and who < VisitorDefs.count() or pairings().has(one)


## Whether two of them can be on one leg: a song and a freight that sleeps, a door where no ice is,
## and guests in pairs where a big one lets nobody else come.
static func fits(place: Vector2i, new_rule: int, new_big: int) -> bool:
	var is_alone: bool = new_big in StageRules.ALONE
	if new_rule == StageDefs.Rule.POST and RiverDefs.IDS[place.x] != RiverDefs.MAIL_RIVER:
		return false
	if new_rule == StageDefs.Rule.PAIRS and is_alone:
		return false
	if new_rule == StageDefs.Rule.HUSH and new_big == TroubleDefs.Kind.WEDDING:
		return false
	var is_ice: bool = RiverDefs.leg_plan(place.x, place.y).has(RiverDefs.Seg.FLOES)
	if new_big == TroubleDefs.Kind.BELL:
		return is_ice
	# Nobody races or drags a boat through a door of ice.
	return not is_ice or new_big not in [TroubleDefs.Kind.REGATTA, TroubleDefs.Kind.CATFISH]


## Every rule with every big one it can meet, and without one: how many different evenings there
## are.
static func pairings() -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for one: int in RULES:
		found.append(one)
		for other: int in BIGS:
			for spot: int in RiverDefs.count() * RiverDefs.LEGS_PER_RIVER:
				var place: Vector2i = Vector2i(
					spot / RiverDefs.LEGS_PER_RIVER, spot % RiverDefs.LEGS_PER_RIVER
				)
				if fits(place, one, other):
					found.append(one | other << 4)
					break
	return found
