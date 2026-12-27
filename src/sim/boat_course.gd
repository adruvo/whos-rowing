class_name BoatCourse
extends RefCounted
## Where the boat is going if nobody touches an oar: the current carries it, the way
## through the water fades, the turn dies down. Shown to the crew as a line on the water,
## so everybody sees what the last strokes did before the rock does.

const POINTS: int = 8
const STEP_SECONDS: float = 0.42
## Share of the turn and of the way through the water that is left after a second.
const TURN_LEFT: float = 0.3
const WAY_LEFT: float = 0.72
## The line starts in front of the bow, not under the crates.
const BOW: float = 4.6

var points: PackedVector2Array = PackedVector2Array()
## Where the bow moves at each point. Not where it looks: a boat that lies across the
## river still goes down it.
var headings: PackedFloat32Array = PackedFloat32Array()
## First point that touches a rock or the bank, -1 when the way is clear.
var hit: int = -1


## sight: only obstacles this far from the boat count, for crews in the fog.
func predict(
	river: River,
	position: Vector2,
	velocity: Vector2,
	heading: float,
	turn: float,
	sight: float = INF
) -> void:
	points.clear()
	headings.clear()
	hit = -1
	var at: Vector2 = position
	var angle: float = heading
	var ahead: Vector2 = Vector2(sin(heading), cos(heading))
	var way: float = maxf((velocity - river.water_velocity(position)).dot(ahead), 0.0)
	var last: Vector2 = at + ahead * BOW
	for index: int in POINTS:
		angle += turn * STEP_SECONDS
		turn *= pow(TURN_LEFT, STEP_SECONDS)
		way *= pow(WAY_LEFT, STEP_SECONDS)
		ahead = Vector2(sin(angle), cos(angle))
		at += (river.water_velocity(at) + ahead * way) * STEP_SECONDS
		var bow: Vector2 = at + ahead * BOW
		points.append(bow)
		var moved: Vector2 = bow - last
		headings.append(atan2(moved.x, moved.y) if moved.length() > 0.05 else angle)
		last = bow
		var later: float = float(index + 1) * STEP_SECONDS * float(LegSim.TICKS_PER_SECOND)
		if hit < 0 and bow.distance_to(position) < sight and is_blocked(river, bow, later):
			hit = index


## ahead: ticks from now, for the floes that move.
static func is_blocked(river: River, point: Vector2, ahead: float = 0.0) -> bool:
	var reach: float = BoatSim.HULL_RADIUS
	if not river.floe_gates.is_empty():
		for floe: Vector3 in river.floes_near(point.y, 4.0, ahead):
			if Vector2(floe.x, floe.y).distance_to(point) < floe.z + reach:
				return true
	var edges: Vector2 = river.edges_at(point)
	if point.x < edges.x + reach * 0.5 or point.x > edges.y - reach * 0.5:
		return true
	var index: int = river.first_rock_at(point.y - 4.0)
	while index < river.rocks.size() and river.rocks[index].y <= point.y + 4.0:
		var rock: Vector3 = river.rocks[index]
		if Vector2(rock.x, rock.y).distance_to(point) < rock.z + reach:
			return true
		index += 1
	return false
