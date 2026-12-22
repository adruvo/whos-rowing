class_name SnapshotBuffer
extends RefCounted
## Plays received snapshots at a steady pace. Packets arrive unevenly or not at all; the
## guest therefore shows the host a little in the past, with a delay that grows with the
## measured jitter, and guesses on from the last known motion when it runs dry.

const KEEP: int = 24
const BASE_DELAY: float = float(LegSim.TICKS_PER_SECOND) * 0.1
const MAX_DELAY: float = 12.0
const MAX_GUESS: float = 8.0
const SNAP_TICKS: float = 25.0
## A packet this many ticks before the average says that the average is wrong.
const EARLY: float = 2.5
## More ticks than this in store beyond the delay: the playback is late, not the packets.
const SLACK: float = 1.0
## So many ticks behind it may run up to FASTEST times as fast, before 1.3 times.
const HURRY: float = 5.0
const FASTEST: float = 2.0

## Average unevenness of arrivals, in ticks.
var jitter: float = 0.0
## The host tick on screen right now.
var play_tick: float = 0.0

var _frames: Array[LegSnapshot] = []
var _clock: float = 0.0
var _offset: float = 0.0


func clear() -> void:
	_frames.clear()
	jitter = 0.0


func is_empty() -> bool:
	return _frames.is_empty()


## Adds a snapshot in tick order. Old and repeated ones are ignored.
func push(snapshot: LegSnapshot) -> bool:
	var lead: float = float(snapshot.tick) - _clock
	if _frames.is_empty():
		_offset = lead
		play_tick = float(snapshot.tick) - BASE_DELAY
		_frames.append(snapshot)
		return true
	var at: int = _frames.size()
	while at > 0 and _frames[at - 1].tick >= snapshot.tick:
		if _frames[at - 1].tick == snapshot.tick:
			return false
		at -= 1
	if at == 0:
		return false
	_frames.insert(at, snapshot)
	jitter = lerpf(jitter, absf(lead - _offset), 0.08)
	# Packets come late, never early: one that seems early means that this clock lost time.
	_offset = lerpf(_offset, lead, 0.25 if lead - _offset > EARLY else 0.06)
	while _frames.size() > KEEP:
		_frames.pop_front()
	return true


func delay() -> float:
	return minf(BASE_DELAY + jitter * 2.5, MAX_DELAY)


## Moves the playback on by a frame. Speeds up or slows down a little to stay on target. The
## target comes from the average arrival, which trails while this machine loses time in long
## frames: the host seems to run faster than the clock here. What has already arrived cannot be
## ahead of the host, so a buffer that fills up is played off quickly.
func advance(delta: float) -> void:
	var ticks: float = delta * float(LegSim.TICKS_PER_SECOND)
	_clock += ticks
	var behind: float = _clock + _offset - delay() - play_tick
	if not _frames.is_empty():
		var stored: float = float(_frames[-1].tick) - play_tick - delay() - jitter - SLACK
		behind = maxf(behind, stored)
	if absf(behind) > SNAP_TICKS:
		play_tick += behind
		return
	play_tick += ticks * clampf(1.0 + behind * 0.08, 0.75, FASTEST if behind > HURRY else 1.3)


## Writes the moment at play_tick into out. Returns false with nothing to show.
func sample(out: LegSnapshot) -> bool:
	if _frames.is_empty():
		return false
	var next: int = 0
	while next < _frames.size() and float(_frames[next].tick) < play_tick:
		next += 1
	if next == 0:
		out.copy_from(_frames[0])
		return true
	var from: LegSnapshot = _frames[next - 1]
	if next < _frames.size():
		var to: LegSnapshot = _frames[next]
		out.blend(from, to, (play_tick - float(from.tick)) / float(to.tick - from.tick))
		return true
	out.copy_from(from)
	if from.phase == LegSim.Phase.RIVER:
		var late: float = minf(play_tick - float(from.tick), MAX_GUESS) * BoatSim.DT
		out.boat_position += from.boat_velocity * late
		out.boat_heading += from.boat_turn * late
	return true
