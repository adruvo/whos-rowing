class_name PierClient
extends Node3D
## Somebody who waits on a pier for a parcel: waves at the boat, catches, hops about when it is the
## right one, shakes both fists when it is not, and throws something back. Only reads snapshots.

const SIZE: float = 1.5
const DECK: float = 0.7
## A served client goes on being glad for so long (s).
const GLAD: float = 3.0
const SIGHT: float = 75.0

var index: int = 0

var _place: Vector4 = Vector4.ZERO
var _body: Node3D
var _arms: Array[Node3D] = []
var _time: float = 0.0
var _glad: float = 0.0
var _angry: float = 0.0
var _threw: float = 0.0
var _was_served: bool = false
var _held: bool = false


func build(river: River, number: int) -> void:
	index = number
	_place = river.piers[number]
	_time = float(number) * 1.7
	position = RiverScenery.to_world(river, Vector2(_place.x, _place.y), DECK)
	var tint: Color = MarkKit.color_of(roundi(_place.w))
	_body = ActFigures.part("villager", tint)
	_body.scale = Vector3.ONE * SIZE
	_body.add_child(ActFigures.part("legs"))
	for side: float in [-1.0, 1.0]:
		var arm: Node3D = ActFigures.part("arm")
		arm.position = Vector3(side * 0.27, 0.5, 0.0)
		_body.add_child(arm)
		_arms.append(arm)
	add_child(_body)


## boat: where it is in the world.
func update(snapshot: LegSnapshot, boat: Vector3, delta: float) -> void:
	var away: float = snapshot.boat_position.y - _place.y
	visible = away > -SIGHT and away < 26.0
	if not visible:
		return
	_time += delta
	var is_served: bool = snapshot.served & (1 << index) != 0
	if is_served and not _was_served:
		_glad = GLAD
	_was_served = is_served
	var holds: bool = _holds(snapshot)
	if holds and not is_served:
		_angry = 0.9
	if _held and not holds:
		_threw = 0.45
	_held = holds
	_glad = maxf(_glad - delta, 0.0)
	_angry = maxf(_angry - delta, 0.0)
	_threw = maxf(_threw - delta, 0.0)
	var way: Vector3 = boat - position
	var yaw: float = atan2(-way.x, -way.z)
	_body.rotation.y = lerp_angle(_body.rotation.y, yaw, minf(delta * 6.0, 1.0))
	_pose(is_served)


## Between the catch and the throw a crate is nowhere else than in these hands.
func _holds(snapshot: LegSnapshot) -> bool:
	for id: int in snapshot.crate_zone.size():
		if snapshot.crate_zone[id] == CrateState.Zone.AIR and snapshot.throw_of(id) == null:
			var at: Vector2 = snapshot.boat_position + snapshot.crate_position[id]
			if at.distance_to(Vector2(_place.x, _place.y)) < 1.0:
				return true
	return false


func _pose(is_served: bool) -> void:
	var hop: float = 0.0
	var lift: Vector2 = Vector2(0.25, 0.25)
	var out: float = 0.2
	if _held:
		lift = Vector2(2.75, 2.75)
		out = 0.1
	elif _threw > 0.0:
		lift = Vector2.ONE * lerpf(0.9, 2.9, _threw / 0.45)
	elif _glad > 0.0:
		hop = absf(sin(_time * 8.0)) * 0.3
		lift = Vector2(2.6, 2.6)
		out = 0.5
	elif _angry > 0.0:
		lift = Vector2(2.2 + 0.5 * sin(_time * 26.0), 2.2 - 0.5 * sin(_time * 26.0))
	elif not is_served:
		# One arm points at the sign, the other one waves.
		lift = Vector2(2.7 + 0.35 * sin(_time * 7.0), 1.2)
		out = 0.35
	else:
		lift.x = 2.5 + 0.3 * sin(_time * 4.0)
	_body.position.y = 0.42 * SIZE + hop
	for side: int in 2:
		var up: float = lift.x if side == 0 else lift.y
		var sway: float = out * (-1.0 if side == 0 else 1.0)
		_arms[side].basis = Basis.from_euler(Vector3(PI - up, 0.0, sway))
