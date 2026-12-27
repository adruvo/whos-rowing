class_name ThrowRecord
extends RefCounted
## A crate in the air: where it comes down and when. It travels in every snapshot while it flies, so
## a guest who takes the helm lets it land where everybody saw it go.

const BYTES: int = 8
## by of somebody on a pier: this plus the number of the pier.
const PIER: int = 8
## How high it flies (m), for every metre it goes and at least.
const ARC: float = 0.24
const ARC_LEAST: float = 1.0

var crate: int = 0
## The player slot who threw it, or PIER + the number of the pier.
var by: int = 0
## Ticks it has flown and has to fly.
var ticks: int = 0
var total: int = 1
## Where it comes down: in the world, or in boat axes when it is meant for the boat.
var goal: Vector2 = Vector2.ZERO
var is_aboard: bool = false
## Where it was thrown, in the world. Not sent: a guest sees the crate itself.
var from: Vector2 = Vector2.ZERO
## Between two pictures: how many ticks this one is behind (0 or less). Never sent.
var late: float = 0.0


func share() -> float:
	return clampf((float(ticks) + late) / float(maxi(total, 1)), 0.0, 1.0)


## Height over the straight line between the hands and the goal.
static func lift(at: float, length: float) -> float:
	return maxf(length * ARC, ARC_LEAST) * 4.0 * at * (1.0 - at)


func world_goal(boat: Vector2, heading: float) -> Vector2:
	if not is_aboard:
		return goal
	var right: Vector2 = Vector2(cos(heading), -sin(heading))
	return boat + right * goal.x + Vector2(sin(heading), cos(heading)) * goal.y


func copy() -> ThrowRecord:
	var other: ThrowRecord = ThrowRecord.new()
	other.crate = crate
	other.by = by
	other.ticks = ticks
	other.total = total
	other.goal = goal
	other.is_aboard = is_aboard
	other.from = from
	other.late = late
	return other


func write(out: StreamPeerBuffer, boat: Vector2) -> void:
	out.put_u8(crate)
	out.put_u8(by | (128 if is_aboard else 0))
	out.put_u8(clampi(ticks, 0, 255))
	out.put_u8(clampi(total, 1, 255))
	var at: Vector2 = goal if is_aboard else goal - boat
	out.put_16(clampi(roundi(at.x * 100.0), -32767, 32767))
	out.put_16(clampi(roundi(at.y * 100.0), -32767, 32767))


static func read(data: StreamPeerBuffer, boat: Vector2, crates: int) -> ThrowRecord:
	var made: ThrowRecord = ThrowRecord.new()
	made.crate = clampi(data.get_u8(), 0, maxi(crates - 1, 0))
	var whom: int = data.get_u8()
	made.is_aboard = whom & 128 != 0
	made.by = whom & 15
	made.ticks = data.get_u8()
	made.total = maxi(data.get_u8(), 1)
	made.goal = Vector2(float(data.get_16()), float(data.get_16())) / 100.0
	made.goal += Vector2.ZERO if made.is_aboard else boat
	return made
