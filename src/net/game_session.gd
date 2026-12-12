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
## First voyage state a guest got in the lobby, shown by the game scene when it opens.
static var pending_state: Dictionary = {}


static func start_solo(river: int, resume_data: Dictionary = {}) -> void:
	leave()
	mode = Mode.SOLO
	river_index = river
	resume = resume_data


static func start_host(session: NetSession, river: int) -> void:
	mode = Mode.HOST
	net = session
	river_index = river
	resume = {}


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


static func player_count() -> int:
	return net.player_count() if net != null and mode != Mode.SOLO else 1


static func my_slot() -> int:
	return net.my_slot if net != null and mode == Mode.CLIENT else 0
