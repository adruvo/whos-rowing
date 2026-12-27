class_name GuestView
extends RefCounted
## What a guest sees: the host's snapshots played back smoothly, with the own oar and
## character replaced by the local prediction, and every event once at the right moment.

## What happened longer ago than this many ticks is not played any more: after a freeze all the
## splashes and shouts of that time came at once.
const STALE: float = 30.0

var buffer: SnapshotBuffer = SnapshotBuffer.new()
var predictor: GuestPredictor = GuestPredictor.new()
## The newest snapshot that arrived, not the one on screen.
var newest: LegSnapshot = LegSnapshot.new()
## Rows on while nothing comes.
var caretaker: Caretaker = Caretaker.new()

var _spec: BoatSpec = BoatSpec.new()
var _leg: int = -1
## The leg of the last picture that was on screen.
var _seen_leg: int = -2
var _seen_seq: int = 0
var _waiting: Array[LegSnapshot] = []


## Starts a leg with an empty buffer.
func begin_leg(leg: int, slot: int, river: River, spec: BoatSpec) -> void:
	_leg = leg
	_seen_seq = 0
	_waiting.clear()
	newest = LegSnapshot.new()
	buffer.clear()
	predictor.clear(slot, river)
	_spec = spec
	predictor.has_horn = spec.has_horn
	predictor.tiller.drag = spec.drag_turn


## Takes a packet. Returns false when it is broken, old or from another leg.
func receive(bytes: PackedByteArray) -> bool:
	var snapshot: LegSnapshot = SnapshotCodec.decode(bytes)
	if snapshot == null or snapshot.leg != _leg or not buffer.push(snapshot):
		return false
	if snapshot.tick > newest.tick:
		newest = snapshot
		_waiting.append(snapshot)
		predictor.reconcile(snapshot)
	return true


## The line to the captain is new, the leg is the same: whoever rows on meanwhile goes on.
func begin_again(slot: int) -> void:
	begin_leg(_leg, slot, predictor.river, _spec)


## The state of a leg that has just begun, or goes on under this captain: from it this machine
## could row on alone.
func remember(state: Dictionary, players: int, limit: int) -> void:
	caretaker.prepare(state, players, limit, predictor.slot)


## Call once per input tick with the own input. Returns what happened, while nobody else tells.
func row_on(input: PlayerInput) -> Array[SimEvent]:
	if not caretaker.is_rowing():
		caretaker.watch(input)
		return []
	return caretaker.step(input)


## Whether no picture of this leg was ever on screen. After a lost line the last one stays.
func is_blind() -> bool:
	return _seen_leg != _leg


## Call first in every frame, with the true time since the last one.
func pass_time(seconds: float) -> void:
	buffer.pass_time(seconds)


## Moves the playback by a frame and fills shown. alpha is the share of the next input
## tick that has passed. Returns false before the first snapshot.
func show(shown: LegSnapshot, delta: float, alpha: float) -> bool:
	buffer.advance(delta)
	if caretaker.is_rowing():
		if buffer.is_empty() or buffer.is_dry():
			caretaker.show(shown, alpha)
			caretaker.ease_back(shown, delta)
			return true
		buffer.jump()
		_seen_seq = maxi(_seen_seq, newest.event_seq if newest.phase != LegSim.Phase.DONE else 0)
		caretaker.stop()
		_fill(shown, delta, alpha)
		caretaker.ease_from(shown)
		return true
	if buffer.is_dry() and _seen_leg == _leg and caretaker.start(newest, shown, buffer.play_tick):
		caretaker.show(shown, alpha)
		caretaker.ease_from(shown)
		return true
	if not _fill(shown, delta, alpha):
		return false
	caretaker.ease_back(shown, delta)
	return true


func _fill(shown: LegSnapshot, delta: float, alpha: float) -> bool:
	if not buffer.sample(shown):
		return false
	_seen_leg = _leg
	predictor.apply(shown, alpha, delta)
	return true


## Events of the host whose moment has come on screen, without those the own prediction
## has already played.
func take_events() -> Array[SimEvent]:
	var due: Array[SimEvent] = []
	while not _waiting.is_empty() and float(_waiting[0].tick) <= buffer.play_tick + 1.0:
		var snapshot: LegSnapshot = _waiting.pop_front()
		var first: int = snapshot.event_seq - snapshot.events.size() + 1
		var late: float = buffer.play_tick - float(snapshot.tick)
		var is_stale: bool = late > STALE and snapshot.phase != LegSim.Phase.DONE
		for index: int in snapshot.events.size() if not is_stale else 0:
			var event: SimEvent = snapshot.events[index]
			if first + index > _seen_seq and not predictor.is_own_event(event):
				due.append(event)
		_seen_seq = maxi(_seen_seq, snapshot.event_seq)
	return due
