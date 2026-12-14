class_name SaveProfile
extends RefCounted
## Typed access to the "profile" part of the save data, so views never touch raw keys.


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


## Lifetime stats by name, as HatDefs reads them.
static func stats(data: Dictionary) -> Dictionary:
	return {
		"crates_delivered": _value(data, "crates_delivered"),
		"swims": _value(data, "swims"),
		"synced_strokes": _value(data, "synced_strokes"),
		"voyages_won": _value(data, "voyages_won"),
		"contracts_done": _value(data, "contracts_done"),
	}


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


## How to get back to a crew after a crash: {"kind": "direct", "address", "port"} or
## {"kind": "lobby", "id"}. Empty when the crew parted properly.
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
