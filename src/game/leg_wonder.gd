class_name LegWonder
extends Node3D
## Plays the one thing a leg is remembered for (LegWonders): a mine cart that races over the
## river, a duck as big as a house that looks after the boat, a whale. Only for the eye, and the
## same for everybody: it follows from the river and from where the boat is.

## Something fell into the water: where, and how big the splash is.
signal splashed(at: Vector2, size: float)
## The moment to look at has come.
signal noticed(at: Vector3)
## A sound of it, with how much its pitch may differ.
signal sounded(sound: StringName, spread: float)

## It begins when the boat is so many seconds, and at least so far (m), before it.
const LEAD_SECONDS: float = 4.2
const LEAD: float = 14.0
## What stands on a bank leaves the picture long before the boat is there, so it begins earlier.
const BANK_SECONDS: float = 7.0
const BANK_LEAD: float = 40.0
## The camera looks up so far (m).
const LOOK_UP: float = 1.8
const LOOK_UP_SPAN: float = 2.8
const LOOK_UP_SKY: float = 3.0
## What goes over the river is looked up at from so far (m), before it begins.
const SPAN_SEEN: float = 52.0
const TWIN: PackedFloat32Array = [-1.0, 1.0]

## Which one (LegWonders).
var id: String = ""

var _scenery: RiverScenery
var _river: River
## Meters down the river.
var _y: float = 0.0
var _side: float = 1.0
var _half: float = 9.0
var _root: Node3D
var _parts: Array[Node3D] = []
var _time: float = 0.0
## Seconds since it began, negative before.
var _age: float = -1.0
var _done: int = 0


func steps(scenery: RiverScenery, river: River) -> Array[Callable]:
	_scenery = scenery
	_river = river
	_parts.clear()
	id = LegWonders.of(river.river_index, river.leg_index)
	return [_begin, _build, _pose.bind(Vector3.ZERO, 0.0)]


func _begin() -> void:
	_y = LegWonders.place(_river)
	_side = BankLife.landmark_place(_river).x
	_half = _river.half_width_at(_y)
	_root = Node3D.new()
	_root.name = "Wonder"
	_root.position = RiverScenery.to_world(_river, Vector2(_river.center_at(_y), _y))
	add_child(_root)


## Seconds since the boat set it off, negative before.
func age() -> float:
	return _age


## Meters down the river to it.
func place() -> float:
	return _y


## Its models. Each kind of wonder has its own.
func _build() -> void:
	pass


func _add(
	builder: Callable, at: Transform3D = Transform3D.IDENTITY, parent: Node3D = null
) -> Node3D:
	var tool: SurfaceTool = MeshKit.begin()
	builder.call(tool)
	var node: Node3D = MeshKit.instance(tool)
	node.transform = at
	(parent if parent != null else _root).add_child(node)
	_parts.append(node)
	return node


## On a bank, looking at the river with its +X, against the root. along: meters further down.
func _on_bank(
	out: float, along: float = 0.0, up_river: float = 0.0, side: float = 0.0
) -> Transform3D:
	var bank: float = _side if side == 0.0 else side
	var y: float = _y + along
	var x: float = _river.center_at(y) + bank * (_river.half_width_at(y) + out)
	var facing: float = (PI if bank > 0.0 else 0.0) - bank * up_river
	var at: Vector3 = Vector3(x, _scenery.ground(bank, out, y) - 0.1, -y)
	return Transform3D(Basis(Vector3.UP, facing), at - _root.position)


## A quad with UV.x across (first to second corner) and UV.y along.
func _sheet(tool: SurfaceTool, corners: Array[Vector3]) -> void:
	var uvs: PackedVector2Array = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for index: int in [0, 1, 2, 0, 2, 3]:
		tool.set_uv(uvs[index])
		tool.add_vertex(corners[index])


func _airy(tool: SurfaceTool, paint: ShaderMaterial) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 16.0
	return node


## boat: where it is in the world.
func update(snapshot: LegSnapshot, boat: Vector3, delta: float) -> void:
	if _river == null or _root == null:
		return
	_time += delta
	var ahead: float = _y - snapshot.boat_position.y
	var lead: float = maxf(snapshot.boat_velocity.y * LEAD_SECONDS, _least_lead())
	if _is_on_bank() or _is_in_the_sky():
		lead = maxf(snapshot.boat_velocity.y * BANK_SECONDS, BANK_LEAD)
	if _age >= 0.0:
		_age += delta
	elif ahead < lead and snapshot.phase == LegSim.Phase.RIVER:
		_age = 0.0
		noticed.emit(_focus())
	if absf(ahead) < 130.0 or id == "aurora":
		_pose(boat, ahead)


## How far (m) the camera looks up while it is before the bow, 0 when there is nothing to see.
func look_up(boat_y: float) -> float:
	var spans: bool = LegWonders.SPANS.has(id)
	if boat_y > _y - 2.0 or (_age < 0.0 and (not spans or boat_y < _y - SPAN_SEEN)):
		return 0.0
	if _is_in_the_sky():
		return LOOK_UP_SKY
	return LOOK_UP_SPAN if spans else LOOK_UP


func _is_in_the_sky() -> bool:
	return false


## At least so far before it (m) it begins, however slow the boat is.
func _least_lead() -> float:
	return LEAD


func _is_on_bank() -> bool:
	return false


## What the crew turns its heads to.
func _focus() -> Vector3:
	var mark: Node3D = _scenery.life.landmark
	if LegWonders.SPANS.has(id) or mark == null:
		return _root.position + Vector3(0.0, 6.0, 0.0)
	return mark.position + Vector3(0.0, 6.0, 0.0)


## True once, when it gets to this second.
func _cue(bit: int, at: float) -> bool:
	if _age < at or _done & (1 << bit) != 0:
		return false
	_done |= 1 << bit
	return true


func _splash(at: Vector3, size: float) -> void:
	splashed.emit(Vector2(at.x, -at.z), size)


## Everything where it belongs in this frame. ahead: meters from the boat to it, negative after it.
func _pose(_boat: Vector3, _ahead: float) -> void:
	pass
