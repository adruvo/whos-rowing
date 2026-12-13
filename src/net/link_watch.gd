class_name LinkWatch
extends RefCounted
## Knows how good the connection to each peer is: when it was last heard and how long a
## round trip takes. A connection that is silent for too long counts as lost, well before
## the transport itself gives up.

const PING_EVERY_MSEC: int = 1000
const SILENCE_MSEC: int = 7000
## When this process itself was stuck for longer than this, the silence was our own.
const OWN_GAP_MSEC: int = 1500

var _heard: Dictionary[int, int] = {}
var _round_trip: Dictionary[int, float] = {}
var _last_step: int = -1
var _last_ping: int = -PING_EVERY_MSEC


func clear() -> void:
	_heard.clear()
	_round_trip.clear()
	_last_step = -1
	_last_ping = -PING_EVERY_MSEC


func start(peer: int, now: int) -> void:
	_heard[peer] = now


func forget(peer: int) -> void:
	_heard.erase(peer)
	_round_trip.erase(peer)


func hear(peer: int, now: int) -> void:
	if _heard.has(peer):
		_heard[peer] = now


func pong(peer: int, round_trip: int) -> void:
	if round_trip < 0 or round_trip > 60000:
		return
	var old: float = _round_trip.get(peer, float(round_trip))
	_round_trip[peer] = lerpf(old, float(round_trip), 0.3)


## Round trip in milliseconds, 0 while nothing is known.
func ping_of(peer: int) -> int:
	var known: float = _round_trip.get(peer, 0.0)
	return roundi(known)


## True when it is time to ask everyone again.
func is_ping_due(now: int) -> bool:
	if now - _last_ping < PING_EVERY_MSEC:
		return false
	_last_ping = now
	return true


## Call every frame. Returns the peers that went silent.
func step(now: int) -> PackedInt32Array:
	var lost: PackedInt32Array = PackedInt32Array()
	if _last_step >= 0 and now - _last_step > OWN_GAP_MSEC:
		for peer: int in _heard:
			_heard[peer] = now
	_last_step = now
	for peer: int in _heard:
		if now - _heard[peer] > SILENCE_MSEC:
			lost.append(peer)
	return lost
