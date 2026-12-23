class_name Veil
extends RefCounted
## Nothing stands between the camera and the crew: scenery thins out to nothing where it would hide
## the boat, and where the camera passes right through it (look.gdshaderinc, veiled). The boat, the
## crew and the water never do.

const KEEP: StringName = &"never_veiled"
## Around the boat so much stays free (m), and the middle of the crew over the water.
const ROOM: float = 2.3
const HEAD_HEIGHT: float = 1.2
## A gorge wall opens only where it really covers the crew, or bare ground shows behind it.
const WALL_WIDTH: float = 0.5

static var _shaders: Dictionary[Shader, Shader] = {}
static var _solids: Dictionary[float, ShaderMaterial] = {}


## Where the camera and the boat are in this frame.
static func tell(eye: Vector3, boat: Vector3) -> void:
	RenderingServer.global_shader_parameter_set("eye_place", Vector4(eye.x, eye.y, eye.z, 1.0))
	RenderingServer.global_shader_parameter_set(
		"seen_place", Vector4(boat.x, boat.y + HEAD_HEIGHT, boat.z, ROOM)
	)


## No boat to keep in sight.
static func lift() -> void:
	RenderingServer.global_shader_parameter_set("eye_place", Vector4.ZERO)


## Everything under this node that is drawn with the shader of MeshKit gets the one with the veil,
## but what is in the group KEEP: a rock in the river has to be seen.
static func cover(root: Node, width: float = 1.0) -> void:
	if root.is_in_group(KEEP):
		return
	var wide: float = WALL_WIDTH if root is GorgeWalls else width
	for child: Node in root.get_children():
		cover(child, wide)
	var node: GeometryInstance3D = root as GeometryInstance3D
	if node == null:
		return
	if node.material_override != null:
		var own: ShaderMaterial = node.material_override as ShaderMaterial
		if own == MeshKit.solid():
			# The one everybody shares, the crew too: never change it.
			node.material_override = solid(wide)
		elif own != null and own.shader == MeshKit.SOLID:
			own.shader = veiled(MeshKit.SOLID)
			own.set_shader_parameter("veil_width", wide)
		return
	var mesh: Mesh = _mesh_of(node)
	if mesh == null or mesh.get_surface_count() != 1:
		return
	if mesh.surface_get_material(0) == MeshKit.solid():
		node.material_override = solid(wide)


static func solid(width: float = 1.0) -> ShaderMaterial:
	if not _solids.has(width):
		var made: ShaderMaterial = MeshKit.solid().duplicate()
		made.shader = veiled(MeshKit.SOLID)
		made.set_shader_parameter("veil_width", width)
		_solids[width] = made
	return _solids[width]


static func veiled(shader: Shader) -> Shader:
	if not _shaders.has(shader):
		var thin: Shader = Shader.new()
		thin.code = shader.code.replace("//QUALITY", "#define VEIL")
		_shaders[shader] = thin
	return _shaders[shader]


static func _mesh_of(node: GeometryInstance3D) -> Mesh:
	if node is MeshInstance3D:
		return (node as MeshInstance3D).mesh
	if node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		return (node as MultiMeshInstance3D).multimesh.mesh
	return null
