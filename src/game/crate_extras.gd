class_name CrateExtras
extends Node3D
## The part of a special crate that is alive: the goat that looks out, bottles that
## foam up, an egg in its straw, bowling balls. One node per crate, posed from its stress.

const GOAT: Color = Color("efe6d8")
const HORN: Color = Color("8a6f55")
const STRAW: Color = Color("e3b95b")
const CALM_EGG: Color = Color("ffffff")
const COLD_EGG: Color = Color("7fc4f2")
const TOP: float = CrateModel.SIZE

var _nature: int = CrateDefs.Nature.PLAIN
var _part: Node3D
var _paint: StandardMaterial3D
var _time: float = 0.0


## Adds what the crate type needs, nothing for plain crates.
func build(type: int) -> void:
	_nature = CrateDefs.nature(type)
	_part = Node3D.new()
	_time = float(get_instance_id() % 97)
	var tool: SurfaceTool = MeshKit.begin()
	match _nature:
		CrateDefs.Nature.HOPS:
			_goat(tool)
		CrateDefs.Nature.FIZZY:
			_bottles(tool)
		CrateDefs.Nature.COLD:
			_egg(tool)
		CrateDefs.Nature.ROLLS:
			_balls(tool)
		_:
			_part.free()
			return
	add_child(_part)
	_part.add_child(MeshKit.instance(tool))


func animate(stress: float, delta: float) -> void:
	_time += delta
	match _nature:
		CrateDefs.Nature.HOPS:
			# Chews slowly, then looks around, then gets ready to jump.
			_part.rotation.y = sin(_time * (0.7 + stress * 2.6)) * (0.5 + stress * 0.5)
			_part.rotation.x = absf(sin(_time * 3.2)) * 0.1
			_part.position.y = maxf(stress - 0.6, 0.0) * absf(sin(_time * 12.0)) * 0.45
		CrateDefs.Nature.FIZZY:
			var shake: float = stress * stress
			_part.position = Vector3(sin(_time * 47.0), absf(sin(_time * 39.0)), 0.0) * shake * 0.07
			_part.scale = Vector3.ONE * (1.0 + shake * 0.3)
		CrateDefs.Nature.COLD:
			_paint.albedo_color = CALM_EGG.lerp(COLD_EGG, stress)
			_part.rotation.z = sin(_time * 34.0) * maxf(stress - 0.35, 0.0) * 0.2


func _goat(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3(0.0, TOP + 0.08, 0.1), Vector3(0.2, 0.26, 0.2), GOAT, Basis(), 10, 7)
	var head: Vector3 = Vector3(0.0, TOP + 0.36, 0.22)
	MeshKit.blob(tool, head, Vector3(0.2, 0.19, 0.25), GOAT, Basis(), 12, 8)
	MeshKit.blob(
		tool,
		head + Vector3(0.0, -0.07, 0.21),
		Vector3(0.12, 0.1, 0.12),
		Color("e0bfa8"),
		Basis(),
		8,
		6
	)
	MeshKit.prism(tool, head + Vector3(0.0, -0.36, 0.2), 0.0, 0.06, 0.2, 5, HORN.lightened(0.3))
	for side: float in [-1.0, 1.0]:
		var back: Basis = Basis(Vector3.RIGHT, -0.7) * Basis(Vector3.BACK, -side * 0.25)
		MeshKit.prism_along(
			tool, head + Vector3(side * 0.09, 0.13, 0.0), back, Vector2(0.055, 0.015), 0.34, HORN
		)
		MeshKit.blob(
			tool,
			head + Vector3(side * 0.25, 0.02, -0.02),
			Vector3(0.13, 0.05, 0.07),
			GOAT.darkened(0.15),
			Basis(Vector3.BACK, -side * 0.5),
			8,
			5
		)
		var eye: Vector3 = head + Vector3(side * 0.14, 0.06, 0.16)
		MeshKit.blob(tool, eye, Vector3.ONE * 0.062, Color.WHITE, Basis(), 8, 6)
		# Goats look in two directions at once.
		MeshKit.blob(
			tool,
			eye + Vector3(side * 0.02, 0.0, 0.045),
			Vector3(0.036, 0.02, 0.03),
			Color("20222e"),
			Basis(),
			6,
			4
		)


func _bottles(tool: SurfaceTool) -> void:
	for bottle: int in 4:
		var x: float = -0.17 if bottle % 2 == 0 else 0.17
		var z: float = -0.17 if bottle < 2 else 0.17
		var glass: Color = Color("3ecf8e") if bottle % 3 == 0 else Color("ffb03a")
		MeshKit.prism(tool, Vector3(x, TOP - 0.04, z), 0.115, 0.06, 0.2, 8, glass)
		MeshKit.prism(tool, Vector3(x, TOP + 0.16, z), 0.07, 0.07, 0.06, 8, Color("fff6e0"))


func _egg(tool: SurfaceTool) -> void:
	for straw: int in 10:
		var angle: float = TAU * float(straw) / 10.0
		MeshKit.blob(
			tool,
			Vector3(cos(angle) * 0.27, TOP + 0.01, sin(angle) * 0.27),
			Vector3(0.14, 0.07, 0.1),
			STRAW.darkened(0.06 * float(straw % 3)),
			Basis(Vector3.UP, angle * 2.0),
			6,
			4
		)
	var shell: SurfaceTool = MeshKit.begin()
	var middle: Vector3 = Vector3(0.0, TOP + 0.2, 0.0)
	MeshKit.blob(shell, middle, Vector3(0.23, 0.31, 0.23), Color("fff4dd"), Basis(), 14, 10)
	for spot: int in 6:
		var way: Vector3 = Vector3(
			cos(float(spot) * 2.1), sin(float(spot) * 1.3) * 0.8, sin(float(spot) * 2.1)
		)
		var at: Vector3 = middle + way.normalized() * Vector3(0.2, 0.27, 0.2)
		MeshKit.blob(shell, at, Vector3.ONE * 0.055, Color("e98f6d"), Basis(), 6, 4)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = shell.commit()
	_paint = MeshKit.material().duplicate()
	node.material_override = _paint
	_part.add_child(node)


func _balls(tool: SurfaceTool) -> void:
	var colors: PackedColorArray = [
		Color("e4572e"), Color("2fa8e0"), Color("9b6bf2"), Color("2b2f45")
	]
	for ball: int in 4:
		var at: Vector3 = Vector3(
			-0.16 if ball % 2 == 0 else 0.16, TOP - 0.02, -0.16 if ball < 2 else 0.16
		)
		MeshKit.blob(tool, at, Vector3.ONE * 0.165, colors[ball], Basis(), 12, 8)
		for hole: int in 3:
			var angle: float = TAU * float(hole) / 3.0
			MeshKit.blob(
				tool,
				at + Vector3(cos(angle) * 0.045, 0.145, sin(angle) * 0.045 + 0.04),
				Vector3.ONE * 0.024,
				Color("14161f"),
				Basis(),
				5,
				3
			)
