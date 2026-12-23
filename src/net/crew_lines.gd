class_name CrewLines
extends RefCounted
## The connections under a NetSession: sends and reads their packets and knows which peers can
## still be sent to, who went quiet, who is lost and which connections are to be cut. Nothing may
## be sent to a peer that is gone, and it is gone from the moment the transport says so, even when
## its last packets still wait.

## Nothing was heard of a peer for a while, or it is heard again. The connection holds.
signal quiet_changed(peer_id: int, is_quiet: bool)

## Round trips and silences.
var watch: LinkWatch = LinkWatch.new()
## Simulated bad connection, for tests and tools. Null in real games.
var conditions: NetConditions
var bytes_sent: int = 0
var bytes_received: int = 0

var _peer: MultiplayerPeer
var _open: Dictionary[int, bool] = {}
## Peers the transport lost during its poll.
var _gone: PackedInt32Array = PackedInt32Array()
var _quiet: Dictionary[int, bool] = {}
## Connections that will be cut, and when.
var _cut_at: Dictionary[int, int] = {}


## The lines of a new connection, null for none.
func use(peer: MultiplayerPeer) -> void:
	_peer = peer
	watch.clear()
	_open.clear()
	_gone.clear()
	_quiet.clear()
	_cut_at.clear()
	# What is still on its way belongs to the old connection: an old roster looked like a seat.
	if conditions != null:
		conditions.clear()


func open(peer_id: int) -> void:
	if not _open.has(peer_id):
		_open[peer_id] = true
		NetTransport.be_patient(_peer, peer_id)


func is_open(peer_id: int) -> bool:
	return _open.has(peer_id)


func is_quiet(peer_id: int) -> bool:
	return _quiet.has(peer_id)


## Called by the transport in the middle of its poll. When several peers are lost at once the
## others are not told of the first one before all are known: see take_gone().
func lose(peer_id: int) -> void:
	_open.erase(peer_id)
	_gone.append(peer_id)


## The peers lost during the last poll, once.
func take_gone() -> PackedInt32Array:
	var gone: PackedInt32Array = _gone
	_gone = PackedInt32Array()
	for peer_id: int in gone:
		forget(peer_id)
	return gone


## Nothing goes to this peer or comes from it any more.
func forget(peer_id: int) -> void:
	_open.erase(peer_id)
	_quiet.erase(peer_id)
	_cut_at.erase(peer_id)
	watch.forget(peer_id)
	if conditions != null:
		conditions.forget(peer_id)


func send(target: int, type: NetWire.Message, body: PackedByteArray) -> void:
	if _open.has(target):
		bytes_sent += NetWire.put(_peer, target, type, body)


## Everything that arrived, as {"from": int, "bytes": PackedByteArray}, in order.
func read() -> Array[Dictionary]:
	var packets: Array[Dictionary] = []
	while _peer != null and _peer.get_available_packet_count() > 0:
		var from: int = _peer.get_packet_peer()
		var bytes: PackedByteArray = _peer.get_packet()
		bytes_received += bytes.size()
		if not bytes.is_empty() and _open.has(from):
			packets.append({"from": from, "bytes": bytes})
	if conditions == null:
		return packets
	var now: float = float(Time.get_ticks_usec()) / 1000.0
	conditions.hold_all(packets, now)
	return conditions.take_due(now)


func cut(peer_id: int) -> void:
	if _open.has(peer_id):
		NetTransport.let_go(_peer, peer_id)
	forget(peer_id)


func cut_later(peer_id: int, at_msec: int) -> void:
	_cut_at[peer_id] = at_msec


## A connection that was to be cut may stay.
func keep(peer_id: int) -> void:
	_cut_at.erase(peer_id)


## Call every frame. Cuts what is due, tells who went quiet and returns who is lost.
func step(now: int) -> PackedInt32Array:
	var lost: PackedInt32Array = watch.step(now)
	for peer_id: int in _cut_at.keys():
		if now >= _cut_at[peer_id]:
			cut(peer_id)
	var silent: PackedInt32Array = watch.quiet(now)
	for peer_id: int in silent:
		if not _quiet.has(peer_id) and not lost.has(peer_id):
			_quiet[peer_id] = true
			quiet_changed.emit(peer_id, true)
	for peer_id: int in _quiet.keys():
		if not silent.has(peer_id):
			_quiet.erase(peer_id)
			quiet_changed.emit(peer_id, false)
	return lost
