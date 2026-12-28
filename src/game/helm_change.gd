class_name HelmChange
extends RefCounted
## What the game does when the crew gets another captain: the guest who takes the helm rows on in
## the same scene, with the leg its Caretaker has kept going, and pilots hold the oars of the others
## until they are here. A captain who found a better boat of the same crew opens the scene again as
## a guest. Keeps the way back in the save, too.

## So long somebody has to find the new captain before a duck takes the oar.
const GRACE_MSEC: int = 6000

var _game: Game
var _net: NetSession
var _is_due: bool = false
## Seat of the last captain this guest saw.
var _captain: int = 0
## Slots whose people are still on their way, and until when a pilot rows for them.
var _expected: Dictionary[int, int] = {}


## is_captain: what this scene was opened as.
func _init(game: Game, net: NetSession, is_captain: bool) -> void:
	_game = game
	_net = net
	# Methods and no lambdas: a lambda in a signal of the session would hold this object, this object
	# holds the session, and neither would ever go away.
	net.helm_taken.connect(_on_helm)
	net.helm_lost.connect(_on_helm)
	net.will_changed.connect(_keep_way_back)
	game.seat_relieved.connect(relieve)
	# It may have happened while this scene was opening.
	_is_due = net.is_active() and net.is_host() != is_captain
	_keep_way_back()


func _on_helm() -> void:
	_is_due = true


## Call every frame. Returns true when this scene is about to be left.
func step() -> bool:
	if not _net.is_host() and _net.is_joined() and not _net.is_rejoining():
		_captain = _net.captain_slot()
	_wait_for_the_others(Time.get_ticks_msec())
	if not _is_due or SceneRouter.is_transitioning:
		return false
	_is_due = false
	if not _net.is_host():
		_game.voyage = null
		GameSession.start_client(_net)
		Events.toast_requested.emit("NET_BACK_AS_GUEST")
	elif _game.state_int("phase") == VoyageSim.Phase.ENDED:
		# Nobody rows: the crew stays at the end of its voyage until the captain wants another.
		GameSession.mode = GameSession.Mode.HOST
		_net.roster_changed.connect(_tell_end)
		_tell_end()
		Events.toast_requested.emit("NET_YOU_ARE_CAPTAIN")
		return false
	else:
		var is_mine: bool = _take_over()
		Events.toast_requested.emit("NET_YOU_ARE_CAPTAIN")
		if is_mine:
			return false
	SceneRouter.go_to_game()
	return true


## Somebody holds the own oar again.
func relieve(slot: int) -> void:
	if _expected.erase(slot):
		_game.pilots.erase(slot)


func _take_over() -> bool:
	var state: Dictionary = _game.state
	var saved: Dictionary = VoyageState.dictionary(state, "save")
	GameSession.start_host(_net, VoyageState.number(state, "river"), saved)
	var keeper: Caretaker = _game.guest_view().caretaker if _game.guest_view() != null else null
	var voyage: VoyageSim = keeper.hand_over() if keeper != null else null
	var on_leg: bool = VoyageState.number(state, "phase") == VoyageSim.Phase.LEG
	if voyage == null or not on_leg:
		voyage = VoyageSim.handed_over(
			saved, _net.player_count(), Game.leg_limit(), on_leg, _game.snapshot()
		)
	if voyage == null or keeper == null:
		return false
	GameSession.resume = {}
	var me: int = _net.my_slot
	for slot: int in voyage.player_count:
		var is_gone: bool = slot == _captain or VoyageState.is_set(state, "away", slot)
		voyage.set_away(slot, is_gone and slot != me)
		if is_gone or slot == me:
			continue
		_expected[slot] = Time.get_ticks_msec() + GRACE_MSEC
		_game.pilots[slot] = keeper.pilots.get(slot, AutoPilot.new(slot, 3 + slot))
	_game.curtain.set_notice("")
	_game.become_captain(voyage)
	return true


func _wait_for_the_others(now: int) -> void:
	for slot: int in _expected.keys():
		if now > _expected[slot]:
			relieve(slot)
			_game.empty_seat(slot)


## The captain who took over at the end of a voyage wants another one. False for a guest.
func cast_off_again() -> bool:
	if not _net.is_host():
		return false
	GameSession.start_host(_net, GameSession.river_index)
	var kits: PackedStringArray = KitDefs.packed(VoyageState.dictionary(_game.state, "upgrades"))
	GameSession.choose(
		_game.state_int("boat"),
		_game.state_int("difficulty"),
		-1,
		kits,
		VoyageState.picked(_game.state) if GameSession.stage < 0 else GameSession.stage
	)
	SceneRouter.go_to_game()
	return true


## Who is still here, for the end panels of the others.
func _tell_end() -> void:
	var state: Dictionary = _game.state.duplicate()
	var looks: Array[Array] = GameSession.crew_looks(
		_net.player_count(), SaveProfile.hat(Save.data)
	)
	var away: Array = []
	for slot: int in _net.player_count():
		away.append(1 if _net.is_away(slot) else 0)
	state["hats"] = looks[0]
	state["names"] = looks[1]
	state["away"] = away
	state["players"] = away.size()
	_net.send_voyage(state)
	_game.show_state(state)


func _keep_way_back() -> void:
	var way: Dictionary = _net.way_back()
	if not way.is_empty() and way != SaveProfile.last_crew(Save.data):
		SaveProfile.set_last_crew(Save.data, way)
		Save.save_game()
