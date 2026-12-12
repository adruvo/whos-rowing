class_name RiverDefs
extends RefCounted
## Rivers and their legs. A leg is a list of segment kinds with base lengths in meters;
## RiverGen shuffles the middle part and scales the lengths from the seed.

enum Seg { CALM, ROCKS, RAPIDS, GORGE, BRIDGE, FALLS }

const IDS: PackedStringArray = ["mellow", "gravel", "thunder"]
## Rivers playable in the demo build.
const DEMO_RIVERS: int = 1
## Legs of a voyage in the demo build.
const DEMO_LEGS: int = 2
const SEG_HALF_WIDTH: PackedFloat32Array = [11.0, 11.5, 9.0, 6.2, 9.5, 9.0]
const SEG_CURRENT: PackedFloat32Array = [1.5, 2.0, 3.6, 3.0, 1.9, 2.8]
## Meters of river per rock. 0 means no rocks.
const SEG_ROCK_SPACING: PackedFloat32Array = [0.0, 8.0, 20.0, 0.0, 0.0, 26.0]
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


static func is_in_demo(river: int) -> bool:
	return river < DEMO_RIVERS
