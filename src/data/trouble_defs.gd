class_name TroubleDefs
extends RefCounted
## Who makes trouble on the rivers (docs/trouble.md). Parallel tables, index = kind. A new trouble
## is a row here, a rule file (Trouble), a view file (TroubleActor) and its words. New ones go to
## the end: the number travels in packets. Kind 0 is nobody.

enum Kind {
	NONE,
	BEAVERS,
	GOOSE,
	TROLL,
	HADDOCK,
	NET,
	KRAKEN,
	WEDDING,
	REGATTA,
	BELL,
	LUNCH,
	CUSTOMS,
	CATFISH,
	VISITOR
}

const IDS: PackedStringArray = [
	"none",
	"beavers",
	"goose",
	"troll",
	"haddock",
	"net",
	"kraken",
	"wedding",
	"regatta",
	"bell",
	"lunch",
	"customs",
	"catfish",
	"visitor",
]
## The same people: never one after the other.
const FAMILIES: PackedByteArray = [0, 1, 2, 3, 4, 4, 5, 6, 7, 8, 9, 10, 11, 12]
## First leg (four per river, counted over all rivers) on which they show up, and there they open.
## The big ones of the season (StageDefs) never come by themselves, and a visitor of the open river
## (VisitorDefs) stands in its MixCode.
const FROM_LEG: PackedByteArray = [255, 0, 0, 1, 3, 5, 23, 255, 255, 255, 255, 255, 255, 255]
## Seconds a crew has before it is over without them.
const SECONDS: PackedFloat32Array = [
	0.0, 16.0, 26.0, 30.0, 6.5, 24.0, 20.0, 45.0, 9.0, 42.0, 8.0, 60.0, 60.0, 14.0
]
## How far ahead of the boat (m) it begins: those with a place of their own are seen from afar.
const AHEAD: PackedFloat32Array = [
	0.0, 0.0, 0.0, 46.0, 0.0, 40.0, 0.0, 0.0, 0.0, 0.0, 46.0, 0.0, 0.0, 40.0
]
## True for those who stand in the river and need open water around them.
const HAS_PLACE: PackedByteArray = [0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1]
## How likely each one is, a row of kinds per river.
const WEIGHTS: Array[Array] = [
	[0.0, 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	[0.0, 0.7, 1.0, 0.6, 0.8, 1.3, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	[0.0, 1.0, 0.8, 1.3, 1.0, 0.7, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	[0.0, 0.8, 1.0, 0.7, 1.4, 0.8, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	[0.0, 1.2, 1.2, 0.8, 0.7, 0.8, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	[0.0, 0.9, 1.0, 1.0, 1.1, 0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
]
## How much longer everything takes the first time, and for somebody alone.
const FIRST_TIME: float = 1.35
const LONE: float = 1.3
## In the cold everybody is stiff: how much longer beavers stay frozen there.
const COLD: float = 1.6


static func count() -> int:
	return IDS.size()


static func clamp_kind(kind: int) -> int:
	return kind if kind > 0 and kind < IDS.size() else Kind.NONE


## One that ends a chapter of the season.
static func is_big(kind: int) -> bool:
	return kind >= Kind.WEDDING and kind <= Kind.CATFISH


static func name_key(kind: int) -> String:
	return "TROUBLE_" + IDS[clamp_kind(kind)].to_upper()


## The number of a leg over all rivers.
static func stage(river: int, leg: int) -> int:
	return river * RiverDefs.LEGS_PER_RIVER + leg


static func weight(kind: int, river: int) -> float:
	var row: Array = WEIGHTS[clampi(river, 0, WEIGHTS.size() - 1)]
	return row[clamp_kind(kind)]


## The kind a crew meets here for the first time, NONE for none.
static func debut(at_stage: int) -> int:
	return maxi(FROM_LEG.find(at_stage), 0)


static func is_known(kind: int, at_stage: int) -> bool:
	return FROM_LEG[clamp_kind(kind)] <= at_stage


## How they parted from a crew, by id, as it is saved. Rubbish and strangers are left out.
static func moods_from(saved: Dictionary) -> PackedByteArray:
	var moods: PackedByteArray = PackedByteArray()
	moods.resize(IDS.size())
	for kind: int in range(1, IDS.size()):
		moods[kind] = clampi(Loose.number(saved, IDS[kind]), 0, TroubleRecord.Mood.WON)
	return moods


static func moods_to(moods: PackedByteArray) -> Dictionary:
	var saved: Dictionary = {}
	for kind: int in range(1, mini(moods.size(), IDS.size())):
		if moods[kind] != TroubleRecord.Mood.FIRST:
			saved[IDS[kind]] = int(moods[kind])
	return saved
