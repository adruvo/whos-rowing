class_name CustomsKit
extends RefCounted
## The river customs: a tidy blue launch with a lamp and a flag, and the inspector, all chin and
## cap,
## with a brass telescope as long as his arm.

const NAVY: Color = Color("2d4a73")
const WHITE: Color = Color("f4efe3")
const BRASS: Color = Color("d9a441")
const SKIN: Color = Color("e9b48c")
const HAIR: Color = Color("5b5f6b")
const HEAD_Y: float = 1.2
const DECK: float = 0.3


static func inspector() -> Puppet:
	var one: Puppet = Puppet.new()
	one.setup(
		"inspector",
		_trunk,
		_skull,
		Vector3(0.0, HEAD_Y, -0.02),
		Vector3(0.33, 0.36, 0.32),
		SKIN,
		HAIR
	)
	var sleeve: Color = MeshKit.glossy(NAVY.lightened(0.08), 0.3)
	for side: float in [-1.0, 1.0]:
		one.add_arm(side, Vector3(0.3, 0.8, -0.02), Vector2(0.28, 0.28), 0.085, [sleeve, WHITE])
	return one


static func _trunk(tool: SurfaceTool) -> void:
	var coat: Color = MeshKit.glossy(NAVY, 0.3)
	(
		CrewBody
		. lathe(
			tool,
			Vector3.ZERO,
			[
				Vector2(0.0, 0.33),
				Vector2(0.05, 0.38),
				Vector2(0.4, 0.35),
				Vector2(0.78, 0.28),
				Vector2(0.92, 0.13),
			],
			[coat],
			0.86,
			Basis.IDENTITY,
			18
		)
	)
	for button: int in 3:
		for side: float in [-1.0, 1.0]:
			MeshKit.blob(
				tool,
				Vector3(side * 0.09, 0.26 + 0.2 * float(button), -0.3 + 0.02 * float(button)),
				Vector3.ONE * 0.034,
				MeshKit.glossy(BRASS, 0.8),
				Basis(),
				8,
				6
			)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			tool,
			Vector3(side * 0.27, 0.84, -0.02),
			Vector3(0.2, 0.05, 0.2),
			MeshKit.glossy(BRASS, 0.7)
		)


static func _skull(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3.ZERO, Vector3(0.33, 0.36, 0.32), SKIN, Basis(), 22, 15)
	# The chin goes first through every door.
	MeshKit.blob(tool, Vector3(0.0, -0.26, -0.12), Vector3(0.22, 0.17, 0.22), SKIN, Basis(), 14, 10)
	MeshKit.blob(tool, Vector3(0.0, 0.0, -0.36), Vector3(0.06, 0.1, 0.1), Color("d98f70"))
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(side * 0.33, -0.02, 0.0), Vector3(0.05, 0.08, 0.06), SKIN)
		# A moustache with corners.
		MeshKit.blob(
			tool,
			Vector3(side * 0.13, -0.12, -0.33),
			Vector3(0.15, 0.045, 0.06),
			HAIR,
			Basis(Vector3.BACK, side * 0.25),
			10,
			7
		)
	var cap: Color = MeshKit.glossy(NAVY, 0.35)
	CrewBody.lathe(
		tool,
		Vector3(0.0, 0.18, 0.02),
		[
			Vector2(0.0, 0.34),
			Vector2(0.12, 0.33),
			Vector2(0.14, 0.44),
			Vector2(0.22, 0.42),
			Vector2(0.26, 0.02)
		],
		[MeshKit.glossy(BRASS, 0.6), WHITE, WHITE, WHITE],
		1.0,
		Basis(Vector3.RIGHT, 0.14),
		20
	)
	MeshKit.box(
		tool, Vector3(0.0, 0.2, -0.36), Vector3(0.44, 0.035, 0.22), cap, Basis(Vector3.RIGHT, -0.2)
	)
	MeshKit.blob(
		tool, Vector3(0.0, 0.3, -0.34), Vector3(0.06, 0.07, 0.03), MeshKit.glossy(BRASS, 0.8)
	)


## The launch, bow along -Z.
static func launch(tool: SurfaceTool) -> void:
	var hull: Color = MeshKit.glossy(NAVY, 0.45)
	var lines: Array[Vector3] = [
		Vector3(0.0, 0.62, -2.0),
		Vector3(0.62, 0.5, -1.1),
		Vector3(0.8, 0.42, 0.0),
		Vector3(0.74, 0.42, 1.25),
	]
	var keel: Array[Vector3] = [
		Vector3(0.0, -0.3, -1.45),
		Vector3(0.36, -0.35, -0.9),
		Vector3(0.5, -0.35, 0.0),
		Vector3(0.5, -0.35, 1.15),
	]
	for side: float in [-1.0, 1.0]:
		var turn: Vector3 = Vector3(side, 1.0, 1.0)
		for part: int in 3:
			MeshKit.quad(
				tool,
				lines[part] * turn,
				lines[part + 1] * turn,
				keel[part + 1] * turn,
				keel[part] * turn,
				hull,
				Vector3(side, 0.0, -0.2)
			)
			var from: Vector3 = lines[part] * turn
			var to: Vector3 = lines[part + 1] * turn
			var way: Vector3 = (to - from).normalized()
			var basis: Basis = Basis(way.cross(Vector3.BACK).normalized(), way, Vector3.UP)
			MeshKit.prism_along(
				tool,
				from,
				basis.orthonormalized(),
				Vector2(0.055, 0.055),
				from.distance_to(to),
				MeshKit.glossy(WHITE, 0.4)
			)
			var inner: Vector3 = Vector3(0.0, DECK, from.z)
			var inner_to: Vector3 = Vector3(0.0, DECK, to.z)
			var edge: Vector3 = Vector3(from.x * 0.92, DECK, from.z)
			var edge_to: Vector3 = Vector3(to.x * 0.92, DECK, to.z)
			MeshKit.quad(tool, inner, edge, edge_to, inner_to, Color("c99a66"), Vector3.UP)
	var stern: Array[Vector3] = [
		Vector3(-0.74, 0.42, 1.25),
		Vector3(0.74, 0.42, 1.25),
		Vector3(0.5, -0.35, 1.15),
		Vector3(-0.5, -0.35, 1.15),
	]
	MeshKit.quad(tool, stern[0], stern[1], stern[2], stern[3], hull, Vector3.BACK)
	MeshKit.box(tool, Vector3(0.0, 0.5, 0.95), Vector3(0.7, 0.4, 0.42), MeshKit.glossy(WHITE, 0.3))
	MeshKit.prism(tool, Vector3(0.0, 0.6, 1.15), 0.035, 0.028, 1.5, 7, Color("8a5a35"))
	for stripe: int in 3:
		var ink: Color = [NAVY.lightened(0.15), WHITE, BRASS][stripe]
		MeshKit.box(
			tool, Vector3(0.0, 1.98 - 0.13 * float(stripe), 1.5), Vector3(0.03, 0.13, 0.66), ink
		)


static func telescope(tool: SurfaceTool) -> void:
	# Along -Z from the eye.
	var along: Basis = Basis(Vector3.RIGHT, -PI * 0.5)
	var brass: Color = MeshKit.glossy(BRASS, 0.85)
	MeshKit.prism_along(tool, Vector3.ZERO, along, Vector2(0.05, 0.06), 0.34, brass)
	MeshKit.prism_along(
		tool, Vector3(0.0, 0.0, -0.32), along, Vector2(0.075, 0.08), 0.34, MeshKit.glossy(NAVY, 0.5)
	)
	MeshKit.prism_along(tool, Vector3(0.0, 0.0, -0.64), along, Vector2(0.1, 0.12), 0.3, brass)
	MeshKit.blob(
		tool,
		Vector3(0.0, 0.0, -0.93),
		Vector3(0.1, 0.1, 0.03),
		MeshKit.glossy(Color("bfe6f2"), 0.9)
	)


static func book(tool: SurfaceTool) -> void:
	MeshKit.box(tool, Vector3.ZERO, Vector3(0.34, 0.05, 0.44), Color("8c2f39"))
	MeshKit.box(tool, Vector3(0.0, 0.035, 0.0), Vector3(0.3, 0.04, 0.4), WHITE)
