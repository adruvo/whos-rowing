class_name DifficultyDefs
extends RefCounted
## How hard the river is on the crew. Parallel tables, index = difficulty.
##
## gentle: rocks are soft, the yard mends the whole hull for free, and the ducks steer the
##   boat for the crew (also in the fog). A first evening with friends who never played.
## normal: the game as designed.
## wild: no arrows on the water, so the crew reads the river itself. Rocks bite harder, the
##   yard patches nothing, and a stroke out of rhythm pulls weaker. Pays a quarter more.
##
## high water, seven steps: what a crew that knows the season rows for. Each step keeps the rules of
##   all steps before it and adds one that asks for something else to do: a hull that leaks, only
##   living cargo, trouble that comes in pairs, no arrows, night, strokes that count only
##   together, and three quarters of the crates have to arrive. No step is only a number. Who wins a
##   step opens the next one, for every crew they are captain of.

enum Level { GENTLE, NORMAL, WILD, TIDE }

const IDS: PackedStringArray = [
	"gentle",
	"normal",
	"wild",
	"tide1",
	"tide2",
	"tide3",
	"tide4",
	"tide5",
	"tide6",
	"tide7",
]
const DAMAGE: PackedFloat32Array = [0.55, 1.0, 1.35, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
## Part of the hull the boatyard mends for free between legs.
const YARD_HULL: PackedFloat32Array = [1.0, 0.5, 0.0, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5]
## Push of a stroke that nobody matched.
const OFF_BEAT: PackedFloat32Array = [1.0, 1.0, 0.8, 1.0, 1.0, 1.0, 1.0, 1.0, 0.75, 0.75]
## Arrows on the water that show where the boat goes.
const ARROWS: PackedByteArray = [1, 1, 0, 1, 1, 1, 0, 0, 0, 0]
## Ducks steer the boat even when no person tells them where to go.
const DUCKS_GUIDE: PackedByteArray = [1, 0, 0, 0, 0, 0, 0, 0, 0, 0]
## Added to the speed a crate must hit the rail with to go overboard.
const RAIL_BONUS: PackedFloat32Array = [0.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
## Extra pay for a delivered leg, in percent of what it paid.
const BONUS_PERCENT: PackedInt32Array = [0, 0, 25, 5, 10, 15, 20, 25, 30, 40]
## Water that comes in all the time, share of a full boat per second.
const LEAK: PackedFloat32Array = [0.0, 0.0, 0.0, 0.008, 0.008, 0.008, 0.008, 0.008, 0.008, 0.008]
## Only living cargo.
const ALIVE: PackedByteArray = [0, 0, 0, 0, 1, 1, 1, 1, 1, 1]
## From these steps of the high water on: trouble in pairs, night, three quarters of the crates or
## nothing.
const PAIRED_FROM: int = 3
const NIGHT_FROM: int = 5
const COUNTED_FROM: int = 7


## The step of the high water, 1 to 7, 0 for the other rivers.
static func tide(level: int) -> int:
	return maxi(clamp_level(level) - Level.WILD, 0)


## How many levels a captain with these stats may pick. is_open: the bell ringer lives in the
## harbour (Harbour), or a step was won before there was one.
static func open_count(stats: Dictionary, full_game: bool, is_open: bool) -> int:
	var won: int = Loose.number(stats, "tide")
	if not full_game or (won == 0 and not is_open):
		return Level.TIDE
	return clampi(Level.TIDE + won + 1, Level.TIDE + 1, count())


static func is_paired(level: int) -> bool:
	return tide(level) >= PAIRED_FROM


static func is_night(level: int) -> bool:
	return tide(level) >= NIGHT_FROM


## Fewer than three quarters of the crates lose the leg (StageRules.HIGHEST).
static func is_counted(level: int) -> bool:
	return tide(level) >= COUNTED_FROM


static func count() -> int:
	return IDS.size()


static func clamp_level(level: int) -> int:
	return clampi(level, 0, IDS.size() - 1)


static func index_of(id: String) -> int:
	var index: int = IDS.find(id)
	return index if index >= 0 else Level.NORMAL


static func name_key(level: int) -> String:
	return "DIFFICULTY_" + IDS[clamp_level(level)].to_upper()


static func description_key(level: int) -> String:
	return name_key(level) + "_DESC"


static func damage(level: int) -> float:
	return DAMAGE[clamp_level(level)]


static func yard_hull(level: int) -> float:
	return YARD_HULL[clamp_level(level)]


static func off_beat(level: int) -> float:
	return OFF_BEAT[clamp_level(level)]


static func has_arrows(level: int) -> bool:
	return ARROWS[clamp_level(level)] == 1


static func ducks_guide(level: int) -> bool:
	return DUCKS_GUIDE[clamp_level(level)] == 1


static func rail_bonus(level: int) -> float:
	return RAIL_BONUS[clamp_level(level)]


static func bonus(level: int, pay: int) -> int:
	return roundi(float(maxi(pay, 0)) * float(BONUS_PERCENT[clamp_level(level)]) / 100.0)


static func leak(level: int) -> float:
	return LEAK[clamp_level(level)]


static func is_alive(level: int) -> bool:
	return ALIVE[clamp_level(level)] == 1
