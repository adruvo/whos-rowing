class_name SaveMigrations
extends RefCounted
## Save format versions and the chain that upgrades old files step by step.
##
## To change the format: bump CURRENT_VERSION, add _vN_to_vN+1, add it to migrate(),
## add test/fixtures/saves/vN+1.json and a test. Never edit an old step.
##
## v1: {version, score}
## v2: {version, best_score, runs}
## v3: {version, profile: {best_score, runs, pickups}, unlocked: [], daily: {}}
## v4: profile gains crates_delivered, swims, synced_strokes, voyages_won and hat;
##     voyage: {} holds a voyage in progress (VoyageSim.to_dict)
## v5: rivers in saved voyages are ids, not numbers (a new river came in between);
##     profile gains contracts_done and crew_id; crew_voyage: {} is the voyage of the last
##     crew, kept by everyone aboard; last_crew: {} tells how to get back to that crew
## v6: profile gains counts: {} (stats for the logbook), boat and difficulty (the last
##     choice); daily: {day, best, tries} is the best score of the daily river of that day
## v7: profile gains paint and pennant (CosmeticDefs ids, the captain's boat)
## v8: season: {} holds the seals of the map by stage id (Season); "free" says how many stages
##     are open because their rivers were won before there was a map

const CURRENT_VERSION: int = 9
## The rivers of version 4, whose numbers were saved.
const V4_RIVERS: PackedStringArray = ["mellow", "gravel", "thunder"]


static func defaults() -> Dictionary:
	return {
		"version": CURRENT_VERSION,
		"profile":
		{
			"best_score": 0,
			"runs": 0,
			"pickups": 0,
			"crates_delivered": 0,
			"swims": 0,
			"synced_strokes": 0,
			"voyages_won": 0,
			"contracts_done": 0,
			"hat": "captain",
			"crew_id": "",
			"counts": {},
			"boat": "dinghy",
			"difficulty": "normal",
			"paint": "classic",
			"pennant": "none",
		},
		"unlocked": [],
		"daily": {"day": -1, "best": 0, "tries": 0},
		"voyage": {},
		"season": {},
		"crew_voyage": {},
		"last_crew": {},
	}


## Version stored in the data, 0 when missing or not a whole number.
static func version_of(data: Dictionary) -> int:
	var raw: Variant = data.get("version", 0)
	if raw is int:
		var whole: int = raw
		return whole
	if raw is float:
		var number: float = raw
		if number == floor(number):
			return int(number)
	return 0


static func can_migrate(data: Dictionary) -> bool:
	var version: int = version_of(data)
	return version >= 1 and version <= CURRENT_VERSION


## Returns upgraded data at CURRENT_VERSION, or an empty dictionary when the version is
## unknown (missing, zero, or newer than this build).
static func migrate(data: Dictionary) -> Dictionary:
	if not can_migrate(data):
		return {}
	var result: Dictionary = data.duplicate(true)
	var version: int = version_of(result)
	while version < CURRENT_VERSION:
		match version:
			1:
				result = _v1_to_v2(result)
			2:
				result = _v2_to_v3(result)
			3:
				result = _v3_to_v4(result)
			4:
				result = _v4_to_v5(result)
			5:
				result = _v5_to_v6(result)
			6:
				result = _v6_to_v7(result)
			7:
				result = _v7_to_v8(result)
			8:
				result = _v8_to_v9(result)
		version += 1
		result["version"] = version
	return _fill_missing(result, defaults())


static func _v1_to_v2(data: Dictionary) -> Dictionary:
	var score: int = _int_of(data.get("score", 0))
	return {"version": 2, "best_score": score, "runs": 1 if score > 0 else 0}


static func _v2_to_v3(data: Dictionary) -> Dictionary:
	return {
		"version": 3,
		"profile":
		{
			"best_score": _int_of(data.get("best_score", 0)),
			"runs": _int_of(data.get("runs", 0)),
			"pickups": 0,
		},
		"unlocked": [],
		"daily": {},
	}


## The river game: old pickups count as delivered crates, the rest starts at zero.
static func _v3_to_v4(data: Dictionary) -> Dictionary:
	var result: Dictionary = data.duplicate(true)
	var raw: Variant = result.get("profile", {})
	var profile: Dictionary = {}
	if raw is Dictionary:
		profile = raw
	profile["crates_delivered"] = _int_of(profile.get("pickups", 0))
	result["profile"] = profile
	result["voyage"] = {}
	result["version"] = 4
	return result


static func _v4_to_v5(data: Dictionary) -> Dictionary:
	var result: Dictionary = data.duplicate(true)
	var raw: Variant = result.get("voyage", {})
	if raw is Dictionary:
		var voyage: Dictionary = raw
		if not voyage.is_empty():
			var river: int = clampi(_int_of(voyage.get("river", 0)), 0, V4_RIVERS.size() - 1)
			voyage["river"] = V4_RIVERS[river]
			result["voyage"] = voyage
	result["version"] = 5
	return result


static func _v5_to_v6(data: Dictionary) -> Dictionary:
	var result: Dictionary = data.duplicate(true)
	var raw: Variant = result.get("profile", {})
	var profile: Dictionary = {}
	if raw is Dictionary:
		profile = raw
	profile["counts"] = {}
	profile["boat"] = "dinghy"
	profile["difficulty"] = "normal"
	result["profile"] = profile
	# The daily of version 5 was never filled.
	result["daily"] = {"day": -1, "best": 0, "tries": 0}
	result["version"] = 6
	return result


static func _v6_to_v7(data: Dictionary) -> Dictionary:
	var result: Dictionary = data.duplicate(true)
	var raw: Variant = result.get("profile", {})
	var profile: Dictionary = {}
	if raw is Dictionary:
		profile = raw
	profile["paint"] = "classic"
	profile["pennant"] = "none"
	result["profile"] = profile
	result["version"] = 7
	return result


## Whoever has won a river finds its stages on the map open. The seals are still to be earned.
static func _v7_to_v8(data: Dictionary) -> Dictionary:
	var result: Dictionary = data.duplicate(true)
	result["season"] = Season.from_old(SaveProfile.stats(result))
	result["version"] = 8
	return result


## Whoever played before the harbour grew keeps what was open to everybody.
static func _v8_to_v9(data: Dictionary) -> Dictionary:
	var result: Dictionary = data.duplicate(true)
	var season: Dictionary = Loose.table(result, "season")
	season[Harbour.HAD] = 1
	result["season"] = season
	result["version"] = 9
	return result


## Adds keys that exist in the template but not in the data. Keeps everything else.
static func _fill_missing(data: Dictionary, template: Dictionary) -> Dictionary:
	for key: Variant in template:
		if not data.has(key):
			data[key] = template[key]
		elif data[key] is Dictionary and template[key] is Dictionary:
			var child: Dictionary = data[key]
			var child_template: Dictionary = template[key]
			data[key] = _fill_missing(child, child_template)
	return data


static func _int_of(value: Variant) -> int:
	if value is int or value is float:
		var number: float = value
		return int(number)
	return 0
