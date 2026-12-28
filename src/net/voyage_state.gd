class_name VoyageState
extends RefCounted
## The voyage as one plain dictionary: what the host sends to its guests and what every
## panel and the HUD read, also in solo games. Everything moves with snapshots except
## this, so it only changes between the moments of a leg.


## hats and names: one per player slot. paint and pennant: the captain's boat
## (CosmeticDefs ids).
static func build(
	voyage: VoyageSim,
	hats: Array,
	names: Array,
	paint: String = "classic",
	pennant: String = "none"
) -> Dictionary:
	var leg: LegSim = voyage.leg
	var worn: int = voyage.fault.bucket
	var shown_hats: Array = hats.duplicate()
	if worn >= 0 and worn < shown_hats.size():
		shown_hats[worn] = "bucket"
	return {
		"phase": int(voyage.phase),
		"river": voyage.river_index,
		"seed": voyage.seed_value,
		"leg": voyage.leg_index,
		"stage": voyage.stage,
		"seals": voyage.seals,
		"legs": voyage.leg_total,
		"players": voyage.player_count,
		"coins": voyage.coins,
		"hull": roundi(voyage.hull_now()),
		"hull_max": roundi(voyage.hull_max()),
		"upgrades": voyage.upgrades.duplicate(),
		"ready": Array(voyage.ready),
		"away": Array(voyage.away),
		"hurry": voyage.hurry,
		"open": voyage.open.to_state() if voyage.open != null else {},
		"points": Array(voyage.crossroads.points) if voyage.crossroads != null else [],
		"contract": voyage.contract,
		"offers": Array(voyage.offers),
		"result": voyage.last_result.to_dict(),
		"won": voyage.won,
		"demo": voyage.demo_capped,
		"earned": voyage.earned,
		"delivered": voyage.delivered,
		"swims": voyage.swims,
		"synced": voyage.synced,
		"contracts": voyage.contracts_done,
		"hats": shown_hats,
		"names": names,
		"seats": leg.oars.size() if leg != null else 0,
		"tick": leg.tick if leg != null else 0,
		"save": voyage.to_dict() if voyage.phase != VoyageSim.Phase.ENDED else {},
		"boat": voyage.boat_type,
		"difficulty": voyage.difficulty,
		"day": voyage.day,
		"twist": voyage.twist,
		"arrows": voyage.has_arrows(),
		"tally": voyage.tally.duplicate(),
		"crew_leg": voyage.leg_crew.to_dict(),
		"crew_voyage": voyage.voyage_crew.to_dict(),
		"buys": voyage.buys,
		"buyer": voyage.last_buyer,
		"bought": voyage.last_bought,
		"bucket": worn,
		"court": voyage.fault.court.to_state() if voyage.fault.is_sitting() else {},
		"paint": CosmeticDefs.paint_or_default(paint),
		"pennant": CosmeticDefs.pennant_or_default(pennant),
	}


## A state as it came from the host, {} when the bytes are no dictionary.
static func read(body: PackedByteArray) -> Dictionary:
	var raw: Variant = bytes_to_var(body)
	if raw is Dictionary:
		var state: Dictionary = raw
		return state
	return {}


## The stage of the season, NONE for a voyage without the map.
static func stage(state: Dictionary) -> int:
	var found: int = number(state, "stage") if state.has("stage") else StageDefs.NONE
	return found if StageDefs.has_rule(found) else StageDefs.NONE


## What the captain would pick to row the same again.
static func picked(state: Dictionary) -> int:
	var run: Dictionary = dictionary(state, "open")
	if run.is_empty():
		return stage(state)
	return StageDefs.OPEN_WEEK if number(run, "week") >= 0 else StageDefs.OPEN


## The leg of this voyage counted from 1, and how many it has.
static func leg_of(state: Dictionary) -> Vector2i:
	var first: int = StageDefs.first_leg(stage(state))
	return Vector2i(number(state, "leg") - first + 1, number(state, "legs") - first)


## What the voyage is called: the stage of the season, else its river.
static func title_key(state: Dictionary) -> String:
	var found: int = stage(state)
	return (
		StageDefs.name_key(found)
		if StageDefs.is_stage(found)
		else RiverDefs.name_key(number(state, "river"))
	)


## The river of the leg, as every machine makes it for itself.
static func river(state: Dictionary, ahead: int = 0) -> River:
	return VoyageRiver.make(
		number(state, "river"),
		number(state, "leg") + ahead,
		number(state, "seed"),
		stage(state),
		number(state, "difficulty"),
		number(state, "day") if state.has("day") else -1
	)


## What tells one leg from another. A river rowed again from its start counts as a new one.
static func leg_key(state: Dictionary) -> String:
	var parts: Array[int] = []
	for key: String in ["river", "leg", "seed", "start", "stage"]:
		parts.append(number(state, key))
	return str(parts)


## The arguments of WorldView.setup_boat, checked.
static func boat_parts(state: Dictionary) -> Array:
	return [
		clampi(number(state, "seats"), 0, BoatSpec.MAX_SEATS),
		dictionary(state, "upgrades"),
		strings(state, "hats"),
		clampi(number(state, "boat"), 0, HullDefs.count() - 1),
		CosmeticDefs.paint_or_default(text(state, "paint")),
		CosmeticDefs.pennant_or_default(text(state, "pennant")),
	]


## The boat of this voyage.
static func spec(state: Dictionary) -> BoatSpec:
	return BoatSpec.from_upgrades(
		dictionary(state, "upgrades"),
		number(state, "players"),
		number(state, "boat"),
		number(state, "difficulty")
	)


## Between two legs, where a voyage can be saved and continued another day.
static func is_yard(phase: int) -> bool:
	return phase in [VoyageSim.Phase.RESULT, VoyageSim.Phase.SHOP, VoyageSim.Phase.CROSSROADS]


## A number of the state, 0 when missing.
static func number(state: Dictionary, key: String) -> int:
	return Loose.number(state, key)


static func text(state: Dictionary, key: String) -> String:
	var raw: Variant = state.get(key, "")
	return raw if raw is String else ""


static func flag(state: Dictionary, key: String) -> bool:
	var raw: Variant = state.get(key, false)
	return raw if raw is bool else false


static func dictionary(state: Dictionary, key: String) -> Dictionary:
	var raw: Variant = state.get(key, {})
	if raw is Dictionary:
		var found: Dictionary = raw
		return found
	return {}


static func strings(state: Dictionary, key: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var raw: Variant = state.get(key, [])
	if raw is Array:
		var list: Array = raw
		for item: Variant in list:
			found.append(str(item))
	return found


## Entry of a per player list that holds 0 and 1.
static func is_set(state: Dictionary, key: String, slot: int) -> bool:
	var raw: Variant = state.get(key, [])
	if raw is Array:
		var list: Array = raw
		if slot >= 0 and slot < list.size() and (list[slot] is int or list[slot] is float):
			var value: float = list[slot]
			return value > 0.5
	return false
