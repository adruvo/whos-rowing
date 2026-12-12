class_name VoyageSim
extends RefCounted
## A whole voyage: several legs down one river with a shop between them. Coins, hull
## damage and bought parts carry from leg to leg and are gone when the voyage ends.
## The host owns one of these; clients only see its state.

enum Phase { LEG, RESULT, SHOP, ENDED }

var river_index: int = 0
var player_count: int = 1
var seed_value: int = 0
var leg_index: int = 0
var leg_total: int = 1
var coins: int = 0
## Hull points carried between legs. Negative means a fresh boat.
var hull: float = -1.0
## ShopCatalog id to times bought.
var upgrades: Dictionary = {}
var phase: Phase = Phase.LEG
var leg: LegSim
var last_result: LegResult = LegResult.new()
var ready: PackedByteArray = PackedByteArray()
var won: bool = false
## True when the voyage was cut short because this is the demo.
var demo_capped: bool = false
var earned: int = 0
var delivered: int = 0
var loaded: int = 0
var swims: int = 0
var synced: int = 0


## leg_limit above 0 caps the number of legs (the demo plays the first two).
func _init(
	new_river_index: int = 0,
	players: int = 1,
	new_seed: int = 0,
	leg_limit: int = 0,
	start: bool = true
) -> void:
	river_index = clampi(new_river_index, 0, RiverDefs.count() - 1)
	player_count = clampi(players, 1, BoatSpec.MAX_SEATS)
	seed_value = new_seed
	var full: int = RiverDefs.leg_count(river_index)
	leg_total = mini(full, leg_limit) if leg_limit > 0 else full
	demo_capped = leg_total < full
	ready.resize(player_count)
	if start:
		start_leg()


func start_leg() -> void:
	var river: River = RiverGen.generate(river_index, leg_index, seed_value)
	var rng: SimRng = SimRng.new(RiverGen.leg_seed(river_index, leg_index, seed_value) + 1)
	var spec: BoatSpec = BoatSpec.from_upgrades(upgrades, player_count)
	var types: PackedInt32Array = PackedInt32Array()
	for index: int in RiverDefs.crate_count(leg_index, player_count):
		types.append(rng.weighted_index(CrateDefs.WEIGHTS))
	leg = LegSim.new(river, spec, player_count, types, rng, hull)
	phase = Phase.LEG
	ready.fill(0)


func step(inputs: Array[PlayerInput]) -> void:
	if phase != Phase.LEG or leg == null:
		return
	leg.step(inputs)
	if leg.is_done():
		_finish_leg()


func level(id: String) -> int:
	var raw: Variant = upgrades.get(id, 0)
	if raw is int or raw is float:
		var number: float = raw
		return int(number)
	return 0


func hull_max() -> float:
	return BoatSpec.from_upgrades(upgrades, player_count).hull_max


func hull_now() -> float:
	return hull_max() if hull < 0.0 else minf(hull, hull_max())


func is_last_leg() -> bool:
	return leg_index + 1 >= leg_total


## Why the item cannot be bought right now ("" = it can). A translation key.
func blocked_reason(id: String) -> String:
	if phase != Phase.SHOP:
		return "SHOP_CLOSED"
	return ShopCatalog.blocked_reason(id, level(id), coins, hull_max() - hull_now())


## Buys an item in the shop. Returns "" on success, else the reason as a translation key.
func buy(id: String) -> String:
	var reason: String = blocked_reason(id)
	if not reason.is_empty():
		return reason
	coins -= ShopCatalog.cost(id)
	if id == "repair":
		hull = minf(hull_now() + ShopCatalog.REPAIR_AMOUNT, hull_max())
		return ""
	var before: float = hull_max()
	var now: float = hull_now()
	upgrades[id] = level(id) + 1
	# New hull plates arrive undamaged.
	hull = now + (hull_max() - before)
	return ""


## A player is done with the result or the shop. When everyone is, the voyage moves on.
func set_ready(slot: int) -> void:
	if slot < 0 or slot >= ready.size():
		return
	if phase != Phase.RESULT and phase != Phase.SHOP:
		return
	ready[slot] = 1
	if ready.count(1) < ready.size():
		return
	ready.fill(0)
	if phase == Phase.RESULT:
		phase = Phase.SHOP
	else:
		leg_index += 1
		start_leg()


## State worth saving, taken in the shop so a voyage resumes there.
func to_dict() -> Dictionary:
	return {
		"river": river_index,
		"seed": seed_value,
		"leg": leg_index,
		"legs": leg_total,
		"coins": coins,
		"hull": hull,
		"upgrades": upgrades.duplicate(),
		"earned": earned,
		"delivered": delivered,
		"loaded": loaded,
		"swims": swims,
		"synced": synced,
		"last": last_result.to_dict(),
	}


## Rebuilds a voyage in the shop phase. Returns null for unusable data.
static func from_dict(data: Dictionary, players: int = 1, leg_limit: int = 0) -> VoyageSim:
	if not data.has("seed") or not data.has("leg"):
		return null
	var voyage: VoyageSim = VoyageSim.new(
		_int(data, "river"), players, _int(data, "seed"), leg_limit, false
	)
	voyage.leg_index = clampi(_int(data, "leg"), 0, voyage.leg_total - 1)
	if voyage.is_last_leg():
		return null
	voyage.coins = maxi(_int(data, "coins"), 0)
	var raw_hull: Variant = data.get("hull", -1.0)
	if raw_hull is float or raw_hull is int:
		voyage.hull = raw_hull
	var raw_upgrades: Variant = data.get("upgrades", {})
	if raw_upgrades is Dictionary:
		var saved: Dictionary = raw_upgrades
		for id: String in ShopCatalog.IDS:
			if saved.has(id):
				voyage.upgrades[id] = clampi(_int(saved, id), 0, 9)
	voyage.earned = _int(data, "earned")
	voyage.delivered = _int(data, "delivered")
	voyage.loaded = _int(data, "loaded")
	voyage.swims = _int(data, "swims")
	voyage.synced = _int(data, "synced")
	var raw_last: Variant = data.get("last", {})
	if raw_last is Dictionary:
		var last: Dictionary = raw_last
		voyage.last_result = LegResult.from_dict(last)
	voyage.phase = Phase.SHOP
	return voyage


func _finish_leg() -> void:
	last_result = leg.result()
	coins += last_result.total()
	earned += last_result.total()
	delivered += last_result.delivered
	loaded += last_result.loaded
	swims += last_result.swims
	synced += last_result.synced
	hull = leg.boat.hull
	ready.fill(0)
	if not last_result.is_success():
		phase = Phase.ENDED
		won = false
	elif is_last_leg():
		phase = Phase.ENDED
		won = true
	else:
		phase = Phase.RESULT


static func _int(data: Dictionary, key: String) -> int:
	var raw: Variant = data.get(key, 0)
	if raw is int or raw is float:
		var number: float = raw
		return int(number)
	return 0
