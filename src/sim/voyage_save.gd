class_name VoyageSave
extends RefCounted
## A voyage as the save file and a new captain get it.


## State worth saving. Taken in the yard the voyage goes on there; taken on the river it goes on in
## the yard before this leg, and on the first leg (leg -1) at the start of the voyage.
static func pack(voyage: VoyageSim) -> Dictionary:
	var saved: Dictionary = {
		"river": RiverDefs.IDS[voyage.river_index],
		"seed": voyage.seed_value,
		"leg": voyage.leg_index - 1 if voyage.phase == VoyageSim.Phase.LEG else voyage.leg_index,
		"legs": voyage.leg_total,
		"coins": voyage.coins,
		"hull": voyage.hull,
		"upgrades": voyage.upgrades.duplicate(),
		"has_kits": true,
		"earned": voyage.earned,
		"delivered": voyage.delivered,
		"loaded": voyage.loaded,
		"swims": voyage.swims,
		"synced": voyage.synced,
		"contracts": voyage.contracts_done,
		"contract":
		(
			voyage.contract
			if voyage.phase == VoyageSim.Phase.SHOP or voyage.phase == VoyageSim.Phase.LEG
			else ""
		),
		"last": voyage.last_result.to_dict(),
		"boat": HullDefs.id_at(voyage.boat_type),
		"difficulty": DifficultyDefs.IDS[voyage.difficulty],
		"stage": StageDefs.IDS[voyage.stage] if StageDefs.is_stage(voyage.stage) else "",
		"seals": voyage.seals,
		"gifts": voyage.gifts,
		"day": voyage.day,
		"twist": voyage.twist,
		"tally": voyage.tally.duplicate(),
		"fault": voyage.fault.to_dict(),
		"moods": voyage.moods.duplicate(),
	}
	if voyage.open != null:
		saved["open"] = voyage.open.to_dict()
	return saved


## Rebuilds a voyage in the shop phase, or on its first leg when it never reached a yard. Returns
## null for unusable data.
static func unpack(data: Dictionary, players: int = 1, leg_limit: int = 0) -> VoyageSim:
	if not data.has("seed") or not data.has("leg"):
		return null
	var river: int = VoyageSim.saved_river(data)
	if river < 0:
		return null
	var daily: int = Loose.number(data, "day") if data.has("day") else -1
	var limit: int = leg_limit
	if daily >= 0:
		limit = DailyDefs.LEGS if limit <= 0 else mini(limit, DailyDefs.LEGS)
	var voyage: VoyageSim = VoyageSim.new(river, players, Loose.number(data, "seed"), limit, false)
	voyage.day = maxi(daily, -1)
	if voyage.day >= 0:
		voyage.demo_capped = leg_limit > 0 and leg_limit < DailyDefs.LEGS
	var saved_twist: String = Loose.word(data, "twist")
	if voyage.day >= 0 and DailyDefs.is_twist(saved_twist):
		voyage.twist = saved_twist
	voyage.boat_type = HullDefs.index_of(Loose.word(data, "boat"))
	voyage.difficulty = DifficultyDefs.index_of(Loose.word(data, "difficulty"))
	var saved_tally: Dictionary = Loose.table(data, "tally")
	for key: Variant in saved_tally:
		if key is String:
			var stat: String = key
			voyage.tally[stat] = maxi(Loose.number(saved_tally, stat), 0)
	voyage.fault.from_dict(Loose.table(data, "fault"))
	if data.has("gifts"):
		voyage.gifts = Loose.number(data, "gifts") & 63
	if data.has("open"):
		voyage.open = OpenRun.from_dict(Loose.table(data, "open"))
		if voyage.open == null:
			return null
		OpenWater.enter(voyage)
	var place: int = StageDefs.index_of(Loose.word(data, "stage"))
	if voyage.open == null and place >= 0 and voyage.day < 0 and StageDefs.river(place) == river:
		voyage._enter_stage(place)
		voyage.seals = Loose.number(data, "seals") & 7
	var first: int = StageDefs.first_leg(voyage.stage)
	if voyage.open == null:
		voyage.leg_index = clampi(Loose.number(data, "leg"), first, voyage.leg_total - 1)
	voyage.moods = TroubleDefs.moods_to(TroubleDefs.moods_from(Loose.table(data, "moods")))
	var is_first: bool = Loose.number(data, "leg") < first
	if voyage.open != null:
		is_first = voyage.open.is_fresh()
	if voyage.is_last_leg() and not is_first:
		return null
	voyage.coins = maxi(Loose.number(data, "coins"), 0)
	var raw_hull: Variant = data.get("hull", -1.0)
	if raw_hull is float or raw_hull is int:
		voyage.hull = raw_hull
	_unpack(voyage, Loose.table(data, "upgrades"), data.has("has_kits"))
	for sum: String in ["earned", "delivered", "loaded", "swims", "synced"]:
		voyage.set(sum, Loose.number(data, sum))
	voyage.last_result = LegResult.from_dict(Loose.table(data, "last"))
	voyage.contracts_done = Loose.number(data, "contracts")
	if is_first:
		voyage.start_leg()
		return voyage
	voyage._open_yard()
	if voyage.stage < 0 or voyage.open != null:
		var taken: String = Loose.word(data, "contract")
		voyage.contract = taken if voyage.offers.has(taken) else voyage.contract
	return voyage


## The kits of a saved voyage. One from before there were kits gets their worth (KitDefs.from_old).
static func _unpack(voyage: VoyageSim, saved: Dictionary, has_kits: bool) -> void:
	if not has_kits:
		var worth: Dictionary = KitDefs.from_old(saved)
		saved = worth["upgrades"]
		voyage.coins += Loose.number(worth, "coins")
	for id: String in ShopCatalog.IDS:
		if saved.has(id):
			voyage.upgrades[id] = clampi(
				Loose.number(saved, id), 0, maxi(ShopCatalog.max_level(id), 1)
			)
