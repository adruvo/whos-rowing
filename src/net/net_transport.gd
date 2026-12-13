class_name NetTransport
extends RefCounted
## How packets travel. NetSession only needs a MultiplayerPeer, so a transport is just a
## way to make one: ENet for direct IP and tests, a platform lobby for invites.

## The longest a leaving host waits for its guests.
const SEE_OFF_MSEC: int = 250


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
