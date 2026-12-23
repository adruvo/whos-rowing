class_name GuestView
extends RefCounted
## What a guest sees: the host's snapshots played back smoothly, with the own oar and
## character replaced by the local prediction, and every event once at the right moment.

var buffer: SnapshotBuffer = SnapshotBuffer.new()
var predictor: GuestPredictor = GuestPredictor.new()
## The newest snapshot that arrived, not the one on screen.
var newest: LegSnapshot = LegSnapshot.new()

var _leg: int = -1
## The leg of the last picture that was on screen.
var _seen_leg: int = -2
var _seen_seq: int = 0
var _waiting: Array[LegSnapshot] = []


## Starts a leg with an empty buffer.
func begin_leg(leg: int, slot: int, river: River, has_horn: bool) -> void:
	_leg = leg
	_seen_seq = 0
	_waiting.clear()
	newest = LegSnapshot.new()
	buffer.clear()
	predictor.clear(slot, river)
	predictor.has_horn = has_horn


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


## Whether no picture of this leg was ever on screen. After a lost line the last one stays.
func is_blind() -> bool:
	return _seen_leg != _leg


## Moves the playback by a frame and fills shown. alpha is the share of the next input
## tick that has passed. Returns false before the first snapshot.
func show(shown: LegSnapshot, delta: float, alpha: float) -> bool:
	buffer.advance(delta)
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
		for index: int in snapshot.events.size():
			var event: SimEvent = snapshot.events[index]
			if first + index > _seen_seq and not predictor.is_own_event(event):
				due.append(event)
		_seen_seq = maxi(_seen_seq, snapshot.event_seq)
	return due
