class_name StageDefs
extends RefCounted
## The stages of the river season (docs/season.md), from the harbour to the sea. Parallel tables,
## index = stage. A stage is two legs of a river for one client, with a rule that changes what the
## crew does, a wish (ContractDefs) and a folly (Folly). Every third one ends a chapter with a big
## one: a trouble of its own (TroubleDefs) on the second leg. NONE is a voyage without the map.

enum Rule { NONE, FRAGILE, WEDDING, POST, ANIMALS, REGATTA, MELTS, NIGHT, BELL, HUSH, PAIRS, LUNCH }

const NONE: int = -1
const LEGS: int = 2
const PER_CHAPTER: int = 3
## The bits of the seals.
const ARRIVED: int = 1
const WISH: int = 2
const FOLLY: int = 4
const SEALS: int = 3

const IDS: PackedStringArray = [
	"parcels",
	"grandma",
	"wedding",
	"post",
	"vet",
	"regatta",
	"king",
	"night",
	"bell",
	"hush",
	"pairs",
	"lunch",
]
const RIVERS: PackedStringArray = [
	"mellow",
	"murmur",
	"murmur",
	"gravel",
	"thunder",
	"thunder",
	"floes",
	"floes",
	"floes",
	"whirls",
	"whirls",
	"whirls",
]
## The first of its two legs on that river.
const FROM_LEG: PackedByteArray = [0, 0, 2, 0, 0, 2, 0, 1, 2, 0, 1, 2]
const WISHES: PackedStringArray = [
	"dry",
	"fragile",
	"rhythm",
	"fish_out",
	"zoo",
	"long_streak",
	"icebox",
	"lookout",
	"full_load",
	"henhouse",
	"anvils",
	"bakery",
]
const FOLLIES: PackedStringArray = [
	"pirouette",
	"polar_dip",
	"concert",
	"stern_first",
	"scenic",
	"swimmer",
	"ducks",
	"all_up",
	"pinball",
	"crabs",
	"tower",
	"wet_feet",
]
## A kit the client lends, "" for none: it is packed, and the crew picks the other one.
const LENT: PackedStringArray = ["", "", "", "", "circus", "", "", "", "", "", "", ""]
## What is on the dock, CrateDefs ids with a space between them. "": the usual mix of the river.
const CARGO: PackedStringArray = [
	"",
	"china pickles soup egg",
	"",
	"",
	"goat parrot hens fish",
	"",
	"ice ice fish",
	"",
	"",
	"egg hens honey soup",
	"",
	"",
]
const BIG: Dictionary[int, int] = {
	Rule.WEDDING: TroubleDefs.Kind.WEDDING,
	Rule.REGATTA: TroubleDefs.Kind.REGATTA,
	Rule.BELL: TroubleDefs.Kind.BELL,
	Rule.LUNCH: TroubleDefs.Kind.LUNCH,
}
## The first stages teach one thing each (row, hold on to the crates, pump) and count no crates: one
## that arrives is enough. From this stage on half of them have to.
const COUNTED_FROM: int = 3
const CREW: int = 4
## A bet is about who is first: so much of the usual share has to arrive there.
const BET: float = 0.7
## Crates white water takes at most on a leg of those.
const EASY_SPILLS: int = 2
## What a captain picks instead of a stage: the open river of this evening, and the one of the week.
const OPEN: int = 1000
const OPEN_WEEK: int = 1001
## The open river is there once a crew has met this stage, the first with a big one.
const OPEN_FROM: int = 2
## Stages of the demo: the first one.
const IN_DEMO: int = 1


static func count() -> int:
	return IDS.size()


static func is_stage(stage: int) -> bool:
	return stage >= 0 and stage < IDS.size()


## The stage of an id, NONE for one this build does not know.
static func index_of(id: String) -> int:
	return IDS.find(id)


static func river(stage: int) -> int:
	if MixCode.is_mix(stage):
		return MixCode.river(stage)
	return RiverDefs.index_of(RIVERS[clampi(stage, 0, IDS.size() - 1)])


## The legs of its river a stage begins and ends with.
static func first_leg(stage: int) -> int:
	return FROM_LEG[stage] if is_stage(stage) else 0


static func last_leg(stage: int) -> int:
	return first_leg(stage) + LEGS - 1


## A stage of the map or a stretch of the open river (MixCode): somebody has a rule here.
static func has_rule(stage: int) -> bool:
	return is_stage(stage) or MixCode.is_mix(stage)


static func rule(stage: int) -> Rule:
	if MixCode.is_mix(stage):
		return MixCode.rule(stage) as Rule
	return (stage + Rule.NONE) as Rule if is_stage(stage) else Rule.NONE


static func wish(stage: int) -> String:
	return WISHES[stage] if is_stage(stage) else ""


static func folly(stage: int) -> String:
	return FOLLIES[stage] if is_stage(stage) else ""


static func chapter(stage: int) -> int:
	return clampi(stage, 0, IDS.size() - 1) / PER_CHAPTER


## The big one that ends the chapter of a stage.
static func big_of(stage: int) -> int:
	return chapter(stage) * PER_CHAPTER + PER_CHAPTER - 1


static func is_big(stage: int) -> bool:
	return is_stage(stage) and stage == big_of(stage)


## The trouble that is the big one of a leg of the river, NONE for all other legs.
static func big_kind(stage: int, river_leg: int) -> int:
	if MixCode.is_mix(stage):
		return MixCode.big(stage)
	if not is_big(stage) or river_leg != last_leg(stage):
		return TroubleDefs.Kind.NONE
	return BIG[rule(stage)]


## The two kits of a voyage on this stage: what the client lends, then what the crew packed.
static func kits(stage: int, packed: PackedStringArray) -> PackedStringArray:
	var pair: PackedStringArray = KitDefs.pair(packed)
	if not is_stage(stage) or LENT[stage].is_empty() or pair.has(LENT[stage]):
		return pair
	return KitDefs.pair(PackedStringArray([LENT[stage], pair[0]]))


## Crate weights of the dock, or empty for the river's own mix.
static func weights(stage: int) -> PackedFloat32Array:
	var result: PackedFloat32Array = PackedFloat32Array()
	# A rule brings its cargo along, wherever it is rowed: a stage has the number of its rule.
	var home: int = rule(stage)
	if not has_rule(stage) or CARGO[home].is_empty():
		return result
	result.resize(CrateDefs.count())
	for id: String in CARGO[home].split(" "):
		result[CrateDefs.index_of(id)] += 1.0
	return result


static func is_open_water(picked: int) -> bool:
	return picked == OPEN or picked == OPEN_WEEK


static func is_easy(stage: int) -> bool:
	return is_stage(stage) and stage < COUNTED_FROM


## Crates that have to arrive, of so many on the dock. A voyage without the map needs one.
static func needed(stage: int, crates: int, players: int = CREW) -> int:
	if stage < COUNTED_FROM:
		return 1
	var share: float = 0.25 if players == 1 else 0.5
	share *= BET if stage == Rule.REGATTA else 1.0
	if MixCode.is_mix(stage):
		# Two people cannot hold as much as four, and nobody waits for them on a map here.
		share *= Mixer.share(MixCode.number(stage)) * (1.6 if players == 2 else 2.0)
	return ceili(float(crates) * share - 0.001)


## What a number of the season is for a crew of so many: tables[0] for somebody alone.
static func for_crew(table: PackedFloat32Array, players: int) -> float:
	return table[clampi(players, 1, table.size()) - 1]


static func name_key(stage: int) -> String:
	return "STAGE_" + IDS[clampi(stage, 0, IDS.size() - 1)].to_upper()


static func client_key(stage: int) -> String:
	return name_key(stage) + "_CLIENT"


static func rule_key(stage: int) -> String:
	if MixCode.is_mix(stage):
		return name_key(MixCode.rule(stage)) + "_RULE"
	return name_key(stage) + "_RULE"
