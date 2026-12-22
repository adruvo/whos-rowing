class_name FogBackdrop
extends Node3D
## Depth for the fog: a wall with drifting banks and a hidden moon, silhouettes of the
## trees and lamps on the banks, and mist on the water. The wall stands where the engine's
## fog is solid and covers everything behind it. What is drawn on it comes only from the
## banks, so nobody can read a stump out of it: stumps are the wisp's secret.

const WALL: Shader = preload("res://src/game/fog_wall.gdshader")
const SHAPE: Shader = preload("res://src/game/fog_shape.gdshader")
const HALO: Shader = preload("res://src/game/fog_lamp.gdshader")
const MIST: Shader = preload("res://src/game/fog_mist.gdshader")
const FOG: Color = Color("8f89b9")
const GLOW: Color = Color("cfc3dc")
const HIGH: Color = Color("6d78b3")
const MOON: Color = Color("ffe8cc")
## Trees further away than this are not drawn, in pieces of river this long.
const SIGHT: float = 85.0
const PIECE: float = 32.0
const MIST_STEP: float = 3.6
## Half the height of a sheet of mist.
const MIST_HEIGHT: float = 1.0

var _materials: Array[ShaderMaterial] = []
var _places: Node3D


func _init() -> void:
	visible = false
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 64
	ball.rings = 32
	var wall: MeshInstance3D = MeshInstance3D.new()
	wall.mesh = ball
	wall.material_override = _paint(WALL, 1)
	_everywhere(wall)
	add_child(wall)


## trees and poles stand on the banks, lamps are the places of their flames.
func dress(river: River, trees: MultiMesh, poles: MultiMesh, lamps: Array[Transform3D]) -> void:
	if _places != null:
		_places.queue_free()
		_materials.resize(1)
	_places = Node3D.new()
	add_child(_places)
	_add(poles, _paint(SHAPE, 2))
	_add_pieces(trees, _paint(SHAPE, 2))
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_add(FenScenery.crowd_of(quad, lamps), _paint(HALO, 3))
	_add(FenScenery.crowd_of(quad, mist_places(river)), _paint(MIST, 4))


## The trees of the leg cut into pieces of river: the fog hides all but the nearest.
func _add_pieces(trees: MultiMesh, paint: ShaderMaterial) -> void:
	var pieces: Dictionary[int, Array] = {}
	for index: int in trees.instance_count:
		var place: Transform3D = trees.get_instance_transform(index)
		var piece: int = floori(-place.origin.z / PIECE)
		if not pieces.has(piece):
			var fresh: Array[Transform3D] = []
			pieces[piece] = fresh
		pieces[piece].append(place)
	for piece: int in pieces:
		var members: Array[Transform3D] = []
		members.assign(pieces[piece])
		var node: MultiMeshInstance3D = _add(FenScenery.crowd_of(trees.mesh, members), paint)
		node.custom_aabb = AABB()
		node.visibility_range_end = SIGHT


## Sheets of mist on the water, only where there is fog. Their lower edge, where they are
## fully soft, touches the water: a sheet that dips in would be cut off in a straight line.
static func mist_places(river: River) -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	var index: int = 0
	for bank: Vector2 in river.fogs:
		var y: float = bank.x - 4.0
		while y < bank.y + 10.0:
			index += 1
			var side: float = -1.0 if index % 2 == 0 else 1.0
			var out: float = 0.25 + RiverScenery.hash_of(index * 7) * 0.4
			var x: float = river.center_at(y) + side * river.half_width_at(y) * out
			var size: Vector3 = Vector3(
				5.0 + RiverScenery.hash_of(index * 11) * 3.0, MIST_HEIGHT, 1.0
			)
			places.append(
				Transform3D(
					Basis.from_scale(size),
					RiverScenery.to_world(river, Vector2(x, y), MIST_HEIGHT + 0.12)
				)
			)
			y += MIST_STEP
	return places


## thick: 0 clear, 1 in the fog. reach: meters to the solid fog.
func update(thick: float, reach: float, water_level: float) -> void:
	visible = thick > 0.005
	if not visible:
		return
	for paint: ShaderMaterial in _materials:
		paint.set_shader_parameter("thick", thick)
		paint.set_shader_parameter("reach", reach)
		paint.set_shader_parameter("water_level", water_level)


func _add(crowd: MultiMesh, paint: ShaderMaterial) -> MultiMeshInstance3D:
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = crowd
	node.material_override = paint
	_everywhere(node)
	_places.add_child(node)
	return node


func _paint(shader: Shader, order: int) -> ShaderMaterial:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = shader
	# Before the splashes and the wisp, which are never behind the wall.
	paint.render_priority = order - 20
	paint.set_shader_parameter("fog_color", FOG)
	paint.set_shader_parameter("glow_color", GLOW)
	paint.set_shader_parameter("high_color", HIGH)
	paint.set_shader_parameter("moon_color", MOON)
	paint.set_shader_parameter("motion", 0.2 if Juice.reduced_motion else 1.0)
	_materials.append(paint)
	return paint


## The shaders place these around the camera, the engine must not cull them.
static func _everywhere(node: GeometryInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
