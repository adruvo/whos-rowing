class_name WispLight
extends Node3D
## The wisp: a small friendly light that settles on one rower in the fog. Everybody sees
## whose turn it is to do the talking.

const COLOR: Color = Color("eaffb0")

var _at: Vector3 = Vector3.ZERO
var _power: float = 0.0
var _time: float = 0.0
var _light: OmniLight3D = OmniLight3D.new()
var _core: MeshInstance3D


func _init() -> void:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.blob(tool, Vector3.ZERO, Vector3.ONE * 0.17, Color.WHITE, Basis(), 10, 7)
	_core = MeshInstance3D.new()
	_core.mesh = tool.commit()
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = COLOR
	paint.disable_fog = true
	_core.material_override = paint
	add_child(_core)
	var halo: MeshInstance3D = MeshInstance3D.new()
	var ball: SurfaceTool = MeshKit.begin()
	MeshKit.blob(ball, Vector3.ZERO, Vector3.ONE * 0.36, Color.WHITE, Basis(), 12, 8)
	halo.mesh = ball.commit()
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(COLOR, 0.35)
	glow.disable_fog = true
	halo.material_override = glow
	_core.add_child(halo)
	_light.light_color = COLOR
	_light.omni_range = 8.0
	_light.shadow_enabled = false
	add_child(_light)
	visible = false


## Flies to a head position; shown false lets it fade.
func follow(head: Vector3, shown: bool, delta: float) -> void:
	_time += delta
	if shown and _power <= 0.0:
		_at = head + Vector3(0.0, 5.0, 0.0)
	_power = move_toward(_power, 1.0 if shown else 0.0, delta * 1.8)
	visible = _power > 0.0
	if not visible:
		return
	if shown:
		_at = _at.lerp(head, minf(delta * 4.5, 1.0))
	var sway: Vector3 = Vector3(sin(_time * 1.9), sin(_time * 2.7) * 0.6, cos(_time * 1.6)) * 0.14
	position = _at + (Vector3.ZERO if Juice.reduced_motion else sway)
	_core.scale = Vector3.ONE * _power * (1.0 + sin(_time * 5.0) * 0.08)
	_light.light_energy = _power * 0.55
