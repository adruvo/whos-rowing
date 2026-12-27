class_name TroubleLantern
extends Node3D
## Whoever makes trouble in a fog bank carries a lantern: a warm light that the fog does not hide,
## over the head, so the crew sees where they are before it sees who they are.

const COLOR: Color = Color("ffcf7a")
const OVER: float = 1.5

var _power: float = 0.0
var _time: float = 0.0


func _init() -> void:
	_ball(0.15, 1.0)
	_ball(0.42, 0.3)
	visible = false


func follow(head: Vector3, is_lit: bool, delta: float) -> void:
	_time += delta
	_power = move_toward(_power, 1.0 if is_lit else 0.0, delta * 1.5)
	visible = _power > 0.0
	if not visible:
		return
	global_position = head + Vector3.UP * OVER
	scale = Vector3.ONE * _power
	if not Juice.reduced_motion:
		position.x += sin(_time * 1.4) * 0.08


func _ball(size: float, alpha: float) -> void:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.blob(tool, Vector3.ZERO, Vector3.ONE * size, Color.WHITE, Basis(), 12, 8)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = tool.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(COLOR, alpha)
	paint.disable_fog = true
	if alpha < 1.0:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	node.material_override = paint
	add_child(node)
