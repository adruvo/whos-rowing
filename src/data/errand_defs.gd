class_name ErrandDefs
extends RefCounted
## The secret errands of a leg (docs/whose-fault.md). Parallel tables, index = errand. What counts
## as done is in ErrandSim. New ones go to the end: the number travels in packets.

enum Errand {
	LAST_SEAT,
	HAT,
	EAR,
	HEAD,
	NICE,
	STARE,
	CHORUS,
	CASTAWAY,
	WRONG_WAY,
	STANDSTILL,
	OVERBOARD,
	PET_SWIM,
	FISHER,
	CUDDLE,
	BATH,
	UNDER_BRIDGE,
	FIGUREHEAD,
	ON_FOOT,
	NAP,
	BACKWARDS,
	BUCKET,
	BRIBE,
	SOLO,
	BITTEN,
	PASS,
	SIGNPOST,
}

## What an errand is about. Two holders of one leg get different kinds.
enum Kind { FRIEND, CARGO, WATER, VOICE, OAR }

const IDS: PackedStringArray = [
	"last_seat",
	"hat",
	"ear",
	"head",
	"nice",
	"stare",
	"chorus",
	"castaway",
	"wrong_way",
	"standstill",
	"overboard",
	"pet_swim",
	"fisher",
	"cuddle",
	"bath",
	"under_bridge",
	"figurehead",
	"on_foot",
	"nap",
	"backwards",
	"bucket",
	"bribe",
	"solo",
	"bitten",
	"pass",
	"signpost",
]
const KINDS: PackedByteArray = [
	Kind.FRIEND,
	Kind.FRIEND,
	Kind.VOICE,
	Kind.CARGO,
	Kind.VOICE,
	Kind.FRIEND,
	Kind.VOICE,
	Kind.WATER,
	Kind.VOICE,
	Kind.VOICE,
	Kind.CARGO,
	Kind.CARGO,
	Kind.CARGO,
	Kind.CARGO,
	Kind.WATER,
	Kind.WATER,
	Kind.FRIEND,
	Kind.OAR,
	Kind.OAR,
	Kind.OAR,
	Kind.WATER,
	Kind.CARGO,
	Kind.VOICE,
	Kind.FRIEND,
	Kind.CARGO,
	Kind.VOICE,
]
## The smallest crew (people) it works in.
const CREW: PackedByteArray = [
	2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 3, 3, 1, 1, 2, 1, 2, 2
]
## How much of it there is to do: times, or seconds.
const GOALS: PackedByteArray = [
	1, 1, 1, 1, 1, 6, 3, 8, 1, 3, 1, 1, 1, 8, 1, 1, 8, 1, 8, 4, 5, 1, 1, 1, 1, 1
]
## For the first errands of a voyage: nobody gets wet and nothing is lost.
const EASY: PackedByteArray = [
	1, 1, 1, 0, 1, 1, 0, 0, 1, 1, 0, 0, 0, 1, 0, 0, 1, 1, 0, 1, 1, 0, 1, 1, 1, 0
]
## The bundle a letter comes in (Harbour.GIFTS): among friends, about trouble, wet ones, and those
## the river has a place for.
const PACKS: PackedByteArray = [
	0, 0, 0, 0, 0, 0, 1, 2, 0, 0, 2, 2, 2, 0, 2, 3, 3, 0, 0, 0, 2, 1, 1, 1, 3, 3
]
## Crates that must stand on the dock before one of them may go overboard.
const SPARE_CRATES: int = 3
## Those that cost the crew a crate come half as often.
const COSTLY: PackedByteArray = [Errand.OVERBOARD, Errand.PET_SWIM, Errand.FISHER, Errand.BRIBE]


static func count() -> int:
	return IDS.size()


static func is_valid(errand: int) -> bool:
	return errand >= 0 and errand < IDS.size()


static func kind(errand: int) -> Kind:
	return KINDS[errand] as Kind


## The wish in the letter.
static func text_key(errand: int) -> String:
	return "ERRAND_" + IDS[errand].to_upper()


## True for goals in seconds.
static func is_timed(errand: int) -> bool:
	return (
		errand
		in [
			Errand.STARE,
			Errand.CASTAWAY,
			Errand.CUDDLE,
			Errand.FIGUREHEAD,
			Errand.NAP,
			Errand.STANDSTILL
		]
	)


static func is_animal(crate_type: int) -> bool:
	return (
		CrateDefs.nature(crate_type)
		in [CrateDefs.Nature.HOPS, CrateDefs.Nature.MIMIC, CrateDefs.Nature.FLUTTERS]
	)
