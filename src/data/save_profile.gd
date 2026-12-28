class_name SaveProfile
extends RefCounted
## Typed access to the "profile" part of the save data, so views never touch raw keys.

## In place of last_crew: host again, with the voyage the crew did not finish.
const TAKE_HELM: Dictionary = {"kind": "helm"}


static func best_score(data: Dictionary) -> int:
	return _value(data, "best_score")


static func runs(data: Dictionary) -> int:
	return _value(data, "runs")


static func pickups(data: Dictionary) -> int:
	return _value(data, "pickups")


## Records a finished run. Returns true when it is a new best score.
static func record_run(data: Dictionary, score: int, run_pickups: int) -> bool:
	var profile: Dictionary = _profile(data)
	var is_best: bool = score > _value(data, "best_score")
	if is_best:
		profile["best_score"] = score
	profile["runs"] = _value(data, "runs") + 1
	profile["pickups"] = _value(data, "pickups") + maxi(run_pickups, 0)
	data["profile"] = profile
	return is_best


static func _profile(data: Dictionary) -> Dictionary:
	var raw: Variant = data.get("profile")
	if raw is Dictionary:
		var profile: Dictionary = raw
		return profile
	return {}


static func _value(data: Dictionary, key: String) -> int:
	var raw: Variant = _profile(data).get(key, 0)
	if raw is int or raw is float:
		var number: float = raw
		return int(number)
	return 0


## Lifetime stats by name, as HatDefs, HullDefs and AchievementDefs read them: the five
## of old, every counter of the logbook and two that are counted from those.
static func stats(data: Dictionary) -> Dictionary:
	var result: Dictionary = counts(data)
	result["crates_delivered"] = _value(data, "crates_delivered")
	result["swims"] = _value(data, "swims")
	result["synced_strokes"] = _value(data, "synced_strokes")
	result["voyages_won"] = _value(data, "voyages_won")
	result["contracts_done"] = _value(data, "contracts_done")
	result["best_voyage"] = maxi(_value(data, "best_score"), Loose.number(result, "best_voyage"))
	var kinds: int = 0
	for id: String in ContractDefs.IDS:
		kinds += 1 if Loose.number(result, "contract_" + id) > 0 else 0
	result["contract_kinds"] = kinds
	var rivers: int = 0
	for id: String in RiverDefs.IDS:
		rivers += 1 if Loose.number(result, "won_" + id) > 0 else 0
	result["rivers_won"] = rivers
	return result


## The counters of the logbook (stat name to value), without the five of old.
static func counts(data: Dictionary) -> Dictionary:
	var raw: Variant = _profile(data).get("counts", {})
	var result: Dictionary = {}
	if raw is Dictionary:
		var saved: Dictionary = raw
		for key: Variant in saved:
			if key is String:
				var stat: String = key
				result[stat] = maxi(Loose.number(saved, stat), 0)
	return result


## Adds counters to the logbook. Stats in AchievementDefs.MAX_STATS keep the highest value.
static func add_stats(data: Dictionary, added: Dictionary) -> void:
	var now: Dictionary = counts(data)
	for key: Variant in added:
		if not key is String:
			continue
		var name: String = key
		var value: int = maxi(Loose.number(added, name), 0)
		if AchievementDefs.MAX_STATS.has(name):
			now[name] = maxi(Loose.number(now, name), value)
		elif value > 0:
			now[name] = Loose.number(now, name) + value
	var profile: Dictionary = _profile(data)
	profile["counts"] = now
	data["profile"] = profile


## What a finished voyage tells the logbook beyond its tally: which river, boat and
## difficulty were won, a daily river, the size of the crew.
static func voyage_facts(
	river: int, boat: int, level: int, won: bool, daily: bool, humans: int, earned: int
) -> Dictionary:
	var facts: Dictionary = {"best_voyage": earned}
	if humans >= BoatSpec.MAX_SEATS:
		facts["crew_of_four"] = 1
	if daily:
		facts["daily_done"] = 1
	if won and not daily:
		# A daily river may be one the crew has not opened: it does not count for that river.
		facts["won_" + RiverDefs.IDS[clampi(river, 0, RiverDefs.count() - 1)]] = 1
	if won:
		facts["won_" + HullDefs.id_at(boat)] = 1
		facts["won_" + DifficultyDefs.IDS[DifficultyDefs.clamp_level(level)]] = 1
		if DifficultyDefs.tide(level) > 0:
			facts["tide"] = DifficultyDefs.tide(level)
	return facts


## Lunch with Auntie, for the logbook. Every machine tells its own save.
static func stage_facts(stage: int, seals: int) -> Dictionary:
	var is_lunch: bool = StageDefs.rule(stage) == StageDefs.Rule.LUNCH
	return {"auntie": 1} if is_lunch and seals & StageDefs.ARRIVED else {}


## The boat picked last time (HullDefs id).
static func boat(data: Dictionary) -> String:
	var raw: Variant = _profile(data).get("boat", "")
	var id: String = raw if raw is String else ""
	return HullDefs.id_at(HullDefs.index_of(id))


static func set_boat(data: Dictionary, id: String) -> void:
	var profile: Dictionary = _profile(data)
	profile["boat"] = HullDefs.id_at(HullDefs.index_of(id))
	data["profile"] = profile


## The difficulty picked last time (DifficultyDefs.Level).
static func difficulty(data: Dictionary) -> int:
	var raw: Variant = _profile(data).get("difficulty", "")
	var id: String = raw if raw is String else ""
	return DifficultyDefs.index_of(id)


static func set_difficulty(data: Dictionary, level: int) -> void:
	var profile: Dictionary = _profile(data)
	profile["difficulty"] = DifficultyDefs.IDS[DifficultyDefs.clamp_level(level)]
	data["profile"] = profile


## Best score of the daily river of a day, 0 when it was not rowed that day.
static func daily_best(data: Dictionary, day: int) -> int:
	var daily: Dictionary = _child(data, "daily")
	return Loose.number(daily, "best") if Loose.number(daily, "day") == day else 0


static func daily_tries(data: Dictionary, day: int) -> int:
	var daily: Dictionary = _child(data, "daily")
	return Loose.number(daily, "tries") if Loose.number(daily, "day") == day else 0


## Records a finished daily voyage. Returns true for a new best of that day.
static func record_daily(data: Dictionary, day: int, score: int) -> bool:
	var best: int = daily_best(data, day)
	var tries: int = daily_tries(data, day)
	var is_best: bool = score > best
	data["daily"] = {"day": day, "best": maxi(best, score), "tries": tries + 1}
	return is_best


## Adds a finished voyage to the lifetime stats. Returns true for a new best score.
static func record_voyage(
	data: Dictionary,
	earned: int,
	delivered: int,
	swims: int,
	synced: int,
	won: bool,
	contracts: int = 0
) -> bool:
	var is_best: bool = record_run(data, earned, delivered)
	var profile: Dictionary = _profile(data)
	profile["crates_delivered"] = _value(data, "crates_delivered") + maxi(delivered, 0)
	profile["swims"] = _value(data, "swims") + maxi(swims, 0)
	profile["synced_strokes"] = _value(data, "synced_strokes") + maxi(synced, 0)
	profile["voyages_won"] = _value(data, "voyages_won") + (1 if won else 0)
	profile["contracts_done"] = _value(data, "contracts_done") + maxi(contracts, 0)
	data["profile"] = profile
	return is_best


## The chosen hat (HatDefs id).
static func hat(data: Dictionary) -> String:
	var raw: Variant = _profile(data).get("hat", "captain")
	if raw is String:
		var id: String = raw
		if HatDefs.IDS.has(id):
			return id
	return "captain"


## False until the player picks a hat for the first time.
static func has_chosen_hat(data: Dictionary) -> bool:
	return _profile(data).get("hat_chosen", false) == true


static func set_hat(data: Dictionary, id: String) -> void:
	var profile: Dictionary = _profile(data)
	profile["hat"] = id if HatDefs.IDS.has(id) else "captain"
	profile["hat_chosen"] = true
	data["profile"] = profile


## The places of the boat this player has worked at (Station.Job), so nobody is taught twice.
static func knows(data: Dictionary, job: int) -> bool:
	return Loose.number(_profile(data), "stations") & (1 << job) != 0


static func learn(data: Dictionary, job: int) -> void:
	var profile: Dictionary = _profile(data)
	profile["stations"] = Loose.number(profile, "stations") | (1 << job)
	data["profile"] = profile


## The two kits packed last time (KitDefs.IDS).
static func kits(data: Dictionary) -> PackedStringArray:
	var raw: Variant = _profile(data).get("kits", [])
	var wanted: PackedStringArray = PackedStringArray()
	if raw is Array:
		for id: Variant in raw:
			wanted.append(str(id))
	return KitDefs.pair(wanted)


static func set_kits(data: Dictionary, wanted: PackedStringArray) -> void:
	var profile: Dictionary = _profile(data)
	profile["kits"] = Array(KitDefs.pair(wanted))
	data["profile"] = profile


## The paint of the boat (CosmeticDefs.PAINTS id).
static func paint(data: Dictionary) -> String:
	var raw: Variant = _profile(data).get("paint", "")
	var id: String = raw if raw is String else ""
	return CosmeticDefs.paint_or_default(id)


static func set_paint(data: Dictionary, id: String) -> void:
	var profile: Dictionary = _profile(data)
	profile["paint"] = CosmeticDefs.paint_or_default(id)
	data["profile"] = profile


## The pennant at the stern (CosmeticDefs.PENNANTS id).
static func pennant(data: Dictionary) -> String:
	var raw: Variant = _profile(data).get("pennant", "")
	var id: String = raw if raw is String else ""
	return CosmeticDefs.pennant_or_default(id)


static func set_pennant(data: Dictionary, id: String) -> void:
	var profile: Dictionary = _profile(data)
	profile["pennant"] = CosmeticDefs.pennant_or_default(id)
	data["profile"] = profile


## How the troublemakers of the river parted from this player (VoyageSim.moods).
static func moods(data: Dictionary) -> Dictionary:
	return _child(_profile(data), "moods")


static func set_moods(data: Dictionary, saved: Dictionary) -> void:
	var profile: Dictionary = _profile(data)
	profile["moods"] = saved
	data["profile"] = profile


## The seals of the map (Season).
static func season(data: Dictionary) -> Dictionary:
	return Season.clean(_child(data, "season"))


## Whoever was aboard gets the seals of a stage, also of one that was not open at home.
static func add_seals(data: Dictionary, stage: int, seals: int) -> void:
	data["season"] = Season.with(season(data), stage, seals)


## A lost stage opens the next one all the same.
static func lose_stage(data: Dictionary, stage: int) -> void:
	data["season"] = Season.with_loss(season(data), stage)


## How far a crew has come on the open river, and what it has met there.
static func add_open(
	data: Dictionary, behind: int, week: int, pairings: PackedInt32Array, dry: int = 0
) -> void:
	data["season"] = Season.with_open(season(data), behind, week, pairings, dry)


## The voyage in progress (VoyageSim.to_dict), empty when there is none.
static func voyage(data: Dictionary) -> Dictionary:
	return _child(data, "voyage")


## The voyage of the last crew, with its names under "crew". Everybody who was aboard has
## it, so any of them can host it again another day.
static func crew_voyage(data: Dictionary) -> Dictionary:
	return _child(data, "crew_voyage")


static func set_crew_voyage(data: Dictionary, saved: Dictionary, names: Array = []) -> void:
	var kept: Dictionary = saved.duplicate(true)
	if not kept.is_empty():
		kept["crew"] = names
	data["crew_voyage"] = kept


## How to get back to a crew after a crash: {"kind": "doors", "token", "doors"} (DoorWatch) or
## {"kind": "lobby", "id"}, in older saves {"kind": "direct", "address", "port"}. Empty when the
## crew parted properly.
static func last_crew(data: Dictionary) -> Dictionary:
	return _child(data, "last_crew")


static func set_last_crew(data: Dictionary, crew: Dictionary) -> void:
	data["last_crew"] = crew


## Random name of this installation for direct connections, so a crew recognizes a player
## who comes back. Made on first use.
static func crew_id(data: Dictionary) -> String:
	var raw: Variant = _profile(data).get("crew_id", "")
	var id: String = raw if raw is String else ""
	if id.length() < 16:
		id = Crypto.new().generate_random_bytes(12).hex_encode()
		var profile: Dictionary = _profile(data)
		profile["crew_id"] = id
		data["profile"] = profile
	return id


static func _child(data: Dictionary, key: String) -> Dictionary:
	var raw: Variant = data.get(key, {})
	if raw is Dictionary:
		var child: Dictionary = raw
		return child
	return {}


static func set_voyage(data: Dictionary, saved: Dictionary) -> void:
	data["voyage"] = saved
