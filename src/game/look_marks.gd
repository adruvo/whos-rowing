class_name LookMarks
extends Node3D
## "Look there": a bouncing pointer in the world in the color of whoever pointed, seen
## through everything. One per player, the new one replaces the old.

const LIFE: float = 4.5

var _marks: Dictionary[int, Node3D] = {}
var _age: Dictionary[int, float] = {}
var _at: Dictionary[int, Vector3] = {}


func show_mark(slot: int, at: Vector3, color: Color) -> void:
	if not _marks.has(slot):
		_marks[slot] = _make(color)
		add_child(_marks[slot])
	_age[slot] = 0.0
	_at[slot] = at
	_marks[slot].visible = true


func is_shown(slot: int) -> bool:
	return _marks.has(slot) and _marks[slot].visible


func _process(delta: float) -> void:
	for slot: int in _marks:
		var mark: Node3D = _marks[slot]
		if not mark.visible:
			continue
		_age[slot] += delta
		var age: float = _age[slot]
		mark.visible = age < LIFE
		var bounce: float = 0.0 if Juice.reduced_motion else absf(sin(age * 5.0)) * 0.7
		mark.position = _at[slot] + Vector3(0.0, 1.0 + bounce, 0.0)
		mark.rotation.y = age * 2.4
		mark.scale = Vector3.ONE * minf(age * 7.0, 1.0) * minf((LIFE - age) * 5.0, 1.0)


func _make(color: Color) -> Node3D:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.prism(tool, Vector3.ZERO, 0.0, 0.62, 1.0, 8, color)
	MeshKit.prism(tool, Vector3(0.0, 1.0, 0.0), 0.62, 0.5, 0.2, 8, color.lightened(0.35))
	var node: MeshInstance3D = MeshKit.instance(tool, false)
	var paint: StandardMaterial3D = MeshKit.material().duplicate()
	paint.no_depth_test = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.disable_fog = true
	paint.render_priority = 10
	node.material_override = paint
	return node
