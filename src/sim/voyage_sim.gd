class_name VoyageSim
extends RefCounted
## A whole voyage: several legs down one river with a shop between them. Coins, hull
## damage and bought parts carry from leg to leg and are gone when the voyage ends.
## The host owns one of these; clients only see its state.

enum Phase { LEG, RESULT, SHOP, ENDED }

var river_index: int = 0
var player_count: int = 1
var seed_value: int = 0
## Never past the last leg, whoever sets it.
var leg_index: int = 0:
	set(value):
		leg_index = clampi(value, 0, leg_total - 1)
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
## Per slot 1 when the player lost the connection. Nobody waits for them.
var away: PackedByteArray = PackedByteArray()
## Contract taken for the next leg (in the boatyard) or the running one, "" for none.
var contract: String = ""
## What hangs on the contract board right now.
var offers: PackedStringArray = PackedStringArray()
var contracts_done: int = 0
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
	away.resize(player_count)
	if start:
		start_leg()


func start_leg() -> void:
	var river: River = RiverGen.generate(river_index, leg_index, seed_value)
	var rng: SimRng = SimRng.new(RiverGen.leg_seed(river_index, leg_index, seed_value) + 1)
	var spec: BoatSpec = BoatSpec.from_upgrades(upgrades, player_count)
	var types: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = CrateDefs.weights(river_index, leg_index)
	for index: int in RiverDefs.crate_count(leg_index, player_count):
		types.append(rng.weighted_index(weights))
	# The client's crates stand first in line, next to the boat.
	for index: int in mini(ContractDefs.extra_count(contract), types.size()):
		types[index] = ContractDefs.extra_type(contract)
	leg = LegSim.new(river, spec, player_count, types, rng, hull)
	leg.contract = contract
	offers = PackedStringArray()
	for slot: int in player_count:
		if away[slot] == 1:
			leg.set_away(slot, true)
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


## Takes a contract from the board, or puts it back when it is already taken. Returns ""
## on success, else the reason as a translation key.
func choose_contract(id: String) -> String:
	if phase != Phase.SHOP:
		return "SHOP_CLOSED"
	if not offers.has(id):
		return "SHOP_UNKNOWN"
	contract = "" if contract == id else id
	return ""


## A new player comes aboard, at any time. Returns the slot, -1 when the boat is full.
func add_player() -> int:
	if player_count >= BoatSpec.MAX_SEATS or phase == Phase.ENDED:
		return -1
	var slot: int = player_count
	if phase == Phase.LEG and leg != null:
		if leg.add_player(BoatSpec.from_upgrades(upgrades, player_count + 1)) < 0:
			return -1
	player_count += 1
	ready.append(0)
	away.append(0)
	return slot


## The player behind a slot dropped out or is back. The voyage goes on either way.
func set_away(slot: int, is_away: bool) -> void:
	if slot < 0 or slot >= player_count or (away[slot] == 1) == is_away:
		return
	away[slot] = 1 if is_away else 0
	if phase == Phase.LEG and leg != null:
		leg.set_away(slot, is_away)
	elif is_away:
		_move_on_if_ready()


## Passes a call of a player on to the ducks.
func hear(slot: int, call: int) -> void:
	if phase == Phase.LEG and leg != null:
		leg.hear(slot, call)


## A player is done with the result or the shop. When everyone is, the voyage moves on.
func set_ready(slot: int) -> void:
	if slot < 0 or slot >= ready.size():
		return
	if phase != Phase.RESULT and phase != Phase.SHOP:
		return
	ready[slot] = 1
	_move_on_if_ready()


func _move_on_if_ready() -> void:
	if phase != Phase.RESULT and phase != Phase.SHOP:
		return
	var here: int = 0
	for slot: int in player_count:
		if away[slot] == 1:
			continue
		here += 1
		if ready[slot] == 0:
			return
	if here == 0:
		return
	ready.fill(0)
	if phase == Phase.RESULT:
		_open_yard()
	else:
		leg_index += 1
		start_leg()


func _open_yard() -> void:
	phase = Phase.SHOP
	contract = ""
	offers = ContractDefs.offers(river_index, leg_index + 1, seed_value)


## State worth saving, taken in the shop so a voyage resumes there.
func to_dict() -> Dictionary:
	return {
		"river": RiverDefs.IDS[river_index],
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
		"contracts": contracts_done,
		"contract": contract if phase == Phase.SHOP else "",
		"last": last_result.to_dict(),
	}


## Rebuilds a voyage in the shop phase. Returns null for unusable data.
static func from_dict(data: Dictionary, players: int = 1, leg_limit: int = 0) -> VoyageSim:
	if not data.has("seed") or not data.has("leg"):
		return null
	var river: int = saved_river(data)
	if river < 0:
		return null
	var voyage: VoyageSim = VoyageSim.new(river, players, _int(data, "seed"), leg_limit, false)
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
	voyage.contracts_done = _int(data, "contracts")
	voyage._open_yard()
	var taken: Variant = data.get("contract", "")
	if taken is String:
		var id: String = taken
		voyage.contract = id if voyage.offers.has(id) else ""
	return voyage


## Whether this build can go on with a saved voyage. The demo only has its own river.
static func can_resume(data: Dictionary, full_game: bool) -> bool:
	if data.is_empty() or from_dict(data) == null:
		return false
	return full_game or RiverDefs.is_in_demo(saved_river(data))


## River index of a saved voyage, -1 when this build does not know the river.
static func saved_river(data: Dictionary) -> int:
	var raw: Variant = data.get("river", "")
	if raw is String:
		var id: String = raw
		return RiverDefs.index_of(id)
	return -1


func _finish_leg() -> void:
	last_result = leg.result()
	coins += last_result.total()
	earned += last_result.total()
	delivered += last_result.delivered
	loaded += last_result.loaded
	swims += last_result.swims
	synced += last_result.synced
	hull = leg.boat.hull
	contracts_done += 1 if last_result.contract_pay > 0 else 0
	contract = ""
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
