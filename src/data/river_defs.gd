class_name RiverDefs
extends RefCounted
## Rivers and their legs. A leg is a list of segment kinds with base lengths in meters;
## RiverGen shuffles the middle part and scales the lengths from the seed.

## FOG: a bank of fog with gates of stumps that only one rower can see.
## FLOES: slow water with doors of drifting ice that close and open again; the crew waits
## together and goes together. WHIRL: whirlpools that spin the boat and pull it in; one side
## backs while the other pulls to get out. FORK: an island with an arm on each side (RiverFork).
enum Seg { CALM, ROCKS, RAPIDS, GORGE, BRIDGE, FALLS, FOG, FLOES, WHIRL, FORK }

const IDS: PackedStringArray = ["mellow", "murmur", "gravel", "thunder", "floes", "whirls"]
const LEGS_PER_RIVER: int = 4
## Rivers playable in the demo build.
const DEMO_RIVERS: int = 1
## Legs of a voyage in the demo build.
const DEMO_LEGS: int = 2
const SEG_HALF_WIDTH: PackedFloat32Array = [11.0, 11.5, 9.0, 6.2, 9.5, 9.0, 10.5, 9.5, 12.5, 18.0]
const SEG_CURRENT: PackedFloat32Array = [1.5, 2.0, 3.6, 3.0, 1.9, 2.8, 1.7, 1.0, 1.7, 1.5]
## Meters of river per rock. 0 means no rocks.
const SEG_ROCK_SPACING: PackedFloat32Array = [0.0, 8.0, 20.0, 0.0, 0.0, 26.0, 0.0, 0.0, 0.0, 0.0]
## The stretches between what makes a leg are drawn for every voyage: how likely open water, rocks,
## rapids and narrows are, a row per river.
const PLAIN: Array[Array] = [
	[0.3, 1.4, 1.2, 0.8],
	[0.4, 1.2, 1.0, 0.5],
	[0.4, 1.6, 0.9, 0.9],
	[0.1, 1.1, 1.5, 0.9],
	[0.4, 1.3, 1.2, 0.5],
	[0.3, 1.2, 1.3, 1.0],
]
## Where the crew hands parcels to people on piers, all through a leg (Mail).
const MAIL_RIVER: String = "gravel"
## Where every leg forks, the later ones twice.
const FORK_RIVER: String = "thunder"
const LEGS: Array[Array] = [
	[
		[Seg.CALM, 70, Seg.ROCKS, 90, Seg.CALM, 50, Seg.RAPIDS, 80, Seg.CALM, 50],
		[Seg.CALM, 50, Seg.ROCKS, 110, Seg.BRIDGE, 60, Seg.RAPIDS, 110, Seg.CALM, 50],
		[Seg.CALM, 50, Seg.RAPIDS, 90, Seg.GORGE, 90, Seg.ROCKS, 120, Seg.FALLS, 70, Seg.CALM, 50],
		[
			Seg.CALM,
			50,
			Seg.ROCKS,
			120,
			Seg.BRIDGE,
			60,
			Seg.GORGE,
			100,
			Seg.RAPIDS,
			120,
			Seg.FALLS,
			70,
			Seg.CALM,
			50
		],
	],
	[
		[Seg.CALM, 60, Seg.ROCKS, 70, Seg.FOG, 110, Seg.CALM, 40, Seg.FOG, 90, Seg.CALM, 50],
		[Seg.CALM, 50, Seg.FOG, 110, Seg.RAPIDS, 80, Seg.BRIDGE, 50, Seg.FOG, 100, Seg.CALM, 50],
		[Seg.CALM, 50, Seg.FOG, 120, Seg.ROCKS, 100, Seg.FOG, 110, Seg.FALLS, 70, Seg.CALM, 50],
		[
			Seg.CALM,
			50,
			Seg.FOG,
			120,
			Seg.RAPIDS,
			90,
			Seg.FOG,
			120,
			Seg.BRIDGE,
			50,
			Seg.FOG,
			110,
			Seg.CALM,
			50
		],
	],
	[
		[Seg.CALM, 50, Seg.ROCKS, 130, Seg.GORGE, 90, Seg.RAPIDS, 100, Seg.CALM, 50],
		[
			Seg.CALM,
			50,
			Seg.GORGE,
			110,
			Seg.ROCKS,
			130,
			Seg.BRIDGE,
			60,
			Seg.RAPIDS,
			110,
			Seg.CALM,
			50
		],
		[Seg.CALM, 40, Seg.ROCKS, 140, Seg.FALLS, 70, Seg.GORGE, 120, Seg.ROCKS, 110, Seg.CALM, 50],
		[
			Seg.CALM,
			40,
			Seg.GORGE,
			120,
			Seg.ROCKS,
			150,
			Seg.BRIDGE,
			60,
			Seg.RAPIDS,
			140,
			Seg.FALLS,
			70,
			Seg.CALM,
			50
		],
	],
	[
		[Seg.CALM, 50, Seg.RAPIDS, 120, Seg.FALLS, 70, Seg.ROCKS, 110, Seg.CALM, 50],
		[Seg.CALM, 40, Seg.FALLS, 70, Seg.RAPIDS, 130, Seg.BRIDGE, 60, Seg.FALLS, 70, Seg.CALM, 50],
		[Seg.CALM, 40, Seg.ROCKS, 130, Seg.FALLS, 70, Seg.GORGE, 110, Seg.FALLS, 70, Seg.CALM, 50],
		[
			Seg.CALM,
			40,
			Seg.RAPIDS,
			140,
			Seg.FALLS,
			70,
			Seg.ROCKS,
			140,
			Seg.BRIDGE,
			60,
			Seg.GORGE,
			110,
			Seg.FALLS,
			70,
			Seg.CALM,
			50
		],
	],
	[
		[Seg.CALM, 60, Seg.FLOES, 100, Seg.CALM, 40, Seg.ROCKS, 80, Seg.CALM, 50],
		[Seg.CALM, 40, Seg.FLOES, 90, Seg.BRIDGE, 50, Seg.FLOES, 80, Seg.CALM, 40],
		[Seg.CALM, 40, Seg.FLOES, 90, Seg.RAPIDS, 80, Seg.FLOES, 80, Seg.FALLS, 60, Seg.CALM, 40],
		[Seg.CALM, 30, Seg.FLOES, 90, Seg.ROCKS, 60, Seg.FLOES, 80, Seg.FALLS, 60, Seg.CALM, 30],
	],
	[
		[Seg.CALM, 60, Seg.WHIRL, 100, Seg.CALM, 40, Seg.ROCKS, 90, Seg.CALM, 50],
		[Seg.CALM, 50, Seg.WHIRL, 110, Seg.RAPIDS, 90, Seg.WHIRL, 100, Seg.CALM, 50],
		[
			Seg.CALM,
			40,
			Seg.WHIRL,
			120,
			Seg.GORGE,
			100,
			Seg.BRIDGE,
			50,
			Seg.WHIRL,
			110,
			Seg.CALM,
			50
		],
		# The last leg asks for everything once. Longer whirlpools and rapids sank one clumsy
		# crew in eight on wild (docs/plan.md, 0.9.6).
		[
			Seg.CALM,
			40,
			Seg.WHIRL,
			110,
			Seg.FALLS,
			70,
			Seg.FLOES,
			90,
			Seg.WHIRL,
			100,
			Seg.RAPIDS,
			70,
			Seg.CALM,
			50
		],
	],
]


static func count() -> int:
	return IDS.size()


static func name_key(river: int) -> String:
	return "RIVER_" + IDS[clampi(river, 0, IDS.size() - 1)].to_upper()


static func leg_count(river: int) -> int:
	return LEGS[clampi(river, 0, IDS.size() - 1)].size()


## Segment kinds and base lengths of one leg as a flat [kind, meters, kind, meters...] list.
static func leg_plan(river: int, leg: int) -> PackedInt32Array:
	var legs: Array = LEGS[clampi(river, 0, IDS.size() - 1)]
	var raw: Array = legs[clampi(leg, 0, legs.size() - 1)]
	var plan: PackedInt32Array = PackedInt32Array()
	for value: int in raw:
		plan.append(value)
	return plan


## Crates waiting at the dock of a leg.
static func crate_count(leg: int, players: int) -> int:
	return clampi(5 + leg * 2 + maxi(players - 1, 0), 4, 12)


## How often a leg forks. The first leg of a voyage does not: one thing after the other.
static func fork_count(river: int, leg: int) -> int:
	if river == index_of(FORK_RIVER):
		return 1 if leg == 0 else 2
	return 1 if leg > 0 else 0


static func index_of(id: String) -> int:
	return IDS.find(id)


## River index of a saved voyage, -1 when this build does not know the river.
static func saved_in(voyage: Dictionary) -> int:
	var raw: Variant = voyage.get("river", "")
	return index_of(str(raw)) if raw is String else -1


## Frost in the air: whoever sits still shivers.
static func is_frosty(river: int) -> bool:
	return river == index_of("floes")


## True when a leg has a segment of this kind.
static func has_segment(river: int, leg: int, kind: Seg) -> bool:
	var plan: PackedInt32Array = leg_plan(river, leg)
	for index: int in range(0, plan.size(), 2):
		if plan[index] == kind:
			return true
	return false


static func is_in_demo(river: int) -> bool:
	return river < DEMO_RIVERS


## Rivers a player may pick: one more for every won voyage, in the demo only its own.
static func unlocked(voyages_won: int, full_game: bool) -> PackedInt32Array:
	var rivers: PackedInt32Array = PackedInt32Array()
	for river: int in count():
		if (full_game or is_in_demo(river)) and voyages_won >= river:
			rivers.append(river)
	return rivers
