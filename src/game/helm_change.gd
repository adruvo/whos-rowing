class_name HelmChange
extends RefCounted
## What the game does when the crew gets another captain: the guest who takes the helm opens the
## scene again as the captain and goes on from the last picture it had, a captain who found a
## better boat of the same crew opens it again as a guest. Keeps the way back in the save, too.

var _game: Game
var _net: NetSession
var _is_due: bool = false


## is_captain: what this scene was opened as.
func _init(game: Game, net: NetSession, is_captain: bool) -> void:
	_game = game
	_net = net
	net.helm_taken.connect(func() -> void: _is_due = true)
	net.helm_lost.connect(func() -> void: _is_due = true)
	net.will_changed.connect(_keep_way_back)
	# It may have happened while this scene was opening.
	_is_due = net.is_active() and net.is_host() != is_captain
	_keep_way_back()


## Call every frame. Returns true when this scene is about to be left.
func step() -> bool:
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
		GameSession.hand_over(_net, _game.state, _game.snapshot())
		Events.toast_requested.emit("NET_YOU_ARE_CAPTAIN")
	SceneRouter.go_to_game()
	return true


## The captain who took over at the end of a voyage wants another one. False for a guest.
func cast_off_again() -> bool:
	if not _net.is_host():
		return false
	GameSession.start_host(_net, GameSession.river_index)
	GameSession.choose(_game.state_int("boat"), _game.state_int("difficulty"))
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
