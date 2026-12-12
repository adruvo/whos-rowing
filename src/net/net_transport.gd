class_name NetTransport
extends RefCounted
## How packets travel. NetSession only needs a MultiplayerPeer, so a transport is just a
## way to make one: ENet for direct IP and tests, a platform lobby for invites.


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
