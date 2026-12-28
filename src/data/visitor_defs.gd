class_name VisitorDefs
extends RefCounted
## People and things that float by on the open river once (docs/open-river.md): each wants something
## of the crew that nobody else wants, and gives something for it. They come when a crew has met
## nothing new for a while. Parallel tables, index = who. New ones go to the end, their number is
## saved and travels in MixCode.

enum Who {
	MOOSE,
	ADMIRAL,
	PIANO,
	GRANNY,
	PHONE,
	SHEEP,
	SHARK,
	BEAR,
	MACHINE,
	TORTOISE,
	LIGHTHOUSE,
	DIVA,
	PENGUIN,
	BIG_DUCK,
}
## HONK: some honks. ALL: everybody at once. QUIET: not a sound until the boat is past. OARS_UP:
## no blade in the water. HANDS: somebody at the rail takes hold. CRATE: something out of the cargo.
enum Want { HONK, ALL, QUIET, OARS_UP, HANDS, CRATE }
## COINS: a tip. HULL: a mended boat. DRY: no water in it. PUSH: the boat flies. FREIGHT: whole
## crates.
enum Gift { COINS, HULL, DRY, PUSH, FREIGHT }

const IDS: PackedStringArray = [
	"moose",
	"admiral",
	"piano",
	"granny",
	"phone",
	"sheep",
	"shark",
	"bear",
	"machine",
	"tortoise",
	"lighthouse",
	"diva",
	"penguin",
	"big_duck",
]
const WANTS: PackedByteArray = [
	Want.HONK,
	Want.ALL,
	Want.HONK,
	Want.QUIET,
	Want.HANDS,
	Want.CRATE,
	Want.ALL,
	Want.OARS_UP,
	Want.CRATE,
	Want.OARS_UP,
	Want.HANDS,
	Want.ALL,
	Want.HANDS,
	Want.QUIET,
]
const GIFTS: PackedByteArray = [
	Gift.PUSH,
	Gift.COINS,
	Gift.COINS,
	Gift.HULL,
	Gift.COINS,
	Gift.HULL,
	Gift.PUSH,
	Gift.FREIGHT,
	Gift.COINS,
	Gift.PUSH,
	Gift.DRY,
	Gift.COINS,
	Gift.FREIGHT,
	Gift.DRY,
]
## In the lists of what a crew has met (Season.MET) they stand behind the pairings.
const MET_FROM: int = 1000
## After so many stretches without anything new somebody comes.
const AFTER: int = 5


static func count() -> int:
	return IDS.size()


static func want(who: int) -> Want:
	return WANTS[clampi(who, 0, IDS.size() - 1)] as Want


static func gift(who: int) -> Gift:
	return GIFTS[clampi(who, 0, IDS.size() - 1)] as Gift


## The key of what they are called and want, and with an end of what becomes of it.
static func key(who: int, end: String = "") -> String:
	var word: String = "VISITOR_" + IDS[clampi(who, 0, IDS.size() - 1)].to_upper()
	return word if end.is_empty() else word + "_" + end


## Nobody makes noise beside a cargo that sleeps, and guests in pairs are enough company.
static func fits(who: int, rule: int, big: int) -> bool:
	if rule == StageDefs.Rule.PAIRS or big in StageRules.ALONE:
		return false
	return rule != StageDefs.Rule.HUSH or want(who) not in [Want.HONK, Want.ALL]
