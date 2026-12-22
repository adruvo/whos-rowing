class_name NetConditions
extends RefCounted
## A bad connection for tests: holds back received packets. Each side delays what it
## receives by half the round trip plus jitter, drops a share of the unreliable packets
## and delivers "lost" reliable ones a round trip later, in order, like a resend.

var round_trip_msec: float = 0.0
## Up to this much extra delay per packet. Unreliable packets may overtake each other.
var jitter_msec: float = 0.0
## Chance to lose a packet, 0..1.
var loss: float = 0.0
var dropped: int = 0
## The unreliable packets that were lost, for reports. Reliable ones only come later.
var lost: Array[PackedByteArray] = []

var _rng: SimRng
var _held: Array[Dictionary] = []
var _last_reliable: float = 0.0
var _count: int = 0


func _init(
	new_round_trip: float = 0.0, new_jitter: float = 0.0, new_loss: float = 0.0, seed_value: int = 1
) -> void:
	round_trip_msec = new_round_trip
	jitter_msec = new_jitter
	loss = new_loss
	_rng = SimRng.new(seed_value)


func hold(from: int, bytes: PackedByteArray, reliable: bool, now_msec: float) -> void:
	var due: float = now_msec + round_trip_msec * 0.5 + _rng.next_float() * jitter_msec
	if _rng.chance(loss):
		dropped += 1
		if not reliable:
			lost.append(bytes)
			return
		due += round_trip_msec
	if reliable:
		due = maxf(due, _last_reliable)
		_last_reliable = due
	_held.append({"due": due, "from": from, "bytes": bytes, "order": _count})
	_count += 1


## Packets whose time has come, as {"from": int, "bytes": PackedByteArray}, oldest first.
func take_due(now_msec: float) -> Array[Dictionary]:
	var ready: Array[Dictionary] = []
	var rest: Array[Dictionary] = []
	for packet: Dictionary in _held:
		var due: float = packet["due"]
		if due <= now_msec:
			ready.append(packet)
		else:
			rest.append(packet)
	_held = rest
	ready.sort_custom(_by_due)
	return ready


static func _by_due(a: Dictionary, b: Dictionary) -> bool:
	var first: float = a["due"]
	var second: float = b["due"]
	if first != second:
		return first < second
	# Equal times keep the order of arrival, the sort itself does not promise that.
	var earlier: int = a["order"]
	var later: int = b["order"]
	return earlier < later
