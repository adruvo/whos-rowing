class_name SprayField
extends MultiMeshInstance3D
## A crowd of short-lived things that are set once and then move by themselves in the shader:
## drops, foam, rings, sheets of water. One draw call however many fly. The oldest makes
## room when all are in use.

var _next: int = 0
## Seconds a thing may live at most, to know when the field is empty.
var _busy_until: float = -1.0


func _init(shape: Mesh, shader: Shader, count: int, order: int) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = shape
	multimesh.instance_count = count
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("foam_map", Look.FOAM)
	paint.render_priority = order
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# They move every frame: never cull them by a stale box.
	custom_aabb = AABB(Vector3(-500.0, -60.0, -2000.0), Vector3(1000.0, 120.0, 4000.0))
	visible = false
	clear()


## speed: at the start. more: the third column, its meaning depends on the shader.
func emit(at: Vector3, speed: Vector3, life: float, size: float, more: Vector3) -> void:
	var now: float = WaterShape.clock
	multimesh.set_instance_transform(
		_next, Transform3D(Basis(speed, Vector3(now, life, size), more), at)
	)
	_next = (_next + 1) % multimesh.instance_count
	_busy_until = maxf(_busy_until, now + life)
	visible = true


## Call once per frame: an empty field is not drawn.
func rest() -> void:
	visible = WaterShape.clock < _busy_until


func clear() -> void:
	_busy_until = -1.0
	var gone: Transform3D = Transform3D(
		Basis(Vector3.ZERO, Vector3(-1000.0, 0.01, 0.0), Vector3.ZERO), Vector3.ZERO
	)
	for index: int in multimesh.instance_count:
		multimesh.set_instance_transform(index, gone)
