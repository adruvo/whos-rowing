class_name CrateModel
extends Node3D
## A cargo crate with a silly label. One node per crate; the world view moves it.

const SIZE: float = 0.76
const LABEL_SIZE: int = 46
## What looks far out of its crate: a goat, bottles, an egg, a sack, a parrot, hens.
const LOOKS_OUT: Array[CrateDefs.Nature] = [
	CrateDefs.Nature.HOPS,
	CrateDefs.Nature.FIZZY,
	CrateDefs.Nature.COLD,
	CrateDefs.Nature.DRY,
	CrateDefs.Nature.MIMIC,
	CrateDefs.Nature.FLUTTERS,
]
const LABEL_WIDTH: float = 196.0
const FONT: Font = preload("res://assets/fonts/TitanOne-Regular.ttf")

var _wobble: float = 0.0
var _box: MeshInstance3D
var _type: int = 0
var _extras: CrateExtras = CrateExtras.new()
var _labels: Array[Label3D] = []
var _gold: MeshInstance3D
var _flag: MeshInstance3D
var _mark: int = 0


## The mark of the client this crate is for (Mail), 0 for none.
func show_mark(mark: int) -> void:
	if mark == _mark:
		return
	_mark = mark
	if _flag != null:
		_flag.queue_free()
		_flag = null
	if mark > 0:
		_flag = MarkKit.flag(mark)
		add_child(_flag)


## Somebody on a pier has put something else into it.
func change_type(type: int) -> void:
	if type == _type:
		return
	for child: Node in get_children():
		child.queue_free()
	_labels.clear()
	_flag = null
	_gold = null
	_mark = 0
	_extras = CrateExtras.new()
	build(type)


func has_rider() -> bool:
	return LOOKS_OUT.has(CrateDefs.nature(_type))


## Out of the river and worth double: a golden band around it, seen from far.
func set_golden(is_golden: bool) -> void:
	if not is_golden:
		if _gold != null:
			_gold.visible = false
		return
	if _gold == null:
		var tool: SurfaceTool = MeshKit.begin()
		var gold: Color = MeshKit.glossy(Color("ffcf33"), 0.8)
		var middle: Vector3 = Vector3(0.0, SIZE * 0.5, 0.0)
		MeshKit.box(tool, middle, Vector3(SIZE + 0.1, 0.16, SIZE + 0.1), gold)
		MeshKit.box(tool, middle, Vector3(0.16, SIZE + 0.1, SIZE + 0.1), gold)
		_gold = MeshKit.instance(tool)
		add_child(_gold)
	_gold.visible = true


func build(type: int) -> void:
	_type = type
	var color: Color = CrateDefs.COLORS[type]
	var tool: SurfaceTool = MeshKit.begin()
	var half: float = SIZE * 0.5
	add_child(_extras)
	if CrateDefs.nature(type) == CrateDefs.Nature.MELTS:
		_ice_block(color)
		return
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
	_boards(tool, color, frame)
	_box = MeshKit.instance(tool)
	add_child(_box)
	_label(type, Vector3(0.0, half, half + 0.012), Vector3.ZERO)
	_extras.build(type)
	if _extras.get_child_count() == 0:
		_label(type, Vector3(0.0, SIZE + 0.012, 0.0), Vector3(-PI * 0.5, 0.0, 0.0))


## Up close a crate is boards, not a painted cube: grooves between the boards on every side,
## a diagonal brace on the sides without a label and nail heads at the ends of the rails.
func _boards(tool: SurfaceTool, color: Color, frame: Color) -> void:
	var half: float = SIZE * 0.5
	var groove: Color = color.darkened(0.22)
	for y: float in [SIZE * 0.36, SIZE * 0.64]:
		for side: float in [-1.0, 1.0]:
			MeshKit.box(
				tool,
				Vector3(side * (half + 0.004), y, 0.0),
				Vector3(0.012, 0.022, SIZE - 0.1),
				groove
			)
			MeshKit.box(
				tool,
				Vector3(0.0, y, side * (half + 0.004)),
				Vector3(SIZE - 0.1, 0.022, 0.012),
				groove
			)
	for x: float in [-0.13, 0.13]:
		MeshKit.box(tool, Vector3(x, SIZE + 0.004, 0.0), Vector3(0.022, 0.012, SIZE - 0.1), groove)
	var slant: float = atan2(SIZE - 0.2, SIZE - 0.2)
	var brace: Vector3 = Vector3(0.022, (SIZE - 0.2) * sqrt(2.0), 0.085)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			tool,
			Vector3(side * (half + 0.012), half, 0.0),
			Vector3(brace.x, brace.y, brace.z),
			frame,
			Basis(Vector3.RIGHT, slant * side)
		)
	MeshKit.box(
		tool,
		Vector3(0.0, half, -half - 0.012),
		Vector3(brace.z, brace.y, brace.x),
		frame,
		Basis(Vector3.BACK, slant)
	)
	var nail: Color = Color("4a4540")
	for y: float in [0.05, SIZE - 0.05]:
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var at: Vector3 = Vector3(x * (half - 0.11), y, z * (half + 0.05))
				MeshKit.box(tool, at, Vector3(0.03, 0.03, 0.012), nail)


## Ice has no box around it, so everybody sees how much is left.
func _ice_block(color: Color) -> void:
	var half: float = SIZE * 0.5
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.box(
		tool, Vector3(0.0, half, 0.0), Vector3.ONE * SIZE, color, Basis.IDENTITY, Color("e6fbff")
	)
	var glass: StandardMaterial3D = MeshKit.material().duplicate()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(1.0, 1.0, 1.0, 0.66)
	glass.roughness = 0.12
	glass.cull_mode = BaseMaterial3D.CULL_BACK
	_box = MeshKit.instance(tool)
	_box.material_override = glass
	add_child(_box)
	# A fish that was in the way when the pond froze.
	var fish: SurfaceTool = MeshKit.begin()
	MeshKit.blob(
		fish, Vector3(0.05, half, 0.05), Vector3(0.2, 0.11, 0.07), Color("ff8a4c"), Basis(), 10, 6
	)
	MeshKit.tri(
		fish,
		Vector3(-0.12, half, 0.05),
		Vector3(-0.28, half + 0.12, 0.05),
		Vector3(-0.28, half - 0.12, 0.05),
		Color("e4572e"),
		Vector3.BACK
	)
	add_child(MeshKit.instance(fish, false))
	_label(_type, Vector3(0.0, SIZE + 0.012, 0.0), Vector3(-PI * 0.5, 0.0, 0.0))


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		for label: Label3D in _labels:
			label.text = tr(CrateDefs.label_key(_type))
			label.font_size = fitting_size(label.text)


## The biggest letters with which every word still fits on one line.
static func fitting_size(text: String) -> int:
	var widest: float = 1.0
	for word: String in text.split(" "):
		var wide: float = FONT.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
		widest = maxf(widest, wide)
	return mini(LABEL_SIZE, floori(float(LABEL_SIZE) * (LABEL_WIDTH - 4.0) / widest))


func kick(amount: float = 0.3) -> void:
	_wobble = amount


## stress and condition 0..1 are those of the sim's crate.
func animate(delta: float, stress: float = 0.0, condition: float = 1.0) -> void:
	_wobble = move_toward(_wobble, 0.0, delta * 1.5)
	var squish: float = 1.0 + _wobble * sin(_wobble * 30.0)
	scale = Vector3(2.0 - squish, squish, 2.0 - squish)
	if CrateDefs.nature(_type) == CrateDefs.Nature.MELTS:
		scale *= lerpf(0.42, 1.0, clampf(condition, 0.0, 1.0))
	else:
		_extras.animate(stress, delta)


func _label(type: int, at: Vector3, turn: Vector3) -> void:
	var label: Label3D = Label3D.new()
	label.text = tr(CrateDefs.label_key(type))
	_labels.append(label)
	label.font = FONT
	label.font_size = fitting_size(label.text)
	label.pixel_size = 0.0034
	label.outline_size = 0
	label.modulate = CrateDefs.COLORS[type].darkened(0.62)
	label.width = LABEL_WIDTH
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.line_spacing = -8.0
	label.position = at
	label.rotation = turn
	label.shaded = false
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	add_child(label)
