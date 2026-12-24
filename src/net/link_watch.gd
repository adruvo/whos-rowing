class_name LinkWatch
extends RefCounted
## Knows how good the connection to each peer is: when it was last heard and how long a
## round trip takes. A silent connection is first only quiet (the other machine stands still, a
## duck may row meanwhile) and comes back by itself. After a long silence it counts as lost, still
## well before the transport itself gives up.

const PING_EVERY_MSEC: int = 1000
## Nothing heard for this long: tell the players.
const QUIET_MSEC: int = 3000
## Who said something in this time is here: pings alone come once a second.
const HERE_MSEC: int = 2500
## A guest looks for a new way to the host after this silence: its own line may be broken.
const GUEST_LOST_MSEC: int = 12000
## The host keeps a silent guest longer. Whoever finds another way back has the seat at once.
const HOST_LOST_MSEC: int = 30000
## When this process itself was stuck for longer than this, the silence was our own.
const OWN_GAP_MSEC: int = 1500

## How long a silence means that the connection is lost.
var lost_msec: int = GUEST_LOST_MSEC
## When this process itself stood still for so long, the other side has given it up meanwhile: the
## connection is lost, without waiting for anything. 0 = never.
var given_up_msec: int = 0

var _heard: Dictionary[int, int] = {}
## When something really came from them. _heard forgives the time this process stood still.
var _spoke: Dictionary[int, int] = {}
var _round_trip: Dictionary[int, float] = {}
var _last_step: int = -1
var _last_ping: int = -PING_EVERY_MSEC


func clear() -> void:
	_heard.clear()
	_spoke.clear()
	_round_trip.clear()
	_last_step = -1
	_last_ping = -PING_EVERY_MSEC


## Somebody has just come: that says as much as a message.
func start(peer: int, now: int) -> void:
	_heard[peer] = now
	_spoke[peer] = now


func forget(peer: int) -> void:
	_heard.erase(peer)
	_spoke.erase(peer)
	_round_trip.erase(peer)


func hear(peer: int, now: int) -> void:
	if _heard.has(peer):
		_heard[peer] = now
		_spoke[peer] = now


## How long nothing was heard of a peer, 0 for somebody unknown.
func silence_of(peer: int, now: int) -> int:
	return now - _heard.get(peer, now)


## How many peers really said something just now.
func count_here(now: int) -> int:
	var here: int = 0
	for peer: int in _spoke:
		here += 1 if now - _spoke[peer] <= HERE_MSEC else 0
	return here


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


## The peers nothing was heard of for a while.
func quiet(now: int) -> PackedInt32Array:
	var silent: PackedInt32Array = PackedInt32Array()
	for peer: int in _heard:
		if now - _heard[peer] > QUIET_MSEC:
			silent.append(peer)
	return silent


## Call every frame. Returns the peers that are lost.
func step(now: int) -> PackedInt32Array:
	var lost: PackedInt32Array = PackedInt32Array()
	var own_gap: int = now - _last_step if _last_step >= 0 else 0
	if own_gap > OWN_GAP_MSEC:
		var is_given_up: bool = given_up_msec > 0 and own_gap >= given_up_msec
		for peer: int in _heard:
			_heard[peer] = now - lost_msec - 1 if is_given_up else now
	_last_step = now
	for peer: int in _heard:
		if now - _heard[peer] > lost_msec:
			lost.append(peer)
	return lost
