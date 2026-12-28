class_name GameSession
extends RefCounted
## What the next game scene should run: a solo voyage, a hosted crew or a joined crew.
## Lives in static variables so it survives the scene change from the menu.

enum Mode { SOLO, HOST, CLIENT }

static var mode: Mode = Mode.SOLO
static var net: NetSession = null
static var river_index: int = 0
## Saved voyage to continue (VoyageSim.to_dict), empty for a new one.
static var resume: Dictionary = {}
## Seed of a new voyage, 0 picks one from the clock.
static var seed_value: int = 0
## Boat (HullDefs index) and DifficultyDefs.Level of a new voyage.
static var boat: int = 0
static var difficulty: int = DifficultyDefs.Level.NORMAL
## The stage of the season to row or the open river (StageDefs), NONE for a voyage without the map.
static var stage: int = StageDefs.NONE
## The two kits of a new voyage (KitDefs.IDS).
static var kits: PackedStringArray = KitDefs.FIRST
## What the harbour of the captain has opened (Harbour.bits).
static var gifts: int = Harbour.LETTERS
## What the captain has met on the open river (Season.met).
static var met: PackedInt32Array = PackedInt32Array()
## Stretches since that crew met something new.
static var dry: int = 0
## Day of the daily river to row (DailyDefs.day_of), -1 for an ordinary voyage.
static var daily: int = -1
## First voyage state a guest got in the lobby, shown by the game scene when it opens.
static var pending_state: Dictionary = {}
## Names of crew members whose calls and voice are not played here, until the crew parts.
static var muted: Dictionary[String, bool] = {}


static func start_solo(river: int, resume_data: Dictionary = {}) -> void:
	leave()
	mode = Mode.SOLO
	river_index = river
	resume = resume_data
	daily = -1


## How the next new voyage is rowed: boat, difficulty, the day for a daily river, the kits, and the
## stage of the season.
static func choose(
	hull: int,
	level: int,
	day: int = -1,
	new_kits: PackedStringArray = PackedStringArray(),
	new_stage: int = StageDefs.NONE
) -> void:
	kits = KitDefs.pair(new_kits)
	boat = clampi(hull, 0, HullDefs.count() - 1)
	difficulty = DifficultyDefs.clamp_level(level)
	daily = day
	stage = new_stage if day < 0 else StageDefs.NONE


static func start_host(session: NetSession, river: int, resume_data: Dictionary = {}) -> void:
	mode = Mode.HOST
	net = session
	river_index = river
	resume = resume_data


static func start_client(session: NetSession) -> void:
	mode = Mode.CLIENT
	net = session
	resume = {}


## Closes the network session, if any, and goes back to solo defaults.
static func leave() -> void:
	if net != null:
		net.close()
	net = null
	mode = Mode.SOLO
	resume = {}
	pending_state = {}
	muted.clear()


## The saved voyage to continue, taken once; null without one. limit: legs of the demo.
static func take_resume(limit: int) -> VoyageSim:
	if resume.is_empty():
		return null
	var saved: VoyageSim = VoyageSim.from_dict(resume, player_count(), limit)
	resume = {}
	return saved


## Hats and names of the crew in slot order, for VoyageState. own_hat: of somebody alone.
static func crew_looks(players: int, own_hat: String) -> Array[Array]:
	var hats: Array = []
	var names: Array = []
	for slot: int in players:
		hats.append(hat_of(slot, own_hat))
		names.append(name_of(slot))
	return [hats, names]


## A new voyage as chosen: a seed of 0 takes one from the clock. full: the full game is owned.
static func new_voyage(limit: int, full: bool) -> VoyageSim:
	var seed_now: int = seed_value
	if seed_now == 0:
		seed_now = int(Time.get_unix_time_from_system()) ^ (Time.get_ticks_usec() << 8)
	if StageDefs.is_open_water(stage) and daily < 0:
		var now: int = int(Time.get_unix_time_from_system())
		var week: int = OpenRun.week_of(now) if stage == StageDefs.OPEN_WEEK else OpenRun.NO_WEEK
		return OpenWater.voyage(
			player_count(), seed_now & 0x7FFFFFFF, week, met, boat, kits, gifts, dry
		)
	if StageDefs.is_stage(stage) and daily < 0:
		return VoyageSim.on_stage(
			stage, player_count(), seed_now & 0x7FFFFFFF, boat, difficulty, kits, gifts
		)
	return VoyageSim.create(
		river_index,
		player_count(),
		seed_now & 0x7FFFFFFF,
		limit,
		boat,
		difficulty,
		daily,
		full,
		kits,
		gifts
	)


## Somebody else of the crew is here right now.
static func has_company() -> bool:
	for slot: int in net.player_count() if net != null else 0:
		if slot != my_slot() and not net.is_away(slot):
			return true
	return false


static func player_count() -> int:
	return net.player_count() if net != null and mode != Mode.SOLO else 1


static func my_slot() -> int:
	return net.my_slot if net != null and mode != Mode.SOLO else 0


## Name of a crew member, "" when nobody sits there.
static func name_of(slot: int) -> String:
	if net == null or slot < 0 or slot >= net.roster.size():
		return ""
	return str(net.roster[slot].get("name", ""))


## The HatDefs id the player in slot wears, fallback without a crew (solo).
static func hat_of(slot: int, fallback: String) -> String:
	if net != null and mode != Mode.SOLO and slot >= 0 and slot < net.roster.size():
		var raw: Variant = net.roster[slot].get("hat", 0)
		if raw is int:
			var index: int = raw
			return HatDefs.IDS[clampi(index, 0, HatDefs.count() - 1)]
	return fallback


static func is_muted(slot: int) -> bool:
	return muted.get(name_of(slot), false)


static func set_muted(slot: int, quiet: bool) -> void:
	if not name_of(slot).is_empty():
		muted[name_of(slot)] = quiet
