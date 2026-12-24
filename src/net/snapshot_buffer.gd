class_name SnapshotBuffer
extends RefCounted
## Plays received snapshots at a steady pace. Packets arrive unevenly or not at all; the
## guest therefore shows the host a little in the past, with a delay that grows with the
## measured jitter, and guesses on from the last known motion when it runs dry.

const KEEP: int = 40
const BASE_DELAY: float = float(LegSim.TICKS_PER_SECOND) * 0.1
const MAX_DELAY: float = 12.0
const MAX_GUESS: float = 8.0
## Farther off than this it jumps: nobody can follow two seconds of river in a blink.
const SNAP_TICKS: float = 60.0
## A packet this many ticks before the average says that the average is wrong.
const EARLY: float = 2.5
## More ticks than this in store beyond the delay: the playback is late, not the packets.
const SLACK: float = 1.0
## More ticks off than this and it hurries: CATCH_UP is the share of the way per second, so half
## of any distance is gone after 70 ms. Closer than that it only runs up to 1.3 times as fast.
const HURRY: float = 4.0
const CATCH_UP: float = 10.0
## The picture of a frozen machine moves on by this much at once, the rest it catches up.
const LONGEST_STEP: float = 4.0
## After so many packets in a row that are LATE ticks too late the host has lost time (it stood
## still): the clock is set back at once instead of trailing after it.
const LATE: float = 5.0
const LATE_IN_A_ROW: int = 3

## Average unevenness of arrivals, in ticks.
var jitter: float = 0.0
## The host tick on screen right now.
var play_tick: float = 0.0

var _frames: Array[LegSnapshot] = []
var _clock: float = 0.0
var _offset: float = 0.0
## Ticks since the packets were read before: any of the new ones may have waited that long.
var _gap: float = 0.0
var _late: int = 0


func clear() -> void:
	_frames.clear()
	jitter = 0.0
	_late = 0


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
	_learn(lead)
	while _frames.size() > KEEP:
		_frames.pop_front()
	return true


## Compares the arrival of a packet with the average. It came at some time since the last look,
## so only what lies outside of that time says something about the line. Without this a freeze
## of this machine looked like a terrible line, and the picture trailed behind long after it.
func _learn(lead: float) -> void:
	var off: float = 0.0
	if lead > _offset:
		off = lead - _offset
	elif lead + _gap < _offset:
		off = lead + _gap - _offset
	jitter = lerpf(jitter, minf(absf(off), LATE), 0.08)
	_late = _late + 1 if off < -LATE else 0
	if _late >= LATE_IN_A_ROW:
		_late = 0
		_offset += off
	else:
		# Packets come late, never early: one that seems early means that this clock lost time.
		_offset += off * (0.25 if off > EARLY else 0.06)


func delay() -> float:
	return minf(BASE_DELAY + jitter * 2.5, MAX_DELAY)


## Moves the clock on. Call it with the true time that passed (FrameClock), before the packets of
## this frame are pushed.
func pass_time(seconds: float) -> void:
	_gap = seconds * float(LegSim.TICKS_PER_SECOND)
	_clock += _gap


## Moves the playback on by a frame. Speeds up or slows down a little to stay on target, and
## hurries when it is far off. The target comes from the average arrival, but what has already
## arrived cannot be ahead of the host, so a buffer that fills up is played off, and an empty one
## is not left far behind: there is nothing to show there.
func advance(delta: float) -> void:
	if _frames.is_empty():
		return
	var ticks: float = minf(delta * float(LegSim.TICKS_PER_SECOND), LONGEST_STEP)
	var newest: float = float(_frames[-1].tick)
	var target: float = maxf(_clock + _offset - delay(), newest - delay() - jitter - SLACK)
	var behind: float = minf(target, newest + MAX_GUESS) - play_tick
	if absf(behind) > SNAP_TICKS:
		play_tick += behind
	elif behind > HURRY:
		var share: float = 1.0 - exp(-CATCH_UP * ticks / float(LegSim.TICKS_PER_SECOND))
		play_tick += ticks + (behind - ticks) * share
	else:
		# Never past what can be guessed: the host stands still, so does the picture.
		var last: float = maxf(newest + MAX_GUESS, play_tick)
		play_tick = minf(play_tick + ticks * clampf(1.0 + behind * 0.08, 0.5, 1.3), last)


## The picture has gone on as far as it can be guessed: from here on it would stand still.
func is_dry() -> bool:
	return not _frames.is_empty() and play_tick >= float(_frames[-1].tick) + MAX_GUESS - 0.1


## Straight to where the playback belongs now, for somebody who looked at something else meanwhile.
func jump() -> void:
	if not _frames.is_empty():
		var newest: float = float(_frames[-1].tick)
		play_tick = clampf(_clock + _offset - delay(), newest - delay(), newest)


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
