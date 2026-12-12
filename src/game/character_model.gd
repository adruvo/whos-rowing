class_name CharacterModel
extends Node3D
## A chunky low-poly rower, or a giant rubber duck for bot seats. Built from prisms and
## boxes; posed by the world view from the sim state, with squash and wobble on top.

const SHIRTS: PackedColorArray = [
	Color("ff5d5d"), Color("4cc9f0"), Color("ffc93c"), Color("b388ff"), Color("8fd14f")
]
const SKIN: Color = Color("ffd9b0")
const PANTS: Color = Color("3b4a6b")

var is_duck: bool = false

var _body: Node3D
var _arm_left: Node3D
var _arm_right: Node3D
var _squash: float = 0.0
var _time: float = 0.0


func build(slot: int, hat: String, duck: bool) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	is_duck = duck
	_body = Node3D.new()
	add_child(_body)
	var tool: SurfaceTool = MeshKit.begin()
	if duck:
		_duck(tool)
	else:
		_person(tool, SHIRTS[slot % SHIRTS.size()])
		_hat(tool, hat)
	_body.add_child(MeshKit.instance(tool))
	_arm_left = _arm(-1.0, duck, SHIRTS[slot % SHIRTS.size()])
	_arm_right = _arm(1.0, duck, SHIRTS[slot % SHIRTS.size()])
	_body.add_child(_arm_left)
	_body.add_child(_arm_right)


## Squash and stretch kick, for landings, grabs and bumps.
func squash(amount: float = 0.35) -> void:
	_squash = amount


## state is CrewMember.State. stroke -1..1 leans the rower with the oar, moving tells
## if the character walks or swims, carrying lifts the arms, stunned lays it down.
func pose(
	state: int, stroke: float, moving: bool, carrying: bool, stunned: bool, delta: float
) -> void:
	_time += delta
	_squash = move_toward(_squash, 0.0, delta * 1.8)
	var wave: float = sin(_time * 11.0)
	var lean: float = 0.0
	var arms: float = -1.1
	var spread: float = 0.0
	var lift: float = 0.0
	var tilt: float = 0.0
	match state:
		CrewMember.State.SEATED:
			lean = stroke * 0.42
			arms = -1.25 - stroke * 0.5
			lift = -0.32
		CrewMember.State.STANDING:
			arms = wave * 0.7 if moving else 0.0
			lift = absf(wave) * 0.07 if moving else 0.0
			if carrying:
				arms = -2.9
			if stunned:
				tilt = -1.45
				lift = -0.25
				arms = -2.6 + wave * 0.5
		CrewMember.State.SWIMMING:
			lift = -1.0 + wave * 0.05
			arms = -2.4 + sin(_time * 9.0) * 1.0
			spread = 0.5
			lean = 0.25 if moving else 0.0
		CrewMember.State.CLIMBING:
			lift = -0.5
			arms = -2.7
			lean = -0.5
	var squish: float = 1.0 - _squash * sin(_squash * 14.0 + 1.5)
	_body.scale = Vector3(2.0 - squish, squish, 2.0 - squish)
	_body.position.y = lerpf(_body.position.y, lift, minf(delta * 14.0, 1.0))
	_body.rotation.x = lerp_angle(_body.rotation.x, lean + tilt, minf(delta * 12.0, 1.0))
	var swing: float = wave * 0.7 if moving and state == CrewMember.State.STANDING else 0.0
	_arm_left.rotation = Vector3(arms + (swing if not carrying else 0.0), 0.0, -spread)
	_arm_right.rotation = Vector3(arms - (swing if not carrying else 0.0), 0.0, spread)


func _person(tool: SurfaceTool, shirt: Color) -> void:
	MeshKit.box(tool, Vector3(-0.13, 0.2, 0.0), Vector3(0.2, 0.4, 0.24), PANTS)
	MeshKit.box(tool, Vector3(0.13, 0.2, 0.0), Vector3(0.2, 0.4, 0.24), PANTS)
	MeshKit.prism(tool, Vector3(0.0, 0.38, 0.0), 0.3, 0.34, 0.26, 8, shirt.darkened(0.08))
	MeshKit.prism(tool, Vector3(0.0, 0.64, 0.0), 0.34, 0.25, 0.4, 8, shirt)
	MeshKit.prism(tool, Vector3(0.0, 1.04, 0.0), 0.24, 0.31, 0.16, 8, SKIN)
	MeshKit.prism(tool, Vector3(0.0, 1.2, 0.0), 0.31, 0.29, 0.24, 8, SKIN)
	MeshKit.prism(tool, Vector3(0.0, 1.44, 0.0), 0.29, 0.17, 0.12, 8, SKIN.darkened(0.04))
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			tool, Vector3(side * 0.12, 1.3, -0.29), Vector3(0.07, 0.11, 0.05), Color("2b2b2b")
		)
	MeshKit.box(tool, Vector3(0.0, 1.16, -0.3), Vector3(0.2, 0.045, 0.04), Color("b5533c"))


func _duck(tool: SurfaceTool) -> void:
	var yellow: Color = Color("ffd23f")
	MeshKit.prism(tool, Vector3(0.0, 0.1, 0.1), 0.34, 0.5, 0.3, 8, yellow.darkened(0.08))
	MeshKit.prism(tool, Vector3(0.0, 0.4, 0.1), 0.5, 0.36, 0.34, 8, yellow)
	MeshKit.prism(tool, Vector3(0.0, 0.74, -0.08), 0.26, 0.34, 0.2, 8, yellow)
	MeshKit.prism(tool, Vector3(0.0, 0.94, -0.08), 0.34, 0.24, 0.28, 8, yellow.lightened(0.1))
	MeshKit.box(tool, Vector3(0.0, 0.96, -0.46), Vector3(0.3, 0.1, 0.3), Color("ff8c42"))
	MeshKit.box(tool, Vector3(0.0, 0.44, 0.62), Vector3(0.22, 0.2, 0.26), yellow.darkened(0.05))
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			tool, Vector3(side * 0.16, 1.08, -0.36), Vector3(0.08, 0.12, 0.05), Color("2b2b2b")
		)


func _arm(side: float, duck: bool, shirt: Color) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = Vector3(side * 0.38, 0.72 if duck else 0.96, 0.0)
	var tool: SurfaceTool = MeshKit.begin()
	if duck:
		MeshKit.box(tool, Vector3(side * 0.06, -0.2, 0.0), Vector3(0.1, 0.44, 0.3), Color("f2b90f"))
	else:
		MeshKit.box(tool, Vector3(0.0, -0.17, 0.0), Vector3(0.16, 0.34, 0.18), shirt.darkened(0.12))
		MeshKit.box(tool, Vector3(0.0, -0.42, 0.0), Vector3(0.15, 0.18, 0.16), SKIN)
	pivot.add_child(MeshKit.instance(tool))
	return pivot


func _hat(tool: SurfaceTool, hat: String) -> void:
	var top: Vector3 = Vector3(0.0, 1.5, 0.0)
	match hat:
		"captain":
			MeshKit.prism(tool, top, 0.3, 0.36, 0.2, 8, Color.WHITE)
			MeshKit.box(
				tool, top + Vector3(0.0, 0.02, -0.3), Vector3(0.42, 0.05, 0.24), Color("22303f")
			)
			MeshKit.box(
				tool, top + Vector3(0.0, 0.1, -0.33), Vector3(0.12, 0.1, 0.04), Color("ffc93c")
			)
		"bucket":
			MeshKit.prism(tool, top + Vector3(0.0, -0.08, 0.0), 0.36, 0.28, 0.4, 8, Color("8d99a6"))
		"duck":
			MeshKit.prism(tool, top, 0.2, 0.16, 0.16, 6, Color("ffd23f"))
			MeshKit.prism(
				tool, top + Vector3(0.0, 0.14, -0.08), 0.12, 0.1, 0.14, 6, Color("ffd23f")
			)
			MeshKit.box(
				tool, top + Vector3(0.0, 0.2, -0.22), Vector3(0.1, 0.04, 0.1), Color("ff8c42")
			)
		"cone":
			MeshKit.box(
				tool, top + Vector3(0.0, 0.02, 0.0), Vector3(0.5, 0.05, 0.5), Color("ff7a1a")
			)
			MeshKit.prism(tool, top, 0.2, 0.05, 0.55, 8, Color("ff7a1a"))
			MeshKit.prism(tool, top + Vector3(0.0, 0.2, 0.0), 0.15, 0.11, 0.12, 8, Color.WHITE)
		"chef":
			MeshKit.prism(tool, top, 0.24, 0.24, 0.22, 8, Color.WHITE)
			MeshKit.prism(tool, top + Vector3(0.0, 0.22, 0.0), 0.36, 0.3, 0.24, 8, Color.WHITE)
		"crown":
			MeshKit.prism(tool, top, 0.28, 0.3, 0.14, 8, Color("ffc93c"))
			for spike: int in 5:
				var angle: float = TAU * float(spike) / 5.0
				var at: Vector3 = top + Vector3(cos(angle) * 0.24, 0.14, sin(angle) * 0.24)
				MeshKit.prism(tool, at, 0.07, 0.0, 0.18, 4, Color("ffdc7a"))
		"pirate":
			MeshKit.prism(tool, top, 0.44, 0.24, 0.12, 3, Color("22262b"), PI * 0.5)
			MeshKit.prism(tool, top + Vector3(0.0, 0.1, 0.0), 0.24, 0.2, 0.16, 8, Color("22262b"))
			MeshKit.box(tool, top + Vector3(0.0, 0.16, -0.24), Vector3(0.1, 0.1, 0.03), Color.WHITE)
