class_name PulseRound
extends RefCounted
## Asks the doors of a crew whether a captain is behind them (Pulse) and remembers what they said.

## An answer older than this says nothing about now.
const FRESH_MSEC: int = 1200

var token: String = ""

var _udp: PacketPeerUDP = PacketPeerUDP.new()
## The last answer per door number, with "at" = when it came.
var _answers: Dictionary[int, Dictionary] = {}


func _init(new_token: String = "") -> void:
	token = new_token
	_udp.bind(0)


## port: the one the crew's packets go to, the heart beats next to it.
func ask(address: String, port: int) -> void:
	var ip: String = address if address.is_valid_ip_address() else IP.resolve_hostname(address)
	if ip.is_empty() or _udp.set_dest_address(ip, port + EnetTransport.PULSE_OFFSET) != OK:
		return
	_udp.put_packet(Pulse.question(token))


## Call every frame before looking at the answers.
func listen(now: int) -> void:
	while _udp.get_available_packet_count() > 0:
		var answer: Dictionary = Pulse.read_answer(_udp.get_packet(), token)
		if not answer.is_empty():
			var door: int = answer["door"]
			answer["at"] = now
			_answers[door] = answer


func forget() -> void:
	_answers.clear()


## When this door answered last, -1 for never.
func heard(door: int) -> int:
	return VoyageState.number(_answers[door], "at") if _answers.has(door) else -1


## The fresh answer of a door, {} without one.
func answer_of(door: int, now: int) -> Dictionary:
	if not _answers.has(door) or now - heard(door) > FRESH_MSEC:
		return {}
	return _answers[door]


## The best captain among the doors that answered just now, {} for none. Standing still does not
## count. min_term: only captains from this term on.
func best(now: int, min_term: int = 0) -> Dictionary:
	var found: Dictionary = {}
	for door: int in _answers:
		var answer: Dictionary = answer_of(door, now)
		if answer.is_empty() or answer["frozen"] or VoyageState.number(answer, "term") < min_term:
			continue
		if found.is_empty() or is_better(answer, found):
			found = answer
	return found


## Two boats of one crew: the one with more people stays. With as many, the one that never
## stopped (the lower term), then the lower door. Both sides come to the same answer.
static func is_better(one: Dictionary, other: Dictionary) -> bool:
	for key: String in ["here", "term", "door"]:
		var mine: int = VoyageState.number(one, key)
		var theirs: int = VoyageState.number(other, key)
		if mine != theirs:
			return mine > theirs if key == "here" else mine < theirs
	return false
