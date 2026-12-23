class_name CrewNews
extends RefCounted
## What the players read about the crew's connections: a calm notice while this machine waits for
## the captain or finds its way back, and a line when somebody else goes, comes or is not heard.

var _net: NetSession
var _curtain: LoadCurtain
## Who was away in the last state, empty before the first one.
var _away: Array[bool] = []


func _init(net: NetSession, curtain: LoadCurtain) -> void:
	_net = net
	_curtain = curtain
	if net.is_host():
		return
	net.seat_quiet.connect(
		func(_slot: int) -> void: _curtain.set_notice(_curtain.tr("NET_HOST_QUIET"))
	)
	net.seat_heard.connect(func(_slot: int) -> void: _curtain.set_notice(""))
	net.rejoining.connect(func() -> void: _curtain.set_notice(_curtain.tr("NET_REJOINING")))
	net.rejoined.connect(_on_rejoined)


func _on_rejoined() -> void:
	_curtain.set_notice("")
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
