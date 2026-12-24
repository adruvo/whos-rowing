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
## ENet throws away loose packets on purpose when the answers take longer than before, nearly all of
## them after a few long frames, and needs seconds to trust the line again: a guest saw no picture
## in that time. Our snapshots and inputs are small and few, so it must never do that. The numbers:
## how often it looks (ms), how fast it trusts again (of 32) and how fast it stops trusting.
const THROTTLE_MSEC: int = 1000
const THROTTLE_UP: int = 32
const THROTTLE_DOWN: int = 0
## ENet repeats a lost packet after the round trip it believes in. The answer to something that was
## sent to a machine that stood still for 9 s makes it believe in seconds, and one lost datagram
## then held up everything after it for 10 to 20 s. Above this (ms) the line is asked again.
const LONGEST_REPEAT_MSEC: float = 1000.0
## So many short questions fit into one datagram, and as many answers bring the round trip back.
const QUESTIONS: int = 24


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


## The address of the player behind a connection, "" when it is nobody's business (a platform
## lobby) or unknown.
func address_of(_peer: MultiplayerPeer, _peer_id: int) -> String:
	return ""


## Who looks after the helm of a crew that travels this way. Made once per captain or guest.
func captain_watch() -> CaptainWatch:
	return CaptainWatch.new()


## The port the captain listens on, 0 when there is none to know.
func listening_port() -> int:
	return 0


## Makes a fresh connection survive a machine that stands still, and lose nothing on its own.
static func be_patient(peer: MultiplayerPeer, peer_id: int) -> void:
	var line: ENetPacketPeer = _enet_line(peer, peer_id)
	if line != null:
		line.set_timeout(ENET_ATTEMPTS, PATIENT_MIN_MSEC, PATIENT_MAX_MSEC)
		line.throttle_configure(THROTTLE_MSEC, THROTTLE_UP, THROTTLE_DOWN)


## Ends a connection. A dead one must not hold its place at the host for a minute.
static func let_go(peer: MultiplayerPeer, peer_id: int) -> void:
	var line: ENetPacketPeer = _enet_line(peer, peer_id)
	if line != null:
		line.set_timeout(ENET_ATTEMPTS, CURT_MIN_MSEC, CURT_MAX_MSEC)
	peer.disconnect_peer(peer_id)


## True when a lost packet would be repeated soon.
static func is_settled(peer: MultiplayerPeer, peer_id: int) -> bool:
	var line: ENetPacketPeer = _enet_line(peer, peer_id)
	if line == null:
		return true
	var repeat: float = line.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
	repeat += 4.0 * line.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE)
	return repeat <= LONGEST_REPEAT_MSEC


## Asks the other side so often at once that the round trip is right again one round trip later.
static func ask(peer: MultiplayerPeer, peer_id: int) -> void:
	var line: ENetPacketPeer = _enet_line(peer, peer_id)
	for question: int in QUESTIONS if line != null else 0:
		line.ping()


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
