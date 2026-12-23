class_name NetTransport
extends RefCounted
## How packets travel. NetSession only needs a MultiplayerPeer, so a transport is just a
## way to make one: ENet for direct IP and tests, a platform lobby for invites.

## The longest a leaving host waits for its guests.
const SEE_OFF_MSEC: int = 250
## ENet gives up a connection after 5 s without an answer. A machine that stands still for that
## long is not gone: who is lost is for LinkWatch to say, long before these times (ms).
const PATIENT_MIN_MSEC: int = 60000
const PATIENT_MAX_MSEC: int = 90000
## How long ENet waits for the answer of a connection that is being thrown away.
const CURT_MIN_MSEC: int = 500
const CURT_MAX_MSEC: int = 1500
const ENET_ATTEMPTS: int = 32


## Opens a peer that accepts players. Returns null when it cannot.
func host_peer() -> MultiplayerPeer:
	return null


## Opens a peer that connects to a host. Returns null when it cannot.
func join_peer() -> MultiplayerPeer:
	return null


func label() -> String:
	return "none"


## True when friends can be invited through the platform overlay.
func can_invite() -> bool:
	return false


## Opens the platform's invite dialog. Returns false when there is none.
func invite() -> bool:
	return false


## Who the player is as far as the platform knows, "" when it does not.
func own_identity() -> String:
	return ""


## The same for the player behind a connection of the host. Never ask the guest itself
## when the platform can tell.
func identity_of(_peer: MultiplayerPeer, _peer_id: int) -> String:
	return ""


## Whether somebody who was never in this crew may come in (friends only, invite only).
func is_welcome(_identity: String) -> bool:
	return true


## Makes a fresh connection survive a machine that stands still.
static func be_patient(peer: MultiplayerPeer, peer_id: int) -> void:
	var line: ENetPacketPeer = _enet_line(peer, peer_id)
	if line != null:
		line.set_timeout(ENET_ATTEMPTS, PATIENT_MIN_MSEC, PATIENT_MAX_MSEC)


## Ends a connection. A dead one must not hold its place at the host for a minute.
static func let_go(peer: MultiplayerPeer, peer_id: int) -> void:
	var line: ENetPacketPeer = _enet_line(peer, peer_id)
	if line != null:
		line.set_timeout(ENET_ATTEMPTS, CURT_MIN_MSEC, CURT_MAX_MSEC)
	peer.disconnect_peer(peer_id)


static func _enet_line(peer: MultiplayerPeer, peer_id: int) -> ENetPacketPeer:
	if peer is ENetMultiplayerPeer:
		var enet: ENetMultiplayerPeer = peer
		return enet.get_peer(peer_id)
	return null


## Sends what is still waiting, usually goodbyes. A host waits a blink until its guests
## have read them and left, so they learn why the crew ended instead of looking for a lost
## connection.
static func see_off(peer: MultiplayerPeer, guests: int) -> void:
	var gone: Array[int] = []
	peer.peer_disconnected.connect(func(peer_id: int) -> void: gone.append(peer_id))
	var until: int = Time.get_ticks_msec() + SEE_OFF_MSEC
	peer.poll()
	while gone.size() < guests and Time.get_ticks_msec() < until:
		OS.delay_msec(4)
		peer.poll()
