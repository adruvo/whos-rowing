class_name ActFigures
extends RefCounted
## The bodies of the small scenes on the banks (BankActs), built in code: a villager with arms
## that move, a goose, a cow, a bear, penguins, frogs and their props. All look toward -Z and
## stand on the ground at their origin. Meshes are shared, a river uses each a few times.

const SKIN: Color = Color("f2b98a")
const STRAW: Color = Color("e8cf8a")
const FUR: Color = Color("8a5a36")
const EYE: Color = Color("2a2226")

static var _meshes: Dictionary[String, ArrayMesh] = {}


## A node with the mesh of this name. tint: the shirt of a villager.
static func part(id: String, tint: Color = Color.WHITE) -> MeshInstance3D:
	var key: String = id + tint.to_html() if id == "villager" else id
	if not _meshes.has(key):
		var tool: SurfaceTool = MeshKit.begin()
		_build(tool, id, tint)
		_meshes[key] = MeshKit.commit(tool)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = _meshes[key]
	node.visibility_range_end = 62.0
	return node


static func _build(tool: SurfaceTool, id: String, tint: Color) -> void:
	match id:
		"villager":
			_villager(tool, tint)
		"arm":
			MeshKit.blob(
				tool, Vector3(0.0, 0.2, 0.0), Vector3(0.075, 0.25, 0.075), SKIN, Basis(), 8, 6
			)
			MeshKit.blob(tool, Vector3(0.0, 0.45, 0.0), Vector3.ONE * 0.1, SKIN, Basis(), 8, 6)
		"legs":
			for side: float in [-0.12, 0.12]:
				MeshKit.prism(tool, Vector3(side, -0.42, 0.0), 0.08, 0.1, 0.44, 8, Color("4b5670"))
				MeshKit.blob(
					tool,
					Vector3(side, -0.42, -0.06),
					Vector3(0.1, 0.08, 0.17),
					Color("4a3328"),
					Basis(),
					8,
					5
				)
		"rod":
			MeshKit.prism(tool, Vector3.ZERO, 0.035, 0.012, 2.9, 6, Color("a97a45"))
		"boot":
			_boot(tool)
		"stump":
			MeshKit.prism(tool, Vector3(0.0, -0.3, 0.0), 0.42, 0.36, 0.75, 10, RiverProps.WOOD_DARK)
			MeshKit.prism(tool, Vector3(0.0, 0.45, 0.0), 0.34, 0.33, 0.03, 10, Color("d9b27c"))
		"goose":
			_goose(tool)
		"wing":
			MeshKit.blob(
				tool,
				Vector3(0.34, 0.0, 0.1),
				Vector3(0.38, 0.04, 0.22),
				Color("eef0ee"),
				Basis(),
				9,
				5
			)
		"plank":
			MeshKit.box(tool, Vector3(0.0, 0.0, -0.9), Vector3(0.6, 0.1, 3.6), RiverProps.WOOD)
			for post: float in [-1.4, 0.4]:
				MeshKit.prism(
					tool, Vector3(0.0, -1.9, post), 0.11, 0.1, 1.9, 8, RiverProps.WOOD_DARK
				)
		"cow":
			_cow(tool)
		"cow_head":
			_cow_head(tool)
		"bear":
			_bear(tool)
		"paw":
			MeshKit.blob(
				tool, Vector3(0.0, 0.3, 0.0), Vector3(0.15, 0.36, 0.15), FUR, Basis(), 9, 6
			)
			MeshKit.blob(
				tool, Vector3(0.0, 0.6, -0.04), Vector3(0.16, 0.14, 0.12), FUR.darkened(0.3)
			)
		"penguin":
			_penguin(tool)
		"frog":
			_frog(tool)
		"lily":
			MeshKit.prism(tool, Vector3(0.0, 0.0, 0.0), 0.6, 0.56, 0.05, 11, Color("5f9a48"))
			MeshKit.blob(
				tool,
				Vector3(0.36, 0.1, 0.2),
				Vector3(0.12, 0.1, 0.12),
				Color("f6b7cf"),
				Basis(),
				7,
				4
			)
		"drift":
			MeshKit.blob(
				tool,
				Vector3(0.0, -0.25, 0.0),
				Vector3(2.5, 0.75, 1.1),
				Color("eef6fc"),
				Basis(),
				16,
				8
			)


## Eyes with a bit of white in them, so a face reads from a boat.
static func _eyes(tool: SurfaceTool, at: Vector3, apart: float, size: float) -> void:
	for side: float in [-1.0, 1.0]:
		var eye: Vector3 = at + Vector3(side * apart, 0.0, 0.0)
		MeshKit.blob(tool, eye, Vector3(1.0, 1.15, 0.6) * size, Color.WHITE, Basis(), 9, 6)
		MeshKit.blob(
			tool,
			eye + Vector3(0.0, 0.0, -size * 0.45),
			Vector3.ONE * size * 0.5,
			EYE,
			Basis(),
			7,
			5
		)


## Hips at the origin, legs come as a part of their own.
static func _villager(tool: SurfaceTool, shirt: Color) -> void:
	MeshKit.blob(tool, Vector3(0.0, 0.06, 0.0), Vector3(0.24, 0.18, 0.2), Color("4b5670"))
	MeshKit.blob(tool, Vector3(0.0, 0.34, 0.0), Vector3(0.29, 0.34, 0.24), shirt)
	MeshKit.blob(tool, Vector3(0.0, 0.88, 0.0), Vector3(0.32, 0.3, 0.3), SKIN)
	MeshKit.blob(tool, Vector3(0.0, 0.84, -0.3), Vector3(0.07, 0.07, 0.08), Color("e59a72"))
	_eyes(tool, Vector3(0.0, 0.93, -0.26), 0.11, 0.075)
	MeshKit.blob(tool, Vector3(0.0, 0.75, -0.27), Vector3(0.14, 0.045, 0.05), Color("6b4128"))
	MeshKit.prism(tool, Vector3(0.0, 1.05, 0.0), 0.5, 0.48, 0.05, 14, STRAW)
	MeshKit.prism(tool, Vector3(0.0, 1.09, 0.0), 0.29, 0.23, 0.2, 14, STRAW)
	MeshKit.prism(tool, Vector3(0.0, 1.09, 0.0), 0.3, 0.29, 0.06, 14, Color("c8503c"))


static func _boot(tool: SurfaceTool) -> void:
	var leather: Color = Color("6e4a2c")
	MeshKit.prism(tool, Vector3(0.0, 0.0, 0.0), 0.17, 0.2, 0.46, 10, leather)
	MeshKit.blob(tool, Vector3(0.0, 0.05, -0.17), Vector3(0.17, 0.13, 0.3), leather)
	MeshKit.box(tool, Vector3(0.0, -0.08, -0.12), Vector3(0.32, 0.07, 0.58), Color("33241b"))
	MeshKit.prism(tool, Vector3(0.0, 0.42, 0.0), 0.22, 0.22, 0.07, 10, Color("8f6840"))


static func _goose(tool: SurfaceTool) -> void:
	var white: Color = Color("f7f8f4")
	var orange: Color = Color("f39a2c")
	MeshKit.blob(tool, Vector3(0.0, 0.5, 0.1), Vector3(0.26, 0.26, 0.44), white)
	MeshKit.blob(tool, Vector3(0.0, 0.62, 0.52), Vector3(0.12, 0.09, 0.16), white, Basis(), 9, 6)
	# The neck reaches forward: it means business.
	var lean: Basis = Basis(Vector3.RIGHT, -0.95)
	MeshKit.prism_along(tool, Vector3(0.0, 0.6, -0.2), lean, Vector2(0.11, 0.08), 0.62, white)
	MeshKit.blob(tool, Vector3(0.0, 1.0, -0.75), Vector3(0.12, 0.12, 0.16), white, Basis(), 10, 7)
	MeshKit.blob(tool, Vector3(0.0, 1.02, -0.97), Vector3(0.07, 0.035, 0.16), orange, Basis(), 8, 5)
	MeshKit.blob(tool, Vector3(0.0, 0.94, -0.93), Vector3(0.06, 0.03, 0.13), orange, Basis(), 8, 5)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(side * 0.1, 1.06, -0.8), Vector3.ONE * 0.035, EYE, Basis(), 6, 4)
		MeshKit.prism(tool, Vector3(side * 0.12, 0.0, 0.1), 0.035, 0.035, 0.34, 6, orange)
		MeshKit.box(tool, Vector3(side * 0.12, 0.02, 0.0), Vector3(0.16, 0.04, 0.26), orange)


static func _cow(tool: SurfaceTool) -> void:
	var white: Color = Color("f6f1e6")
	var dark: Color = Color("4a3a36")
	MeshKit.blob(tool, Vector3(0.0, 1.05, 0.2), Vector3(0.55, 0.52, 0.95), white, Basis(), 16, 11)
	for spot: Vector3 in [
		Vector3(0.36, 1.2, -0.2), Vector3(-0.38, 1.12, 0.5), Vector3(0.3, 1.0, 0.8)
	]:
		MeshKit.blob(tool, spot, Vector3(0.22, 0.26, 0.3), dark, Basis(), 9, 7)
	for leg: Vector2 in [
		Vector2(-0.3, -0.42), Vector2(0.3, -0.42), Vector2(-0.3, 0.82), Vector2(0.3, 0.82)
	]:
		MeshKit.prism(tool, Vector3(leg.x, 0.1, leg.y), 0.1, 0.14, 0.7, 8, white)
		MeshKit.prism(tool, Vector3(leg.x, 0.0, leg.y), 0.12, 0.11, 0.14, 8, dark)
	MeshKit.blob(tool, Vector3(0.0, 0.62, 0.55), Vector3(0.2, 0.14, 0.2), Color("f0a8a0"))
	var tail: Basis = Basis(Vector3.RIGHT, 2.7)
	MeshKit.prism_along(tool, Vector3(0.0, 1.3, 1.12), tail, Vector2(0.04, 0.03), 0.8, white)
	MeshKit.blob(tool, Vector3(0.0, 0.56, 1.46), Vector3(0.08, 0.14, 0.08), dark, Basis(), 7, 5)


## The neck joint at the origin.
static func _cow_head(tool: SurfaceTool) -> void:
	var white: Color = Color("f6f1e6")
	var dark: Color = Color("4a3a36")
	MeshKit.blob(tool, Vector3(0.0, 0.02, -0.12), Vector3(0.24, 0.26, 0.32), white)
	MeshKit.blob(tool, Vector3(0.0, 0.12, -0.45), Vector3(0.29, 0.29, 0.33), white)
	MeshKit.blob(tool, Vector3(0.17, 0.24, -0.5), Vector3(0.17, 0.18, 0.22), dark, Basis(), 9, 7)
	MeshKit.blob(tool, Vector3(0.0, 0.0, -0.75), Vector3(0.25, 0.19, 0.16), Color("f0b3a6"))
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(side * 0.1, 0.02, -0.89), Vector3.ONE * 0.04, EYE, Basis(), 6, 4)
		MeshKit.blob(
			tool,
			Vector3(side * 0.38, 0.22, -0.32),
			Vector3(0.18, 0.07, 0.1),
			dark if side > 0.0 else white,
			Basis(Vector3.BACK, side * -0.3),
			8,
			5
		)
		MeshKit.prism_along(
			tool,
			Vector3(side * 0.15, 0.36, -0.36),
			Basis(Vector3.BACK, side * -0.5),
			Vector2(0.05, 0.015),
			0.24,
			Color("e8dcc0")
		)
	_eyes(tool, Vector3(0.0, 0.24, -0.7), 0.14, 0.085)


static func _bear(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3(0.0, 0.85, 0.0), Vector3(0.58, 0.8, 0.5), FUR, Basis(), 16, 11)
	MeshKit.blob(tool, Vector3(0.0, 0.8, -0.2), Vector3(0.4, 0.58, 0.36), FUR.lightened(0.25))
	MeshKit.blob(tool, Vector3(0.0, 1.8, -0.04), Vector3(0.42, 0.38, 0.38), FUR)
	MeshKit.blob(tool, Vector3(0.0, 1.7, -0.36), Vector3(0.2, 0.15, 0.2), FUR.lightened(0.35))
	MeshKit.blob(tool, Vector3(0.0, 1.77, -0.55), Vector3(0.08, 0.06, 0.05), EYE, Basis(), 8, 5)
	_eyes(tool, Vector3(0.0, 1.9, -0.36), 0.15, 0.075)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(side * 0.32, 2.12, 0.0), Vector3(0.14, 0.14, 0.09), FUR)
		MeshKit.blob(tool, Vector3(side * 0.28, 0.16, -0.12), Vector3(0.22, 0.2, 0.32), FUR)


static func _penguin(tool: SurfaceTool) -> void:
	var black: Color = Color("2b3140")
	var orange: Color = Color("f3a02c")
	MeshKit.blob(tool, Vector3(0.0, 0.46, 0.0), Vector3(0.28, 0.44, 0.26), black, Basis(), 13, 9)
	MeshKit.blob(tool, Vector3(0.0, 0.42, -0.08), Vector3(0.21, 0.36, 0.21), Color("f8fafc"))
	MeshKit.blob(tool, Vector3(0.0, 0.92, 0.0), Vector3(0.21, 0.2, 0.2), black)
	MeshKit.blob(tool, Vector3(0.0, 0.9, -0.24), Vector3(0.05, 0.04, 0.12), orange, Basis(), 7, 5)
	_eyes(tool, Vector3(0.0, 0.97, -0.17), 0.08, 0.05)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.3, 0.5, 0.0),
			Vector3(0.05, 0.26, 0.12),
			black,
			Basis(Vector3.BACK, side * 0.35),
			7,
			5
		)
		MeshKit.blob(
			tool, Vector3(side * 0.12, 0.03, -0.1), Vector3(0.1, 0.04, 0.17), orange, Basis(), 7, 4
		)


static func _frog(tool: SurfaceTool) -> void:
	var green: Color = MeshKit.glossy(Color("6fbf4a"), 0.5)
	MeshKit.blob(tool, Vector3(0.0, 0.2, 0.04), Vector3(0.28, 0.2, 0.32), green)
	MeshKit.blob(tool, Vector3(0.0, 0.13, -0.12), Vector3(0.22, 0.12, 0.2), Color("dbe9a8"))
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool, Vector3(side * 0.14, 0.4, -0.12), Vector3.ONE * 0.1, green, Basis(), 9, 6
		)
		MeshKit.blob(tool, Vector3(side * 0.28, 0.1, 0.18), Vector3(0.12, 0.1, 0.24), green)
	_eyes(tool, Vector3(0.0, 0.42, -0.18), 0.14, 0.065)
