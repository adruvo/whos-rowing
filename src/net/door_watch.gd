class_name DoorWatch
extends CaptainWatch
## The captain's watch of a crew by direct address. Nobody but the crew itself can say who is
## there, so everybody has a door: the address the captain saw and a port of its own. A captain's
## heart beats behind its door (Pulse). Silence of the heart and of the line together mean that the
## game is gone, a beating heart means that it only stands still.
##
## The guests take turns by their seats: the first one opens at once, the next one only when
## nobody opened in its turn. Whoever finds an open door goes there.

const ASK_MSEC: int = 250
## Before anything is wrong the captain's heart is only asked for to know that it can be heard.
const HEALTHY_ASK_MSEC: int = 1000
const HEALTHY_ASKS: int = 6
## The heart was heard before and now neither it nor the line: the captain is gone.
const GONE_MSEC: int = 4500
const UNANSWERED: int = 8
## The heart was never heard (a router in between): so long after the line was given up.
const BLIND_MSEC: int = 8000
## Not even a beating heart is waited for longer than this after the line was given up.
const FROZEN_MSEC: int = 28000
const TURN_MSEC: int = 2500
## A found door gets so long to let us in before the search goes on.
const DIAL_MSEC: int = 5000
const RIVAL_ASK_MSEC: int = 1000

var _pulse: Pulse = Pulse.new()
var _round: PulseRound = PulseRound.new()
## How this guest reached the captain.
var _captain: EnetTransport
var _next_ask: int = 0
var _healthy_asks: int = 0
var _hears_heart: bool = false
var _unanswered: int = 0
var _lost_at: int = 0
var _dialed_at: int = 0


func _init(captain: EnetTransport) -> void:
	_captain = captain
	_follows = true


func learn(new_will: CrewWill, key: String) -> void:
	super(new_will, key)
	_captain = way if _dialed_at > 0 else _captain
	will.seats[will.captain]["at"] = _captain.address
	if _round.token != will.token:
		_round = PulseRound.new(will.token)
	_dialed_at = 0
	_lost_at = 0
	_unanswered = 0
	_healthy_asks = 0


func look(now: int, silence: int, is_lost: bool) -> Verdict:
	_forgive_own_gap(now)
	_round.listen(now)
	if not is_lost and gone_at == 0 and silence < SUSPECT_MSEC:
		_look_while_healthy(now)
		return Verdict.WAIT
	if is_lost and _lost_at == 0:
		_lost_at = now
	_ask_everybody(now)
	if gone_at == 0 and _is_gone(now, silence, is_lost):
		gone_at = now
	if gone_at == 0:
		return Verdict.WAIT
	if _dialed_at > 0:
		if now - _dialed_at < DIAL_MSEC:
			return Verdict.WAIT
		# The new captain did not let us in either: the turns begin again without it.
		_dialed_at = 0
		gone_at = now
		_round.forget()
	var found: Dictionary = _round.best(now, will.term + 1)
	if not found.is_empty():
		way = _way_to_door(VoyageState.number(found, "door"))
		_dialed_at = now
		return Verdict.DIAL
	if not _passed and now - gone_at >= will.rank_of(my_slot) * TURN_MSEC:
		way = EnetTransport.new("127.0.0.1", will.port + my_door)
		return Verdict.TAKE
	return Verdict.WAIT


func captain_answers(now: int) -> bool:
	return will != null and _heard_captain() >= 0 and now - _heard_captain() < ASK_MSEC * 4


func command(new_will: CrewWill) -> void:
	var is_first: bool = will == null or will.term != new_will.term
	super(new_will)
	if is_first:
		_round = PulseRound.new(will.token)
		_pulse.start(
			will.port + my_door + EnetTransport.PULSE_OFFSET, will.token, my_door, will.term
		)


func find_better(now: int, here: int) -> NetTransport:
	_last_look = now
	_pulse.beat(here)
	_round.listen(now)
	if not will.sailing or will.seats.size() < 2:
		return null
	if now >= _next_ask:
		_next_ask = now + RIVAL_ASK_MSEC
		for slot: int in will.seats.size():
			if slot != my_slot and not will.is_here(slot):
				_ask(slot)
	var found: Dictionary = _round.best(now)
	var mine: Dictionary = {"here": here, "term": will.term, "door": my_door}
	if found.is_empty() or not PulseRound.is_better(found, mine):
		return null
	return _way_to_door(VoyageState.number(found, "door"))


func stop() -> void:
	_pulse.stop()


## Every door of the crew, the captain's first.
func way_back() -> Dictionary:
	if will == null:
		return {}
	var doors: Array = []
	for slot: int in will.seats.size():
		var there: EnetTransport = _way_to(slot)
		if slot != my_slot and there != null:
			doors.append([VoyageState.number(will.seats[slot], "door"), there.address, there.port])
	return {"kind": "doors", "token": will.token, "doors": doors}


## The search for the crew when this player comes back later: all doors at once.
static func ask_doors(asker: PulseRound, crew: Dictionary) -> void:
	for door: Array in doors_of(crew):
		var address: String = door[1]
		var port: int = door[2]
		asker.ask(address, port)


## The way through the best open door, null while none is open.
static func open_door(asker: PulseRound, crew: Dictionary, now: int) -> EnetTransport:
	asker.listen(now)
	var found: Dictionary = asker.best(now)
	for door: Array in doors_of(crew) if not found.is_empty() else []:
		if door[0] == found["door"]:
			var address: String = door[1]
			var port: int = door[2]
			return EnetTransport.new(address, port)
	return null


## The doors in such a record from a save, each [number, address, port].
static func doors_of(crew: Dictionary) -> Array[Array]:
	var doors: Array[Array] = []
	var raw: Variant = crew.get("doors", [])
	if raw is Array:
		var list: Array = raw
		for entry: Variant in list:
			if not entry is Array:
				continue
			var door: Array = entry
			if door.size() == 3 and door[1] is String and (door[0] is int or door[0] is float):
				var number: float = door[0]
				var port: float = door[2] if door[2] is int or door[2] is float else 0.0
				if port > 0.0 and port <= 65535.0:
					doors.append([int(number), door[1], int(port)])
	return doors


func _forgive_own_gap(now: int) -> void:
	var gap: int = now - _last_look if _last_look > 0 else 0
	_last_look = now
	if gap <= OWN_GAP_MSEC:
		return
	_unanswered = 0
	_lost_at = _lost_at + gap if _lost_at > 0 else 0
	gone_at = gone_at + gap if gone_at > 0 else 0
	_dialed_at = _dialed_at + gap if _dialed_at > 0 else 0


func _look_while_healthy(now: int) -> void:
	_lost_at = 0
	_unanswered = 0
	_hears_heart = _hears_heart or _heard_captain() >= 0
	if not _hears_heart and _healthy_asks < HEALTHY_ASKS and now >= _next_ask:
		_next_ask = now + HEALTHY_ASK_MSEC
		_healthy_asks += 1
		_ask(will.captain)


func _heard_captain() -> int:
	return _round.heard(VoyageState.number(will.seats[will.captain], "door"))


func _is_gone(now: int, silence: int, is_lost: bool) -> bool:
	if is_lost and now - _lost_at > FROZEN_MSEC:
		return true
	if _unanswered < UNANSWERED:
		return false
	if _hears_heart:
		return is_lost or silence >= GONE_MSEC
	# Who came aboard a moment ago never heard the heart, but somebody else has the helm already.
	if not _round.best(now, will.term + 1).is_empty():
		return true
	return is_lost and now - _lost_at >= BLIND_MSEC


func _ask_everybody(now: int) -> void:
	var last: int = _next_ask - ASK_MSEC
	if _heard_captain() >= last and _heard_captain() >= 0:
		_hears_heart = true
		_unanswered = 0
	if now < _next_ask:
		return
	_next_ask = now + ASK_MSEC
	_unanswered += 1
	for slot: int in will.seats.size():
		if slot != my_slot:
			_ask(slot)


func _ask(slot: int) -> void:
	var there: EnetTransport = _way_to(slot)
	if there != null:
		_round.ask(there.address, there.port)


func _way_to_door(door: int) -> EnetTransport:
	for slot: int in will.seats.size():
		if will.seats[slot]["door"] == door:
			return _way_to(slot)
	return null


## Null when nobody knows where a seat's player is. A guest on the captain's own computer is
## there for everybody else, too.
func _way_to(slot: int) -> EnetTransport:
	if slot == will.captain and my_slot != slot:
		return _captain
	var at: String = will.seats[slot]["at"]
	if my_slot != will.captain and at == "127.0.0.1":
		at = _captain.address
	if at.is_empty():
		return null
	return EnetTransport.new(at, will.port + VoyageState.number(will.seats[slot], "door"))
