class_name DailyDefs
extends RefCounted
## The daily river: the same river, seed and twist for every crew on the same calendar day
## (UTC). The date comes from the caller, so this stays a pure function.
##
## Twists change what the crew has to look after:
## zoo: only cargo that does something, every kind there is (CrateDefs.Nature).
## fragile: china, pickles, soup and eggs. Every knock costs.
## heavy: anvils and bowling balls. A slow, heavy boat that rolls its own cargo.
## blind: no arrows on the water.

const TWISTS: PackedStringArray = ["zoo", "fragile", "heavy", "blind"]
## Crate types of a twist, as CrateDefs ids. Empty: the usual mix of the river.
const ZOO: PackedStringArray = [
	"bowling", "goat", "soda", "ice", "egg", "fish", "flour", "parrot", "hens", "honey"
]
const FRAGILE: PackedStringArray = ["china", "pickles", "soup", "egg"]
const HEAVY: PackedStringArray = ["anvils", "bowling", "anvils", "socks"]
## Who comes with whom. The second one climbs aboard while the first one is at work.
const PAIRS: Array[Vector2i] = [
	Vector2i(TroubleDefs.Kind.TROLL, TroubleDefs.Kind.GOOSE),
	Vector2i(TroubleDefs.Kind.HADDOCK, TroubleDefs.Kind.BEAVERS),
	Vector2i(TroubleDefs.Kind.NET, TroubleDefs.Kind.GOOSE),
	Vector2i(TroubleDefs.Kind.GOOSE, TroubleDefs.Kind.BEAVERS),
	Vector2i(TroubleDefs.Kind.TROLL, TroubleDefs.Kind.BEAVERS),
	Vector2i(TroubleDefs.Kind.HADDOCK, TroubleDefs.Kind.GOOSE),
]
## Legs of a daily voyage: short enough for a lunch break.
const LEGS: int = 3
## Unix seconds of a day.
const DAY_SECONDS: int = 86400


## Days since 1970-01-01 for a Unix time in seconds.
static func day_of(unix_seconds: int) -> int:
	return floori(float(unix_seconds) / float(DAY_SECONDS))


## River index of a day. The demo has only its own river.
static func river_of(day: int, full_game: bool) -> int:
	if not full_game:
		return 0
	return posmod(_scramble(_mix(day, 1)), RiverDefs.count())


static func seed_of(day: int) -> int:
	return _mix(day, 2) & 0x7FFFFFFF


static func twist_of(day: int) -> String:
	return TWISTS[posmod(_mix(day, 3), TWISTS.size())]


## The two who are out on this day (TroubleDefs.Kind): nobody else comes, and they come together.
static func pair_of(day: int) -> Vector2i:
	return PAIRS[posmod(day * 5 + day / PAIRS.size(), PAIRS.size())]


static func name_key(twist: String) -> String:
	return "TWIST_" + twist.to_upper()


static func description_key(twist: String) -> String:
	return name_key(twist) + "_DESC"


static func is_twist(twist: String) -> bool:
	return TWISTS.has(twist)


## Crate weights of a twist, or empty for the river's own mix.
static func weights(twist: String) -> PackedFloat32Array:
	var types: PackedStringArray = PackedStringArray()
	match twist:
		"zoo":
			types = ZOO
		"fragile":
			types = FRAGILE
		"heavy":
			types = HEAVY
	if types.is_empty():
		return PackedFloat32Array()
	var result: PackedFloat32Array = PackedFloat32Array()
	result.resize(CrateDefs.count())
	for id: String in types:
		result[CrateDefs.index_of(id)] += 1.0
	return result


## True when the twist takes the arrows off the water.
static func hides_arrows(twist: String) -> bool:
	return twist == "blind"


## Leaderboard of a day: one board per day, so every board is a fresh start.
static func board(day: int) -> String:
	return "%s_%d" % [GameConfig.LEADERBOARD_DAILY, day]


static func _mix(day: int, salt: int) -> int:
	return SimRng.seed_from_string("daily/%d/%d" % [day, salt])


## String hashes keep the last letter in their low bits (times 33 is 0 modulo 3), so a count of
## six rivers saw only two of them. This spreads every bit over the low ones.
static func _scramble(value: int) -> int:
	var mixed: int = value & 0xFFFFFFFF
	mixed = ((mixed ^ (mixed >> 16)) * 0x45D9F3B) & 0xFFFFFFFF
	mixed = ((mixed ^ (mixed >> 16)) * 0x45D9F3B) & 0xFFFFFFFF
	return mixed ^ (mixed >> 16)
