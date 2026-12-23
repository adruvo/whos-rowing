class_name WakeFoam
extends MeshInstance3D
## The foam a boat leaves behind: two arms that leave the bow and spread out, and the churn behind
## the stern. Three strips of points that drift apart and fade, one mesh.

const POINTS: int = 56
const LIFE: float = 4.2
const STEP: float = 0.075
const STRIPS: int = 3

## The triangles for so many points, the same every time.
static var _woven: Dictionary[int, PackedInt32Array] = {}

var _paint: ShaderMaterial = ShaderMaterial.new()
var _foam: ArrayMesh = ArrayMesh.new()
## Per strip a ring of points: where each began, how it drifts, how strong it is.
var _from: Array[PackedVector3Array] = []
var _drift: Array[PackedVector3Array] = []
var _power: PackedFloat32Array = PackedFloat32Array()
## When it began, and how far the boat had come by then.
var _born: PackedFloat32Array = PackedFloat32Array()
var _way: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _time: float = 0.0
var _clock: float = 0.0
var _rowed: float = 0.0


func _init() -> void:
	for strip: int in STRIPS:
		var points: PackedVector3Array = PackedVector3Array()
		points.resize(POINTS)
		_from.append(points)
		_drift.append(points.duplicate())
	_power.resize(POINTS)
	_born.resize(POINTS)
	_way.resize(POINTS)
	clear()
	_paint.shader = preload("res://src/game/wake.gdshader")
	_paint.set_shader_parameter("foam_map", Look.FOAM)
	mesh = _foam
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-500.0, -60.0, -2000.0), Vector3(1000.0, 120.0, 4000.0))


func clear() -> void:
	_born.fill(-1000.0)


## The boat is here now. moving: it makes foam. still_at: the height of the water at a place.
func follow(snapshot: LegSnapshot, moving: bool, still_at: Callable, delta: float) -> void:
	_time += delta
	_clock += delta
	var speed: float = snapshot.boat_velocity.length()
	_rowed += speed * delta
	if moving and speed > 0.5 and _clock > STEP:
		_clock = 0.0
		for strip: int in STRIPS:
			var side: float = [-1.0, 1.0, 0.0][strip]
			var local: Vector2 = Vector2(side * 1.0, 2.2) if strip < 2 else Vector2(0.0, -3.5)
			var from: Vector2 = snapshot.local_to_world(local)
			var out: Vector2 = snapshot.boat_right() * side * (0.55 + speed * 0.17)
			var world: Vector3 = Vector3(from.x, 0.0, -from.y)
			var level: float = still_at.call(world)
			world.y = level + 0.04
			_from[strip][_next] = world
			_drift[strip][_next] = Vector3(out.x, 0.0, -out.y)
		_born[_next] = _time - delta
		_power[_next] = clampf(speed / 3.6, 0.3, 1.0)
		_way[_next] = _rowed
		_next = (_next + 1) % POINTS
	_draw()


func set_rough(amount: float) -> void:
	_paint.set_shader_parameter("rough", amount)


## From the newest point to the oldest, wider and fainter as it gets older.
func _draw() -> void:
	_foam.clear_surfaces()
	var count: int = 0
	while count < POINTS and _time - _born[posmod(_next - 1 - count, POINTS)] <= LIFE:
		count += 1
	if count < 2:
		return
	var points: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var across: PackedVector2Array = PackedVector2Array()
	var kinds: PackedVector2Array = PackedVector2Array()
	points.resize(count * 2 * STRIPS)
	colors.resize(points.size())
	across.resize(points.size())
	kinds.resize(points.size())
	var line: PackedVector3Array = PackedVector3Array()
	line.resize(count)
	for strip: int in STRIPS:
		var from: PackedVector3Array = _from[strip]
		var drift: PackedVector3Array = _drift[strip]
		var kind: Vector2 = Vector2(float(strip) * 0.37, 0.0)
		for place: int in count:
			var index: int = posmod(_next - 1 - place, POINTS)
			line[place] = from[index] + drift[index] * (_time - _born[index])
		var to: int = strip * count * 2
		for place: int in count:
			var index: int = posmod(_next - 1 - place, POINTS)
			var part: float = (_time - _born[index]) / LIFE
			var along: Vector3 = line[mini(place + 1, count - 1)] - line[maxi(place - 1, 0)]
			var wide: float = 0.24 + part * 0.75 if strip < 2 else 0.95 + part * 1.1
			var beside: Vector3 = Vector3(-along.z, 0.0, along.x).normalized() * wide
			var fresh: float = _power[index] * pow(1.0 - part, 1.3) * minf(part * 12.0, 1.0)
			var color: Color = Color(1.0, 1.0, 1.0, fresh)
			points[to] = line[place] - beside
			points[to + 1] = line[place] + beside
			colors[to] = color
			colors[to + 1] = color
			across[to] = Vector2(0.0, _way[index])
			across[to + 1] = Vector2(1.0, _way[index])
			kinds[to] = kind
			kinds[to + 1] = kind
			to += 2
	_commit(points, colors, across, kinds, count)


## A speck nobody sees at a place, so the graphics card has met the shader before it is needed.
func rehearse(at: Vector3) -> void:
	_foam.clear_surfaces()
	var points: PackedVector3Array = PackedVector3Array()
	for corner: int in 4 * STRIPS:
		points.append(at + Vector3(0.001 * float(corner % 2), 0.0, 0.001 * float(corner)))
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(points.size())
	colors.fill(Color(1.0, 1.0, 1.0, 0.0))
	var flat: PackedVector2Array = PackedVector2Array()
	flat.resize(points.size())
	_commit(points, colors, flat, flat, 2)


func rest() -> void:
	_foam.clear_surfaces()


func _commit(
	points: PackedVector3Array,
	colors: PackedColorArray,
	across: PackedVector2Array,
	kinds: PackedVector2Array,
	count: int
) -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = across
	arrays[Mesh.ARRAY_TEX_UV2] = kinds
	arrays[Mesh.ARRAY_INDEX] = _weave(count)
	_foam.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


static func _weave(count: int) -> PackedInt32Array:
	if _woven.has(count):
		return _woven[count]
	var indices: PackedInt32Array = PackedInt32Array()
	for strip: int in STRIPS:
		for place: int in count - 1:
			var a: int = (strip * count + place) * 2
			indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	_woven[count] = indices
	return indices
