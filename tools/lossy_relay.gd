extends RefCounted
## A bad line under ENet itself: datagrams between the guests and the host run through here and some
## are lost. NetConditions only holds back packets that have already arrived, so it never shows how
## ENet repeats what was lost. Used by tools/net_trouble_run.gd and test/unit/net_stall_test.gd.
##
## Besides the dice it can lose the worst one on purpose: the first big datagram for a guest after
## the host stood still. That is the news of the next leg, the one everybody waits for.

## The host said nothing for so long: it stood still.
const STOOD_STILL_MSEC: int = 4000
## News of a voyage is bigger than a snapshot.
const BIG_BYTES: int = 900
const BUFFER: int = 1 << 20
const HOST: String = "127.0.0.1"

## Chance to lose a datagram, 0..1.
var loss: float = 0.0
## Lose the first big datagram after a freeze of the host.
var loses_news: bool = false
var lost_news: int = 0
var lost: int = 0

var _front: PacketPeerUDP = PacketPeerUDP.new()
var _host_port: int
## One socket to the host per guest, by the address of the guest.
var _backs: Dictionary[String, PacketPeerUDP] = {}
var _heard_msec: Dictionary[String, int] = {}
var _news_due: Dictionary[String, bool] = {}
var _rng: SimRng


func _init(port: int, host_port: int, new_loss: float, seed_value: int = 1) -> void:
	_host_port = host_port
	loss = new_loss
	_rng = SimRng.new(seed_value)
	if _front.bind(port, HOST, BUFFER) != OK:
		push_error("no relay on port %d" % port)


## Call as often as possible: passes on everything that waits.
func step() -> void:
	while _front.get_available_packet_count() > 0:
		var bytes: PackedByteArray = _front.get_packet()
		var guest: String = "%s:%d" % [_front.get_packet_ip(), _front.get_packet_port()]
		if not _backs.has(guest):
			var back: PacketPeerUDP = PacketPeerUDP.new()
			back.bind(0, HOST, BUFFER)
			back.set_dest_address(HOST, _host_port)
			_backs[guest] = back
		if not _is_lost():
			_backs[guest].put_packet(bytes)
	for guest: String in _backs:
		while _backs[guest].get_available_packet_count() > 0:
			_to_guest(guest, _backs[guest].get_packet())


func close() -> void:
	_front.close()
	for back: PacketPeerUDP in _backs.values():
		back.close()


func _to_guest(guest: String, bytes: PackedByteArray) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _heard_msec.get(guest, now) > STOOD_STILL_MSEC:
		_news_due[guest] = true
	_heard_msec[guest] = now
	if loses_news and bytes.size() > BIG_BYTES and _news_due.erase(guest):
		lost_news += 1
		return
	if _is_lost():
		return
	var parts: PackedStringArray = guest.rsplit(":", true, 1)
	_front.set_dest_address(parts[0], parts[1].to_int())
	_front.put_packet(bytes)


func _is_lost() -> bool:
	if not _rng.chance(loss):
		return false
	lost += 1
	return true
