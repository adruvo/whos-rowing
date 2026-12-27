class_name VoyageSim
extends RefCounted
## A whole voyage: several legs down one river with a shop between them. Coins, hull
## damage and bought parts carry from leg to leg and are gone when the voyage ends.
## The host owns one of these; clients only see its state.

enum Phase { LEG, RESULT, SHOP, ENDED }

## How long a crew waits for the last ones: with the pay slip once somebody is done, in the
## boatyard once half of the crew is. Whoever buys something then gets time to look at it.
const SLIP_PATIENCE: float = 5.0
const YARD_PATIENCE: float = 15.0
const BUYER_PATIENCE: float = 8.0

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
## The two kits and what else the yard sold (ShopCatalog id) to steps.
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
## What each player did on the last finished leg and on the whole voyage (CrewAwards).
## Not saved: a voyage continued another day counts from there on.
var leg_crew: CrewLog = CrewLog.new()
var voyage_crew: CrewLog = CrewLog.new()
## HullDefs index of the boat.
var boat_type: int = 0
## The stage of the season (StageDefs), NONE for a voyage without the map, and the seals it has earned.
var stage: int = StageDefs.NONE
var seals: int = 0
var difficulty: int = DifficultyDefs.Level.NORMAL
## Day number of a daily river (DailyDefs.day_of), -1 for an ordinary voyage.
var day: int = -1
## DailyDefs twist of a daily river, "" for none.
var twist: String = ""
## Lifetime stat counters this voyage adds up (LegSim.tally of every leg).
var tally: Dictionary = {}
## Purchases in the boatyard so far, and who bought what last, so the crew hears of it.
## Not saved.
var buys: int = 0
var last_buyer: int = 0
var last_bought: String = ""
## Errands, the river court and the bucket.
var fault: WhoseFault = WhoseFault.new()
## How each kind of trouble parted from this crew (TroubleRecord.Mood by TroubleDefs id): they come
## back and remember.
var moods: Dictionary = {}
## Seconds until the crew moves on without those who are not ready, -1 while nobody hurries them.
var hurry: float = -1.0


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


## A voyage with a chosen boat and difficulty. day >= 0 makes it the daily river of that
## day: river, seed and twist come from the date and the voyage is DailyDefs.LEGS long.
static func create(
	new_river_index: int,
	players: int,
	new_seed: int,
	leg_limit: int = 0,
	hull: int = 0,
	level: int = DifficultyDefs.Level.NORMAL,
	daily: int = -1,
	full_game: bool = true,
	kits: PackedStringArray = PackedStringArray()
) -> VoyageSim:
	var river: int = new_river_index
	var seed_value: int = new_seed
	var limit: int = leg_limit
	if daily >= 0:
		river = DailyDefs.river_of(daily, full_game)
		seed_value = DailyDefs.seed_of(daily)
		limit = DailyDefs.LEGS if limit <= 0 else mini(limit, DailyDefs.LEGS)
	var voyage: VoyageSim = VoyageSim.new(river, players, seed_value, limit, false)
	voyage.boat_type = clampi(hull, 0, HullDefs.count() - 1)
	voyage.difficulty = DifficultyDefs.clamp_level(level)
	if daily >= 0:
		voyage.day = daily
		voyage.twist = DailyDefs.twist_of(daily)
		# Short by design, cut only when the demo allows fewer legs.
		voyage.demo_capped = leg_limit > 0 and leg_limit < DailyDefs.LEGS
		# The daily river is the same for every crew: the plain boat, the normal river.
		voyage.boat_type = 0
		voyage.difficulty = DifficultyDefs.Level.NORMAL
	voyage.upgrades = KitDefs.pack(KitDefs.of_day(daily) if daily >= 0 else kits)
	voyage.start_leg()
	return voyage


## A stage of the season: two legs of its river, the client's wish as the contract of both.
static func on_stage(
	new_stage: int,
	players: int,
	new_seed: int,
	hull: int = 0,
	level: int = DifficultyDefs.Level.NORMAL,
	kits: PackedStringArray = PackedStringArray()
) -> VoyageSim:
	var voyage: VoyageSim = VoyageSim.new(StageDefs.river(new_stage), players, new_seed, 0, false)
	voyage.boat_type = clampi(hull, 0, HullDefs.count() - 1)
	voyage.difficulty = DifficultyDefs.clamp_level(level)
	voyage._enter_stage(new_stage)
	voyage.upgrades = KitDefs.pack(StageDefs.kits(new_stage, kits))
	voyage.start_leg()
	return voyage


func _enter_stage(new_stage: int) -> void:
	stage = new_stage
	leg_total = StageDefs.last_leg(stage) + 1
	leg_index = StageDefs.first_leg(stage)
	demo_capped = false


func spec_for(players: int) -> BoatSpec:
	return BoatSpec.from_upgrades(upgrades, players, boat_type, difficulty)


## True when the arrows on the water show where the boat goes.
func has_arrows() -> bool:
	return DifficultyDefs.has_arrows(difficulty) and not DailyDefs.hides_arrows(twist)


func is_daily() -> bool:
	return day >= 0


## A new voyage of people who have met before.
func remember(saved: Dictionary) -> void:
	moods = TroubleDefs.moods_to(TroubleDefs.moods_from(saved))
	if leg != null:
		leg.troubles.memory = TroubleDefs.moods_from(moods)


func start_leg() -> void:
	var river: River = RiverGen.generate(river_index, leg_index, seed_value, stage)
	var rng: SimRng = SimRng.new(RiverGen.leg_seed(river_index, leg_index, seed_value) + 1)
	var spec: BoatSpec = spec_for(player_count)
	var types: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = DailyDefs.weights(twist)
	if StageDefs.is_stage(stage):
		weights = StageDefs.weights(stage)
		contract = StageDefs.wish(stage)
	if weights.is_empty() and DifficultyDefs.is_alive(difficulty):
		weights = DailyDefs.weights("zoo")
	if weights.is_empty():
		weights = CrateDefs.weights(river_index, leg_index)
	for index: int in RiverDefs.crate_count(leg_index, player_count):
		types.append(rng.weighted_index(weights))
	# The client's crates stand first in line, next to the boat.
	for index: int in mini(ContractDefs.extra_count(contract), types.size()):
		types[index] = ContractDefs.extra_type(contract)
	KitRules.new(spec.kits).bring(types, rng)
	leg = LegSim.new(river, spec, player_count, types, rng, hull)
	leg.contract = contract
	leg.troubles.memory = TroubleDefs.moods_from(moods)
	leg.difficulty = difficulty
	leg.dock_ticks_left = DifficultyDefs.dock_seconds(difficulty) * LegSim.TICKS_PER_SECOND
	offers = PackedStringArray()
	for slot: int in player_count:
		if away[slot] == 1:
			leg.set_away(slot, true)
	fault.begin_leg(leg, leg_index, away)
	phase = Phase.LEG
	ready.fill(0)


## The leg after the saved one, only to have something to draw behind the boatyard.
func preview_leg() -> LegSim:
	var river: River = RiverGen.generate(river_index, leg_index, seed_value, stage)
	var spec: BoatSpec = spec_for(player_count)
	return LegSim.new(river, spec, player_count, PackedInt32Array(), SimRng.new(1))


func step(inputs: Array[PlayerInput]) -> void:
	if phase != Phase.LEG or leg == null:
		return
	leg.step(inputs)
	fault.watch(leg)
	if leg.is_done():
		_finish_leg()


## Between two legs, once per frame. Returns true when the crew has to hear of it: somebody is
## waited for from now on, or the voyage moved on without them.
func wait(delta: float) -> bool:
	if fault.is_sitting():
		return fault.step_court(delta)
	if phase != Phase.RESULT and phase != Phase.SHOP:
		return false
	var here: int = away.count(0)
	var done: int = 0
	for slot: int in player_count:
		done += 1 if away[slot] == 0 and ready[slot] == 1 else 0
	var is_enough: bool = done > 0 if phase == Phase.RESULT else done * 2 >= here
	if here < 2 or not is_enough:
		hurry = -1.0
		return false
	if hurry < 0.0:
		hurry = SLIP_PATIENCE if phase == Phase.RESULT else YARD_PATIENCE
		return true
	hurry -= delta
	if hurry > 0.0:
		return false
	_move_on()
	return true


func level(id: String) -> int:
	var raw: Variant = upgrades.get(id, 0)
	if raw is int or raw is float:
		var number: float = raw
		return int(number)
	return 0


func hull_max() -> float:
	return spec_for(player_count).hull_max


func hull_now() -> float:
	return hull_max() if hull < 0.0 else minf(hull, hull_max())


func is_last_leg() -> bool:
	return leg_index + 1 >= leg_total


## The leg rowed next, or right now, counted from 1.
func next_leg() -> int:
	return leg_index + (1 if phase == Phase.LEG else 2)


## Why the item cannot be bought right now ("" = it can). A translation key.
func blocked_reason(id: String) -> String:
	if phase != Phase.SHOP:
		return "SHOP_CLOSED"
	var free: int = BoatSpec.free_seats(player_count)
	return ShopCatalog.blocked_reason(id, level(id), coins, hull_max() - hull_now(), free)


## Buys an item in the shop for the player in slot. Returns "" on success, else the reason
## as a translation key.
func buy(id: String, slot: int = 0) -> String:
	var reason: String = blocked_reason(id)
	if not reason.is_empty():
		return reason
	coins -= ShopCatalog.cost(id, level(id))
	buys += 1
	last_buyer = clampi(slot, 0, BoatSpec.MAX_SEATS - 1)
	last_bought = id
	_give_time()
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
	_give_time()
	return ""


func _give_time() -> void:
	if hurry >= 0.0:
		hurry = maxf(hurry, BUYER_PATIENCE)


## A new player comes aboard, at any time. Returns the slot, -1 when the boat is full.
func add_player() -> int:
	if player_count >= BoatSpec.MAX_SEATS or phase == Phase.ENDED:
		return -1
	var slot: int = player_count
	if phase == Phase.LEG and leg != null:
		if leg.add_player(spec_for(player_count + 1)) < 0:
			return -1
	player_count += 1
	ready.append(0)
	away.append(0)
	fault.add_player(slot)
	return slot


## The player behind a slot dropped out or is back. The voyage goes on either way.
func set_away(slot: int, is_away: bool) -> void:
	if slot < 0 or slot >= player_count or (away[slot] == 1) == is_away:
		return
	away[slot] = 1 if is_away else 0
	fault.set_away(slot, is_away)
	if phase == Phase.LEG and leg != null:
		leg.set_away(slot, is_away)
	elif is_away:
		_move_on_if_ready()


## Passes a call of a player on to the ducks.
func hear(slot: int, call: int) -> void:
	if phase == Phase.LEG and leg != null:
		fault.heard(slot, call, leg)
		leg.hear(slot, call)


## A player is done with the result or the shop. When everyone is, the voyage moves on.
## After the end it means "one more": see is_everyone_ready().
## for_phase: the phase the player was looking at. A second click on the pay slip that is still on
## its way when the boatyard opens must not leave the yard. -1: the phase of now.
func set_ready(slot: int, for_phase: int = -1) -> void:
	if slot < 0 or slot >= ready.size() or phase == Phase.LEG:
		return
	if for_phase >= 0 and for_phase != phase:
		return
	if fault.is_sitting():
		fault.court.skip(slot)
		return
	ready[slot] = 1
	_move_on_if_ready()


## True when nobody who is here has to be waited for.
func is_everyone_ready() -> bool:
	var here: int = 0
	for slot: int in player_count:
		if away[slot] == 1:
			continue
		here += 1
		if ready[slot] == 0:
			return false
	return here > 0


func _move_on_if_ready() -> void:
	if fault.is_sitting():
		return
	if (phase == Phase.RESULT or phase == Phase.SHOP) and is_everyone_ready():
		_move_on()


func _move_on() -> void:
	hurry = -1.0
	ready.fill(0)
	if phase == Phase.RESULT:
		_open_yard()
	else:
		leg_index += 1
		start_leg()


func _open_yard() -> void:
	phase = Phase.SHOP
	# The yard patches the worst holes for free: a bad leg must not doom the next one.
	hull = maxf(hull_now(), hull_max() * DifficultyDefs.yard_hull(difficulty))
	contract = StageDefs.wish(stage)
	if stage == StageDefs.NONE:
		offers = ContractDefs.offers(river_index, leg_index + 1, seed_value)


## State worth saving. Taken in the yard the voyage goes on there; taken on the river it goes on in
## the yard before this leg, and on the first leg (leg -1) at the start of the voyage.
func to_dict() -> Dictionary:
	return {
		"river": RiverDefs.IDS[river_index],
		"seed": seed_value,
		"leg": leg_index - 1 if phase == Phase.LEG else leg_index,
		"legs": leg_total,
		"coins": coins,
		"hull": hull,
		"upgrades": upgrades.duplicate(),
		"has_kits": true,
		"earned": earned,
		"delivered": delivered,
		"loaded": loaded,
		"swims": swims,
		"synced": synced,
		"contracts": contracts_done,
		"contract": contract if phase == Phase.SHOP or phase == Phase.LEG else "",
		"last": last_result.to_dict(),
		"boat": HullDefs.id_at(boat_type),
		"difficulty": DifficultyDefs.IDS[difficulty],
		"stage": StageDefs.IDS[stage] if StageDefs.is_stage(stage) else "",
		"seals": seals,
		"day": day,
		"twist": twist,
		"tally": tally.duplicate(),
		"fault": fault.to_dict(),
		"moods": moods.duplicate(),
	}


## Rebuilds a voyage in the shop phase, or on its first leg when it never reached a yard. Returns
## null for unusable data.
static func from_dict(data: Dictionary, players: int = 1, leg_limit: int = 0) -> VoyageSim:
	if not data.has("seed") or not data.has("leg"):
		return null
	var river: int = saved_river(data)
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
	var raw_twist: Variant = data.get("twist", "")
	if raw_twist is String and voyage.day >= 0:
		var saved_twist: String = raw_twist
		voyage.twist = saved_twist if DailyDefs.is_twist(saved_twist) else ""
	var raw_boat: Variant = data.get("boat", "")
	if raw_boat is String:
		var boat_id: String = raw_boat
		voyage.boat_type = HullDefs.index_of(boat_id)
	var raw_level: Variant = data.get("difficulty", "")
	if raw_level is String:
		var level_id: String = raw_level
		voyage.difficulty = DifficultyDefs.index_of(level_id)
	var raw_tally: Variant = data.get("tally", {})
	if raw_tally is Dictionary:
		var saved_tally: Dictionary = raw_tally
		for key: Variant in saved_tally:
			if key is String:
				var stat: String = key
				voyage.tally[stat] = maxi(Loose.number(saved_tally, stat), 0)
	var raw_fault: Variant = data.get("fault", {})
	if raw_fault is Dictionary:
		var saved_fault: Dictionary = raw_fault
		voyage.fault.from_dict(saved_fault)
	var place: int = StageDefs.index_of(str(data.get("stage", "")))
	if place >= 0 and voyage.day < 0 and StageDefs.river(place) == river:
		voyage._enter_stage(place)
		voyage.seals = Loose.number(data, "seals") & 7
	var first: int = StageDefs.first_leg(voyage.stage)
	voyage.leg_index = clampi(Loose.number(data, "leg"), first, voyage.leg_total - 1)
	var raw_moods: Variant = data.get("moods", {})
	if raw_moods is Dictionary:
		var saved_moods: Dictionary = raw_moods
		voyage.moods = TroubleDefs.moods_to(TroubleDefs.moods_from(saved_moods))
	var is_first: bool = Loose.number(data, "leg") < first
	if voyage.is_last_leg() and not is_first:
		return null
	voyage.coins = maxi(Loose.number(data, "coins"), 0)
	var raw_hull: Variant = data.get("hull", -1.0)
	if raw_hull is float or raw_hull is int:
		voyage.hull = raw_hull
	var raw_upgrades: Variant = data.get("upgrades", {})
	if raw_upgrades is Dictionary:
		var saved: Dictionary = raw_upgrades
		voyage._unpack(saved, data.has("has_kits"))
	voyage.earned = Loose.number(data, "earned")
	voyage.delivered = Loose.number(data, "delivered")
	voyage.loaded = Loose.number(data, "loaded")
	voyage.swims = Loose.number(data, "swims")
	voyage.synced = Loose.number(data, "synced")
	var raw_last: Variant = data.get("last", {})
	if raw_last is Dictionary:
		var last: Dictionary = raw_last
		voyage.last_result = LegResult.from_dict(last)
	voyage.contracts_done = Loose.number(data, "contracts")
	if is_first:
		voyage.start_leg()
		return voyage
	voyage._open_yard()
	var taken: Variant = data.get("contract", "")
	if taken is String:
		var id: String = taken
		voyage.contract = id if voyage.offers.has(id) else ""
	return voyage


## The kits of a saved voyage. One from before there were kits gets their worth (KitDefs.from_old).
func _unpack(saved: Dictionary, has_kits: bool) -> void:
	if not has_kits:
		var worth: Dictionary = KitDefs.from_old(saved)
		saved = worth["upgrades"]
		coins += Loose.number(worth, "coins")
	for id: String in ShopCatalog.IDS:
		if saved.has(id):
			upgrades[id] = clampi(Loose.number(saved, id), 0, maxi(ShopCatalog.max_level(id), 1))


## The voyage goes on under a new captain, where it was: in the yard, or on the leg everybody was
## on (on_leg) and there at the last picture. Null for unusable data.
static func handed_over(
	data: Dictionary, players: int, leg_limit: int, on_leg: bool, picture: LegSnapshot
) -> VoyageSim:
	var voyage: VoyageSim = from_dict(data, players, leg_limit)
	if voyage == null or not on_leg:
		return voyage
	if voyage.phase == Phase.SHOP:
		voyage.leg_index += 1
		voyage.start_leg()
	if picture != null and picture.leg == voyage.leg_index:
		LegResume.apply(voyage.leg, picture)
	return voyage


## Whether this build can go on with a saved voyage. The demo only has its own river.
static func can_resume(data: Dictionary, full_game: bool) -> bool:
	if data.is_empty() or from_dict(data) == null:
		return false
	return full_game or RiverDefs.is_in_demo(saved_river(data))


## River index of a saved voyage, -1 when this build does not know the river.
static func saved_river(data: Dictionary) -> int:
	return RiverDefs.saved_in(data)


## Adds counters to the tally. Keys in AchievementDefs.MAX_STATS keep the highest value.
func add_tally(counts: Dictionary) -> void:
	for key: Variant in counts:
		if not key is String:
			continue
		var name: String = key
		var value: int = Loose.number(counts, name)
		if AchievementDefs.MAX_STATS.has(name):
			tally[name] = maxi(Loose.number(tally, name), value)
		else:
			tally[name] = Loose.number(tally, name) + value


func _finish_leg() -> void:
	last_result = leg.result()
	coins += last_result.total()
	earned += last_result.total()
	delivered += last_result.delivered
	loaded += last_result.loaded
	swims += last_result.swims
	synced += last_result.synced
	leg_crew = leg.crew_log
	voyage_crew.merge(leg.crew_log)
	hull = leg.boat.hull
	moods = TroubleDefs.moods_to(leg.troubles.memory)
	contracts_done += 1 if last_result.contract_pay > 0 else 0
	add_tally(leg.tally())
	if last_result.contract_pay > 0:
		add_tally({"contract_" + last_result.contract: 1})
	contract = ""
	if last_result.is_success():
		seals |= StageRules.seals(leg)
	ready.fill(0)
	fault.end_leg(last_result.is_success(), away)
	if not last_result.is_success():
		phase = Phase.ENDED
		won = false
	elif is_last_leg():
		phase = Phase.ENDED
		won = StageRules.is_big_beaten(leg)
		seals |= StageDefs.ARRIVED if won and StageDefs.is_stage(stage) else 0
	else:
		phase = Phase.RESULT
