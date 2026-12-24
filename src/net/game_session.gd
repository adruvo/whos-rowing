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
## The voyage a guest goes on with as the new captain, see hand_over. Empty otherwise.
static var handover: Dictionary = {}
## Seed of a new voyage, 0 picks one from the clock.
static var seed_value: int = 0
## Boat (HullDefs index) and DifficultyDefs.Level of a new voyage.
static var boat: int = 0
static var difficulty: int = DifficultyDefs.Level.NORMAL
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


## How the next new voyage is rowed: boat, difficulty, and the day for a daily river.
static func choose(hull: int, level: int, day: int = -1) -> void:
	boat = clampi(hull, 0, HullDefs.count() - 1)
	difficulty = DifficultyDefs.clamp_level(level)
	daily = day


static func start_host(session: NetSession, river: int, resume_data: Dictionary = {}) -> void:
	mode = Mode.HOST
	net = session
	river_index = river
	resume = resume_data


static func start_client(session: NetSession) -> void:
	mode = Mode.CLIENT
	net = session
	resume = {}


## This player has the helm of a crew that is under way: goes on with what a guest knows, the last
## state and the last picture.
static func hand_over(session: NetSession, state: Dictionary, picture: LegSnapshot) -> void:
	start_host(session, VoyageState.number(state, "river"), VoyageState.dictionary(state, "save"))
	var on_leg: bool = VoyageState.number(state, "phase") == VoyageSim.Phase.LEG
	handover = {"on_leg": on_leg, "picture": picture}


## Closes the network session, if any, and goes back to solo defaults.
static func leave() -> void:
	if net != null:
		net.close()
	net = null
	mode = Mode.SOLO
	resume = {}
	handover = {}
	pending_state = {}
	muted.clear()


## The saved voyage to continue, taken once; null without one. limit: legs of the demo.
static func take_resume(limit: int) -> VoyageSim:
	if resume.is_empty():
		return null
	var saved: VoyageSim
	if handover.is_empty():
		saved = VoyageSim.from_dict(resume, player_count(), limit)
	else:
		var picture: LegSnapshot = handover["picture"]
		var on_leg: bool = handover["on_leg"]
		saved = VoyageSim.handed_over(resume, player_count(), limit, on_leg, picture)
		# Whoever has not found the new captain yet is away and a duck rows.
		for slot: int in player_count() if saved != null else 0:
			saved.set_away(slot, net.is_away(slot))
	resume = {}
	handover = {}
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
	return VoyageSim.create(
		river_index, player_count(), seed_now & 0x7FFFFFFF, limit, boat, difficulty, daily, full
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
	return net.my_slot if net != null and mode == Mode.CLIENT else 0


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
