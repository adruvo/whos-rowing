class_name TroubleRecord
extends RefCounted
## The whole state of one trouble (Trouble): the captain's rules write it, it travels as it is in
## every snapshot, the views read it, and a guest who takes the helm goes on from it. The same ten
## bytes for all of them. What a field means for a kind is written in the rules of that kind.

## COMING: on the way, nothing has happened yet. HERE: it wants something. BUSY: it has something
## and runs. After that it is over: BEATEN by the crew, PLEASED with a crate, or it WON.
enum Phase { COMING, HERE, BUSY, BEATEN, PLEASED, WON }
## How it ended the last time this crew met it.
enum Mood { FIRST, BEATEN, PLEASED, WON }

const BYTES: int = 10
const NOBODY: int = -1
## Bits of twist: the other way it plays, and the side it comes from.
const VARIANT: int = 1
const OTHER_SIDE: int = 2

var kind: int = TroubleDefs.Kind.NONE
var twist: int = 0
var phase: Phase = Phase.COMING
var mood: Mood = Mood.FIRST
## True while place is in boat axes, else it is in the world.
var is_aboard: bool = false
## The player slot or seat it means, NOBODY for none.
var who: int = NOBODY
## A crate, NOBODY for none.
var goods: int = NOBODY
## A small number, 0..15.
var count: int = 0
## 0..1
var progress: float = 0.0
var place: Vector2 = Vector2.ZERO
## A direction (rad) or another small number, -3.1..3.1.
var way: float = 0.0


func is_over() -> bool:
	return phase >= Phase.BEATEN


func side() -> float:
	return 1.0 if twist & OTHER_SIDE else -1.0


func is_variant() -> bool:
	return twist & VARIANT != 0


func copy() -> TroubleRecord:
	var other: TroubleRecord = TroubleRecord.new()
	other.kind = kind
	other.twist = twist
	other.phase = phase
	other.mood = mood
	other.is_aboard = is_aboard
	other.who = who
	other.goods = goods
	other.count = count
	other.progress = progress
	other.place = place
	other.way = way
	return other


## Where it is in the world.
func world(boat: Vector2, heading: float) -> Vector2:
	if not is_aboard:
		return place
	var right: Vector2 = Vector2(cos(heading), -sin(heading))
	return boat + right * place.x + Vector2(sin(heading), cos(heading)) * place.y


## The mix of two pictures of the same one, t of the later.
static func blend(from: TroubleRecord, to: TroubleRecord, t: float) -> TroubleRecord:
	var mixed: TroubleRecord = to.copy()
	if from.kind == to.kind and from.is_aboard == to.is_aboard and from.phase == to.phase:
		mixed.place = from.place.lerp(to.place, t)
		mixed.progress = lerpf(from.progress, to.progress, t)
	return mixed


## Ten bytes. Places in the world go as an offset from the boat.
func write(out: StreamPeerBuffer, boat: Vector2) -> void:
	out.put_u8(kind | twist << 4 | int(is_aboard) << 6)
	out.put_u8(phase | (who + 1) << 3 | mood << 6)
	out.put_8(goods)
	out.put_u8(count)
	out.put_u8(clampi(roundi(progress * 255.0), 0, 255))
	var at: Vector2 = place if is_aboard else place - boat
	out.put_16(clampi(roundi(at.x * 100.0), -32767, 32767))
	out.put_16(clampi(roundi(at.y * 100.0), -32767, 32767))
	out.put_8(clampi(roundi(way * 40.0), -127, 127))


## Everything a broken or hostile sender made up is clamped, so any index is safe to use.
static func read(data: StreamPeerBuffer, boat: Vector2, players: int, crates: int) -> TroubleRecord:
	var made: TroubleRecord = TroubleRecord.new()
	var first: int = data.get_u8()
	made.kind = TroubleDefs.clamp_kind(first & 15)
	made.twist = (first >> 4) & 3
	made.is_aboard = (first >> 6) & 1 == 1
	var second: int = data.get_u8()
	made.phase = mini(second & 7, Phase.WON) as Phase
	made.who = clampi(((second >> 3) & 7) - 1, NOBODY, maxi(players, BoatSpec.MAX_SEATS))
	made.mood = (second >> 6) as Mood
	made.goods = clampi(data.get_8(), NOBODY, crates - 1)
	made.count = data.get_u8() & 15
	made.progress = float(data.get_u8()) / 255.0
	made.place = Vector2(float(data.get_16()), float(data.get_16())) / 100.0
	made.place += Vector2.ZERO if made.is_aboard else boat
	made.way = float(data.get_8()) / 40.0
	return made
