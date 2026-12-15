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
const FLOUR: Color = Color("f4ecd8")
const FLOUR_WET: Color = Color("a89a7c")
const HEN: Color = Color("f7f1e8")
const COMB: Color = Color("e4372e")
const BEAK: Color = Color("ffb02e")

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
		CrateDefs.Nature.WET:
			_fish(tool)
		CrateDefs.Nature.DRY:
			_sack()
		CrateDefs.Nature.MIMIC:
			_parrot(tool)
		CrateDefs.Nature.FLUTTERS:
			_hens(tool)
		CrateDefs.Nature.STICKY:
			_honey(tool)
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
		CrateDefs.Nature.WET:
			# Dry fish flop about.
			var flop: float = maxf(stress - 0.2, 0.0)
			_part.rotation.z = sin(_time * 21.0) * flop * 0.5
			_part.position.y = absf(sin(_time * 10.0)) * flop * 0.12
		CrateDefs.Nature.DRY:
			# The sack goes dark where the water soaks in.
			_paint.albedo_color = FLOUR.lerp(FLOUR_WET, stress)
		CrateDefs.Nature.MIMIC:
			# Bobs its head, faster and faster until it shouts.
			_part.rotation.x = sin(_time * (2.0 + stress * 9.0)) * (0.1 + stress * 0.25)
			_part.position.y = maxf(stress - 0.75, 0.0) * absf(sin(_time * 16.0)) * 0.4
		CrateDefs.Nature.FLUTTERS:
			var flap: float = stress * stress
			_part.position.y = absf(sin(_time * 18.0)) * flap * 0.18
			_part.rotation.y = sin(_time * 5.0) * (0.15 + flap * 0.6)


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


func _fish(tool: SurfaceTool) -> void:
	# A tub of water with tails sticking out.
	MeshKit.prism(tool, Vector3(0.0, TOP - 0.02, 0.0), 0.33, 0.35, 0.06, 12, Color("3f7fb0"))
	for fish: int in 3:
		var angle: float = TAU * float(fish) / 3.0 + 0.4
		var at: Vector3 = Vector3(cos(angle) * 0.13, TOP + 0.1, sin(angle) * 0.13)
		var colour: Color = Color("ff8a4c") if fish != 1 else Color("9ad0ec")
		MeshKit.blob(tool, at, Vector3(0.07, 0.15, 0.06), colour, Basis(Vector3.BACK, 0.3), 8, 6)
		MeshKit.tri(
			tool,
			at + Vector3(0.0, 0.13, 0.0),
			at + Vector3(-0.1, 0.26, 0.0),
			at + Vector3(0.1, 0.26, 0.0),
			colour.darkened(0.2),
			Vector3.BACK
		)


func _sack() -> void:
	var sack: SurfaceTool = MeshKit.begin()
	MeshKit.blob(sack, Vector3(0.0, TOP + 0.06, 0.0), Vector3(0.3, 0.16, 0.28), Color.WHITE)
	MeshKit.prism(sack, Vector3(0.0, TOP + 0.18, 0.0), 0.08, 0.12, 0.12, 8, Color.WHITE)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = sack.commit()
	_paint = MeshKit.material().duplicate()
	_paint.albedo_color = FLOUR
	node.material_override = _paint
	_part.add_child(node)
	var tie: SurfaceTool = MeshKit.begin()
	MeshKit.prism(tie, Vector3(0.0, TOP + 0.2, 0.0), 0.085, 0.085, 0.04, 8, Color("c0392b"))
	_part.add_child(MeshKit.instance(tie, false))


func _parrot(tool: SurfaceTool) -> void:
	var green: Color = Color("2ec27e")
	MeshKit.prism(tool, Vector3(0.0, TOP, 0.0), 0.03, 0.03, 0.12, 6, Color("8a5a2b"))
	MeshKit.box(tool, Vector3(0.0, TOP + 0.12, 0.0), Vector3(0.36, 0.04, 0.05), Color("8a5a2b"))
	var body: Vector3 = Vector3(0.0, TOP + 0.3, 0.0)
	MeshKit.blob(tool, body, Vector3(0.13, 0.19, 0.12), green, Basis(Vector3.RIGHT, 0.2), 10, 7)
	var head: Vector3 = body + Vector3(0.0, 0.2, 0.05)
	MeshKit.blob(tool, head, Vector3(0.11, 0.1, 0.11), Color("ffd23f"), Basis(), 10, 6)
	MeshKit.blob(tool, head + Vector3(0.0, -0.02, 0.11), Vector3(0.05, 0.06, 0.06), Color("2b2f45"))
	MeshKit.tri(
		tool,
		body + Vector3(-0.07, -0.1, -0.08),
		body + Vector3(0.07, -0.1, -0.08),
		body + Vector3(0.0, -0.38, -0.16),
		Color("e4572e"),
		Vector3.FORWARD
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, head + Vector3(side * 0.06, 0.03, 0.08), Vector3.ONE * 0.03, Color.WHITE)
		MeshKit.blob(
			tool,
			body + Vector3(side * 0.12, 0.0, -0.02),
			Vector3(0.04, 0.14, 0.09),
			green.darkened(0.2)
		)


func _hens(tool: SurfaceTool) -> void:
	for hen: int in 2:
		var at: Vector3 = Vector3(-0.15 + 0.3 * float(hen), TOP + 0.12, 0.02 * float(hen))
		MeshKit.blob(tool, at, Vector3(0.14, 0.12, 0.17), HEN, Basis(), 10, 7)
		var head: Vector3 = at + Vector3(0.0, 0.14, 0.12)
		MeshKit.blob(tool, head, Vector3.ONE * 0.075, HEN, Basis(), 8, 6)
		MeshKit.box(tool, head + Vector3(0.0, 0.07, 0.0), Vector3(0.03, 0.06, 0.08), COMB)
		MeshKit.prism(tool, head + Vector3(0.0, -0.01, 0.06), 0.03, 0.0, 0.07, 4, BEAK)
		MeshKit.tri(
			tool,
			at + Vector3(-0.06, 0.05, -0.15),
			at + Vector3(0.06, 0.05, -0.15),
			at + Vector3(0.0, 0.22, -0.2),
			HEN.darkened(0.12),
			Vector3.FORWARD
		)


func _honey(tool: SurfaceTool) -> void:
	var gold: Color = Color("f5a623")
	MeshKit.blob(tool, Vector3(0.0, TOP + 0.12, 0.0), Vector3(0.24, 0.18, 0.24), Color("c98a3a"))
	MeshKit.prism(tool, Vector3(0.0, TOP + 0.24, 0.0), 0.15, 0.17, 0.08, 10, Color("7a4a26"))
	for drip: int in 5:
		var angle: float = TAU * float(drip) / 5.0
		var at: Vector3 = Vector3(cos(angle) * 0.25, TOP - 0.04, sin(angle) * 0.25)
		MeshKit.blob(tool, at, Vector3(0.05, 0.12, 0.05), gold, Basis(), 6, 5)
