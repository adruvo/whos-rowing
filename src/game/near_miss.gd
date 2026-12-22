class_name NearMiss
extends RefCounted
## Notices when the boat slips past a rock with a hand's width to spare. Only for the show:
## it reads the river and what is on screen, so host and guests each see their own.

## Most room between hull and rock (m) and the least speed (m/s) that make it a close one.
const ROOM: float = 0.7
const SPEED: float = 2.4
## Quiet time after one, and after a bump (s): two in a row are not twice as funny.
const REST: float = 7.0
const AFTER_BUMP: float = 2.5
## A rock is passed when it is this far behind the middle of the boat (m). The crew has to
## shrink while it slides by, not when it is gone.
const BEHIND: float = 0.4

## Index of the rock -> least room so far.
var _rooms: Dictionary[int, float] = {}
var _rest: float = 0.0


## Forget the rocks around: this was no miss at all.
func bumped() -> void:
	_rooms.clear()
	_rest = maxf(_rest, AFTER_BUMP)


## Place of the rock the boat has just got past, Vector2.INF when there is none.
func watch(river: River, snapshot: LegSnapshot, delta: float) -> Vector2:
	_rest = maxf(_rest - delta, 0.0)
	var fast: bool = snapshot.boat_velocity.length() > SPEED
	if snapshot.phase != LegSim.Phase.RIVER or snapshot.air_ticks > 0 or not fast:
		_rooms.clear()
		return Vector2.INF
	var boat: Vector2 = snapshot.boat_position
	var along: Vector2 = Vector2(sin(snapshot.boat_heading), cos(snapshot.boat_heading))
	var found: Vector2 = Vector2.INF
	var index: int = river.first_rock_at(boat.y - 6.0)
	while index < river.rocks.size() and river.rocks[index].y < boat.y + 4.0:
		var rock: Vector3 = river.rocks[index]
		var at: Vector2 = Vector2(rock.x, rock.y)
		if rock.y > boat.y - BEHIND:
			var room: float = _rooms.get(index, INF)
			for offset: float in BoatSim.HULL_OFFSETS:
				var apart: float = (boat + along * offset).distance_to(at)
				room = minf(room, apart - rock.z - BoatSim.HULL_RADIUS)
			_rooms[index] = room
		elif _rooms.has(index):
			if _rooms[index] < ROOM and _rest <= 0.0:
				found = at
				_rest = REST
			_rooms.erase(index)
		index += 1
	return found
