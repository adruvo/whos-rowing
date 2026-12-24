class_name CrewNews
extends RefCounted
## What the players read about the crew's connections: a calm notice while this machine waits for
## the captain, finds its way back or looks for a new captain, and a line when somebody else goes,
## comes or is not heard.

var _net: NetSession
var _curtain: LoadCurtain
## Who was away in the last state, empty before the first one.
var _away: Array[bool] = []
var _term: int = 0
var _is_quiet: bool = false


func _init(net: NetSession, curtain: LoadCurtain) -> void:
	_net = net
	_curtain = curtain
	_term = net.term()
	if net.is_host():
		return
	net.seat_quiet.connect(_on_captain_quiet.bind(true))
	net.seat_heard.connect(_on_captain_quiet.bind(false))
	net.rejoining.connect(step)
	net.rejoined.connect(_on_rejoined)


## Call every frame: the captain may turn out to be gone at any time.
func step() -> void:
	if _net.is_host():
		return
	var words: String = ""
	if _net.is_captain_gone():
		words = _curtain.tr("NET_CAPTAIN_GONE").format({"name": _net.heir_name()})
	elif _net.is_rejoining():
		words = _curtain.tr("NET_REJOINING")
	elif _is_quiet:
		words = _curtain.tr("NET_HOST_QUIET")
	_curtain.set_notice(words)


func _on_captain_quiet(_slot: int, is_quiet: bool) -> void:
	_is_quiet = is_quiet
	step()


func _on_rejoined() -> void:
	_is_quiet = false
	step()
	# The will of a new captain comes right behind the roster.
	_tell_who_leads.call_deferred()


func _tell_who_leads() -> void:
	var is_new: bool = _term > 0 and _net.term() > _term
	_term = maxi(_term, _net.term())
	if is_new and not _net.roster.is_empty():
		var captain: String = str(_net.roster[_net.captain_slot()].get("name", ""))
		Events.toast_requested.emit(_curtain.tr("NET_NEW_CAPTAIN").format({"name": captain}))
	else:
		Events.toast_requested.emit("NET_REJOINED")


## Compares a new voyage state with the last one and tells what changed about the others.
func read(state: Dictionary, my_slot: int) -> void:
	var names: PackedStringArray = VoyageState.strings(state, "names")
	var now: Array[bool] = []
	for slot: int in names.size():
		now.append(VoyageState.is_set(state, "away", slot))
	for slot: int in now.size() if not _away.is_empty() else 0:
		var is_new: bool = slot >= _away.size()
		if slot == my_slot or (not is_new and now[slot] == _away[slot]):
			continue
		var key: String = "NET_PLAYER_JOINED" if is_new else "NET_PLAYER_BACK"
		if now[slot]:
			key = "NET_PLAYER_LOST" if _net.is_away(slot) else "NET_PLAYER_QUIET"
		Events.toast_requested.emit(_curtain.tr(key).format({"name": names[slot]}))
	_away = now
