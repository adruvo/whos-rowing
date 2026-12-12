class_name CrateModel
extends Node3D
## A cargo crate with a silly label. One node per crate; the world view moves it.

const SIZE: float = 0.76
const FONT: Font = preload("res://assets/fonts/TitanOne-Regular.ttf")

var _wobble: float = 0.0
var _box: MeshInstance3D
var _type: int = 0
var _labels: Array[Label3D] = []


func build(type: int) -> void:
	_type = type
	var color: Color = CrateDefs.COLORS[type]
	var tool: SurfaceTool = MeshKit.begin()
	var half: float = SIZE * 0.5
	MeshKit.box(
		tool,
		Vector3(0.0, half, 0.0),
		Vector3.ONE * SIZE,
		color,
		Basis.IDENTITY,
		color.lightened(0.2)
	)
	var frame: Color = color.darkened(0.35)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			MeshKit.box(
				tool, Vector3(x * half, half, z * half), Vector3(0.1, SIZE + 0.04, 0.1), frame
			)
	for y: float in [0.05, SIZE - 0.05]:
		for side: float in [-1.0, 1.0]:
			MeshKit.box(tool, Vector3(side * half, y, 0.0), Vector3(0.09, 0.1, SIZE), frame)
			MeshKit.box(tool, Vector3(0.0, y, side * half), Vector3(SIZE, 0.1, 0.09), frame)
	_box = MeshKit.instance(tool)
	add_child(_box)
	_label(type, Vector3(0.0, half, half + 0.012), Vector3.ZERO)
	_label(type, Vector3(0.0, SIZE + 0.012, 0.0), Vector3(-PI * 0.5, 0.0, 0.0))


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for label: Label3D in _labels:
			label.text = tr(CrateDefs.label_key(_type))


func kick(amount: float = 0.3) -> void:
	_wobble = amount


func animate(delta: float) -> void:
	_wobble = move_toward(_wobble, 0.0, delta * 1.5)
	var squish: float = 1.0 + _wobble * sin(_wobble * 30.0)
	scale = Vector3(2.0 - squish, squish, 2.0 - squish)


func _label(type: int, at: Vector3, turn: Vector3) -> void:
	var label: Label3D = Label3D.new()
	label.text = tr(CrateDefs.label_key(type))
	_labels.append(label)
	label.font = FONT
	label.font_size = 44
	label.pixel_size = 0.0034
	label.outline_size = 0
	label.modulate = CrateDefs.COLORS[type].darkened(0.62)
	label.width = 190.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.line_spacing = -8.0
	label.position = at
	label.rotation = turn
	label.shaded = false
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	add_child(label)
