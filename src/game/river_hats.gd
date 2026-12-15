class_name RiverHats
extends RefCounted
## The hats that came with the fifth and sixth river (HatModel has the first ones).

const GOLD: Color = HatModel.GOLD
const INK: Color = HatModel.INK


## The hats that came with the fifth and sixth river.
static func add(tool: SurfaceTool, hat: String, top: Vector3) -> void:
	match hat:
		"beanie":
			_beanie(tool, top)
		"fez":
			_fez(tool, top)
		"viking":
			_viking(tool, top)
		"propeller":
			_propeller(tool, top)
		"sombrero":
			_sombrero(tool, top)
		"tophat":
			_tophat(tool, top)
		"beret":
			_beret(tool, top)
		"lampshade":
			_lampshade(tool, top)
		"beekeeper":
			_beekeeper(tool, top)
		"nest":
			_nest(tool, top)
		"parrot":
			_parrot(tool, top)


static func _beanie(tool: SurfaceTool, top: Vector3) -> void:
	var wool: Color = Color("3d8fd1")
	MeshKit.blob(tool, top + Vector3(0.0, -0.02, 0.0), Vector3(0.37, 0.26, 0.37), wool)
	MeshKit.prism(tool, top + Vector3(0.0, 0.06, 0.0), 0.355, 0.33, 0.05, 18, Color("f2f2ee"))
	# Folded cuff with knit ribs.
	MeshKit.prism(tool, top + Vector3(0.0, -0.14, 0.0), 0.385, 0.38, 0.12, 20, wool.darkened(0.12))
	for rib: int in 24:
		var angle: float = TAU * float(rib) / 24.0
		var at: Vector3 = top + Vector3(cos(angle) * 0.387, -0.08, sin(angle) * 0.387)
		MeshKit.box(
			tool, at, Vector3(0.022, 0.11, 0.015), wool.darkened(0.22), Basis(Vector3.UP, -angle)
		)
	# A fluffy pom-pom of many tufts.
	var pom: Vector3 = top + Vector3(0.0, 0.29, 0.0)
	MeshKit.blob(tool, pom, Vector3.ONE * 0.1, Color.WHITE, Basis(), 10, 6)
	for tuft: int in 7:
		var angle: float = TAU * float(tuft) / 7.0
		var lift: float = 0.04 * float(tuft % 3 - 1)
		MeshKit.blob(
			tool,
			pom + Vector3(cos(angle) * 0.07, lift, sin(angle) * 0.07),
			Vector3.ONE * 0.06,
			Color("f0f0ea"),
			Basis(),
			6,
			4
		)


static func _fez(tool: SurfaceTool, top: Vector3) -> void:
	var red: Color = Color("c0392b")
	MeshKit.prism(tool, top - Vector3(0.0, 0.03, 0.0), 0.25, 0.2, 0.33, 18, red)
	HatKit.tube(
		tool, top - Vector3(0.0, 0.035, 0.0), Vector2(0.255, 0.245), 0.06, red.darkened(0.25), 18
	)
	var button: Vector3 = top + Vector3(0.0, 0.3, 0.0)
	MeshKit.prism(tool, button, 0.03, 0.025, 0.025, 8, INK)
	# Cord and tassel falling over the side.
	var bend: Vector3 = button + Vector3(0.12, 0.01, 0.04)
	var hang: Vector3 = button + Vector3(0.2, -0.16, 0.06)
	HatKit.stick(tool, button + Vector3(0.0, 0.02, 0.0), bend, 0.012, INK)
	HatKit.stick(tool, bend, hang, 0.012, INK)
	MeshKit.blob(tool, hang, Vector3.ONE * 0.025, GOLD, Basis(), 6, 4)
	for strand: int in 6:
		var angle: float = TAU * float(strand) / 6.0
		var off: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * 0.018
		HatKit.stick(
			tool,
			hang + off,
			hang + off * 1.8 + Vector3(0.0, -0.12, 0.0),
			0.008,
			GOLD.darkened(0.1 * float(strand % 2))
		)


static func _viking(tool: SurfaceTool, top: Vector3) -> void:
	var steel: Color = Color("9aa5b1")
	MeshKit.blob(tool, top + Vector3(0.0, -0.02, 0.0), Vector3(0.37, 0.25, 0.37), steel)
	# Rim band with rivets, a ridge over the top and a nose guard.
	HatKit.tube(
		tool, top - Vector3(0.0, 0.12, 0.0), Vector2(0.375, 0.37), 0.07, Color("c89b4a"), 20
	)
	HatKit.ring_of(
		tool, top - Vector3(0.0, 0.085, 0.0), 0.378, 12, Vector3.ONE * 0.018, Color("6f5a33")
	)
	MeshKit.blob(
		tool,
		top + Vector3(0.0, 0.0, 0.0),
		Vector3(0.035, 0.26, 0.38),
		Color("c89b4a"),
		Basis(),
		8,
		7
	)
	MeshKit.box(
		tool, top + Vector3(0.0, -0.15, -0.39), Vector3(0.045, 0.13, 0.03), steel.darkened(0.12)
	)
	# Curved horns in three pieces each, ringed at the base.
	for side: float in [-1.0, 1.0]:
		var base: Vector3 = top + Vector3(side * 0.31, -0.02, 0.0)
		MeshKit.blob(tool, base, Vector3(0.07, 0.09, 0.09), Color("c89b4a"), Basis(), 8, 5)
		var points: Array[Vector3] = [
			base,
			base + Vector3(side * 0.13, 0.06, -0.02),
			base + Vector3(side * 0.22, 0.18, -0.04),
			base + Vector3(side * 0.24, 0.33, -0.05),
		]
		var radii: PackedFloat32Array = [0.075, 0.055, 0.035, 0.008]
		for piece: int in 3:
			var from: Vector3 = points[piece]
			var way: Vector3 = points[piece + 1] - from
			var turn: Quaternion = Quaternion(Vector3.UP, way.normalized())
			var tint: Color = Color("fff1d0").darkened(0.06 * float(piece))
			MeshKit.prism_along(
				tool, from, Basis(turn), Vector2(radii[piece], radii[piece + 1]), way.length(), tint
			)


static func _propeller(tool: SurfaceTool, top: Vector3) -> void:
	# A cap in four colored panels, a short peak and the spinner on a stalk.
	var panels: PackedColorArray = [
		Color("ff5d5d"), Color("ffd23f"), Color("4cc9f0"), Color("2ec27e")
	]
	for panel: int in 4:
		var angle: float = TAU * float(panel) / 4.0 + PI * 0.25
		MeshKit.blob(
			tool,
			top + Vector3(cos(angle) * 0.08, -0.01, sin(angle) * 0.08),
			Vector3(0.3, 0.19, 0.3),
			panels[panel],
			Basis(),
			10,
			6
		)
	MeshKit.blob(
		tool,
		top + Vector3(0.0, -0.07, -0.34),
		Vector3(0.2, 0.025, 0.13),
		Color("ff5d5d").darkened(0.1),
		Basis(),
		10,
		4
	)
	MeshKit.blob(
		tool, top + Vector3(0.0, 0.17, 0.0), Vector3(0.04, 0.03, 0.04), Color.WHITE, Basis(), 6, 4
	)
	MeshKit.prism(tool, top + Vector3(0.0, 0.17, 0.0), 0.018, 0.018, 0.13, 6, Color("4a4a4a"))
	var hub: Vector3 = top + Vector3(0.0, 0.31, 0.0)
	MeshKit.blob(tool, hub, Vector3(0.04, 0.03, 0.04), Color("ff5d5d"), Basis(), 6, 4)
	for blade: float in [-1.0, 1.0]:
		var tip: Vector3 = hub + Vector3(blade * 0.2, 0.0, blade * 0.03)
		MeshKit.blob(
			tool,
			(hub + tip) * 0.5,
			Vector3(0.12, 0.012, 0.045),
			Color("ffd23f") if blade > 0.0 else Color("4cc9f0"),
			Basis(Vector3.UP, -blade * 0.15) * Basis(Vector3.RIGHT, blade * 0.35),
			8,
			4
		)


static func _sombrero(tool: SurfaceTool, top: Vector3) -> void:
	var straw: Color = Color("e9c46a")
	HatKit.brim(tool, top - Vector3(0.0, 0.02, 0.0), 0.64, straw, 0.08)
	MeshKit.prism(tool, top, 0.25, 0.15, 0.3, 16, straw)
	MeshKit.blob(
		tool,
		top + Vector3(0.0, 0.3, 0.0),
		Vector3(0.15, 0.05, 0.15),
		straw.darkened(0.08),
		Basis(),
		10,
		5
	)
	# Woven rings on the brim, a band of red and green zigzags, pom-poms on the edge.
	for ring: float in [0.38, 0.5]:
		HatKit.tube(
			tool,
			top + Vector3(0.0, 0.012, 0.0),
			Vector2(ring, ring),
			0.006,
			straw.darkened(0.14),
			24
		)
	HatKit.tube(
		tool, top + Vector3(0.0, 0.02, 0.0), Vector2(0.255, 0.24), 0.08, Color("e4572e"), 16
	)
	for mark: int in 12:
		var angle: float = TAU * float(mark) / 12.0
		var at: Vector3 = top + Vector3(cos(angle) * 0.252, 0.06, sin(angle) * 0.252)
		MeshKit.box(
			tool,
			at,
			Vector3(0.04, 0.04, 0.01),
			Color("2a9d8f"),
			Basis(Vector3.UP, -angle - PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.25)
		)
	HatKit.ring_of(
		tool, top + Vector3(0.0, 0.03, 0.0), 0.7, 16, Vector3.ONE * 0.03, Color("e4572e"), 0.2
	)


static func _tophat(tool: SurfaceTool, top: Vector3) -> void:
	var silk: Color = INK
	HatKit.brim(tool, top - Vector3(0.0, 0.02, 0.0), 0.41, silk, 0.035)
	MeshKit.prism(tool, top, 0.24, 0.255, 0.26, 18, silk)
	MeshKit.prism(tool, top + Vector3(0.0, 0.26, 0.0), 0.255, 0.275, 0.16, 18, silk.lightened(0.04))
	# A sheen down one side, a satin band and a bow.
	MeshKit.box(
		tool,
		top + Vector3(-0.12, 0.24, -0.215),
		Vector3(0.025, 0.36, 0.01),
		silk.lightened(0.18),
		Basis(Vector3.UP, 0.5)
	)
	HatKit.tube(
		tool, top + Vector3(0.0, 0.01, 0.0), Vector2(0.247, 0.25), 0.08, Color("c0392b"), 18
	)
	var bow: Vector3 = top + Vector3(0.25, 0.05, -0.02)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			bow + Vector3(0.0, 0.0, side * 0.05),
			Vector3(0.02, 0.045, 0.05),
			Color("a0302a"),
			Basis(Vector3.RIGHT, side * 0.4),
			6,
			4
		)
	MeshKit.blob(tool, bow, Vector3.ONE * 0.025, Color("c0392b"), Basis(), 6, 4)
	# A card tucked into the band.
	MeshKit.box(
		tool,
		top + Vector3(0.14, 0.12, -0.2),
		Vector3(0.08, 0.11, 0.008),
		Color.WHITE,
		Basis(Vector3.UP, 0.55) * Basis(Vector3.FORWARD, -0.2)
	)
	MeshKit.blob(
		tool,
		top + Vector3(0.135, 0.13, -0.207),
		Vector3(0.016, 0.016, 0.004),
		Color("e4372e"),
		Basis(Vector3.UP, 0.55),
		6,
		4
	)


static func _beret(tool: SurfaceTool, top: Vector3) -> void:
	var wool: Color = Color("2b2f45")
	var tilt: Basis = Basis(Vector3.FORWARD, -0.18)
	MeshKit.blob(tool, top + Vector3(0.07, 0.03, 0.0), Vector3(0.42, 0.11, 0.38), wool, tilt)
	MeshKit.blob(
		tool,
		top + Vector3(0.12, 0.06, 0.02),
		Vector3(0.3, 0.09, 0.28),
		wool.lightened(0.05),
		tilt,
		12,
		6
	)
	# Leather edge band and the little stalk.
	HatKit.tube(
		tool, top - Vector3(0.0, 0.06, 0.0), Vector2(0.345, 0.345), 0.04, Color("4a3426"), 18
	)
	MeshKit.prism(tool, top + Vector3(0.09, 0.13, 0.0), 0.022, 0.01, 0.07, 6, wool.darkened(0.2))
	# A small badge pin on the side.
	MeshKit.blob(
		tool,
		top + Vector3(-0.3, 0.0, -0.12),
		Vector3(0.035, 0.035, 0.012),
		Color("e4372e"),
		Basis(Vector3.UP, 0.9),
		8,
		5
	)


static func _lampshade(tool: SurfaceTool, top: Vector3) -> void:
	var paper: Color = Color("f6e7b4")
	var trim: Color = Color("b58bc4")
	# Pleated shade: panels of two shades side by side.
	var sides: int = 16
	for side: int in sides:
		var angle_a: float = TAU * float(side) / float(sides)
		var angle_b: float = TAU * float(side + 1) / float(sides)
		var dir_a: Vector3 = Vector3(cos(angle_a), 0.0, sin(angle_a))
		var dir_b: Vector3 = Vector3(cos(angle_b), 0.0, sin(angle_b))
		MeshKit.quad(
			tool,
			top + dir_a * 0.41,
			top + dir_b * 0.41,
			top + dir_b * 0.21 + Vector3(0.0, 0.36, 0.0),
			top + dir_a * 0.21 + Vector3(0.0, 0.36, 0.0),
			paper.darkened(0.07 * float(side % 2)),
			dir_a + dir_b + Vector3(0.0, 0.5, 0.0)
		)
	MeshKit.prism(
		tool, top + Vector3(0.0, 0.35, 0.0), 0.215, 0.215, 0.01, sides, paper.darkened(0.15)
	)
	HatKit.tube(tool, top - Vector3(0.0, 0.005, 0.0), Vector2(0.415, 0.405), 0.05, trim, sides)
	HatKit.tube(tool, top + Vector3(0.0, 0.335, 0.0), Vector2(0.22, 0.215), 0.03, trim, sides)
	# Fringe of tassels along the bottom and the finial on top.
	for tassel: int in 20:
		var angle: float = TAU * float(tassel) / 20.0
		var at: Vector3 = top + Vector3(cos(angle) * 0.415, -0.05, sin(angle) * 0.415)
		MeshKit.box(
			tool, at, Vector3(0.025, 0.07, 0.012), trim.darkened(0.15), Basis(Vector3.UP, -angle)
		)
	MeshKit.blob(tool, top + Vector3(0.0, 0.41, 0.0), Vector3.ONE * 0.04, GOLD, Basis(), 8, 5)
	MeshKit.prism(tool, top + Vector3(0.0, 0.36, 0.0), 0.012, 0.012, 0.03, 6, GOLD.darkened(0.2))


static func _beekeeper(tool: SurfaceTool, top: Vector3) -> void:
	var cloth: Color = Color("f4f1de")
	HatKit.brim(tool, top - Vector3(0.0, 0.01, 0.0), 0.5, cloth, 0.03)
	MeshKit.prism(tool, top, 0.25, 0.22, 0.24, 16, cloth)
	MeshKit.blob(
		tool, top + Vector3(0.0, 0.24, 0.0), Vector3(0.22, 0.05, 0.22), cloth, Basis(), 12, 5
	)
	HatKit.tube(
		tool, top + Vector3(0.0, 0.01, 0.0), Vector2(0.255, 0.25), 0.05, Color("c9b27c"), 16
	)
	# The veil: a dark net in panels, open in front so the face shows.
	var net: Color = Color("3a3a3a")
	var low: Vector3 = top - Vector3(0.0, 0.37, 0.0)
	for side: int in 18:
		var angle_a: float = TAU * float(side) / 18.0
		var angle_b: float = TAU * float(side + 1) / 18.0
		var dir_a: Vector3 = Vector3(cos(angle_a), 0.0, sin(angle_a))
		var dir_b: Vector3 = Vector3(cos(angle_b), 0.0, sin(angle_b))
		if dir_a.z + dir_b.z < -1.1:
			continue
		MeshKit.quad(
			tool,
			low + dir_a * 0.47,
			low + dir_b * 0.47,
			low + dir_b * 0.49 + Vector3(0.0, 0.36, 0.0),
			low + dir_a * 0.49 + Vector3(0.0, 0.36, 0.0),
			net.darkened(0.1 * float(side % 2)),
			dir_a + dir_b
		)
	# A bee sitting on the brim.
	var bee: Vector3 = top + Vector3(0.32, 0.06, -0.24)
	MeshKit.blob(tool, bee, Vector3(0.05, 0.04, 0.065), GOLD, Basis(Vector3.UP, 0.6), 8, 5)
	for stripe: float in [-0.02, 0.02]:
		MeshKit.box(
			tool,
			bee + Vector3(stripe * 0.6, 0.0, stripe),
			Vector3(0.1, 0.082, 0.012),
			INK,
			Basis(Vector3.UP, 0.6)
		)
	MeshKit.blob(tool, bee + Vector3(-0.03, 0.0, -0.045), Vector3.ONE * 0.025, INK, Basis(), 6, 4)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			bee + Vector3(side * 0.035, 0.05, 0.02),
			Vector3(0.04, 0.008, 0.025),
			Color("e8f4fb"),
			Basis(Vector3.FORWARD, side * 0.4),
			6,
			4
		)


static func _nest(tool: SurfaceTool, top: Vector3) -> void:
	MeshKit.blob(tool, top + Vector3(0.0, 0.0, 0.0), Vector3(0.26, 0.1, 0.26), Color("5e3b1c"))
	# Twigs woven around in two layers, a few sticking out.
	for twig: int in 18:
		var angle: float = TAU * float(twig) / 18.0
		var lift: float = 0.02 + 0.05 * float(twig % 2)
		var from: Vector3 = top + Vector3(cos(angle) * 0.24, lift, sin(angle) * 0.24)
		var to: Vector3 = (
			top + Vector3(cos(angle + 0.9) * 0.27, lift + 0.03, sin(angle + 0.9) * 0.27)
		)
		var tint: Color = Color("8a5a2b").lightened(0.08 * float(twig % 3))
		HatKit.stick(tool, from, to, 0.022, tint)
		if twig % 5 == 0:
			HatKit.stick(
				tool, to, to + Vector3(cos(angle) * 0.1, 0.06, sin(angle) * 0.1), 0.01, tint
			)
	# Three eggs with speckles and a chick peeking out.
	for egg: int in 2:
		var at: Vector3 = top + Vector3(-0.08 + 0.15 * float(egg), 0.1, 0.05 * float(egg))
		MeshKit.blob(
			tool,
			at,
			Vector3(0.065, 0.085, 0.065),
			Color("cfe8f5"),
			Basis(Vector3.FORWARD, 0.3 - 0.6 * float(egg)),
			8,
			6
		)
		MeshKit.blob(
			tool,
			at + Vector3(0.03, 0.03, -0.05),
			Vector3.ONE * 0.012,
			Color("6b8a9c"),
			Basis(),
			4,
			3
		)
	var chick: Vector3 = top + Vector3(0.0, 0.17, -0.1)
	MeshKit.blob(tool, chick, Vector3(0.08, 0.075, 0.075), Color("ffe066"), Basis(), 8, 6)
	MeshKit.blob(
		tool,
		chick + Vector3(0.0, -0.01, -0.07),
		Vector3(0.03, 0.018, 0.03),
		Color("ff8c42"),
		Basis(),
		6,
		4
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			chick + Vector3(side * 0.03, 0.02, -0.065),
			Vector3.ONE * 0.012,
			INK,
			Basis(),
			4,
			3
		)
	MeshKit.prism(tool, chick + Vector3(0.0, -0.08, 0.0), 0.09, 0.075, 0.05, 10, Color("e9f2f8"))


static func _parrot(tool: SurfaceTool, top: Vector3) -> void:
	var green: Color = Color("2ec27e")
	var body: Vector3 = top + Vector3(0.0, 0.17, 0.04)
	MeshKit.blob(tool, body, Vector3(0.13, 0.19, 0.13), green, Basis(Vector3.RIGHT, 0.25))
	MeshKit.blob(
		tool,
		body + Vector3(0.0, -0.03, -0.08),
		Vector3(0.08, 0.12, 0.05),
		Color("ffd23f"),
		Basis(Vector3.RIGHT, 0.25),
		8,
		6
	)
	var head: Vector3 = top + Vector3(0.0, 0.37, -0.04)
	MeshKit.blob(tool, head, Vector3.ONE * 0.1, Color("e4372e"))
	# Hooked beak, eyes with a white ring, wings with blue tips, long tail feathers.
	var beak: Basis = Basis(Vector3.RIGHT, -1.9)
	MeshKit.prism_along(
		tool, head + Vector3(0.0, 0.0, -0.08), beak, Vector2(0.035, 0.0), 0.09, Color("2b2f45")
	)
	MeshKit.blob(
		tool,
		head + Vector3(0.0, -0.02, -0.08),
		Vector3(0.035, 0.025, 0.03),
		Color("e8d8a8"),
		Basis(),
		6,
		4
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			head + Vector3(side * 0.07, 0.02, -0.05),
			Vector3(0.03, 0.03, 0.02),
			Color.WHITE,
			Basis(Vector3.UP, side * 0.8),
			6,
			4
		)
		MeshKit.blob(
			tool, head + Vector3(side * 0.082, 0.02, -0.06), Vector3.ONE * 0.014, INK, Basis(), 4, 3
		)
		var wing: Basis = Basis(Vector3.FORWARD, side * 0.25) * Basis(Vector3.RIGHT, 0.4)
		MeshKit.blob(
			tool,
			body + Vector3(side * 0.12, 0.0, 0.03),
			Vector3(0.04, 0.15, 0.09),
			green.darkened(0.1),
			wing,
			8,
			5
		)
		MeshKit.blob(
			tool,
			body + Vector3(side * 0.13, -0.11, 0.08),
			Vector3(0.035, 0.07, 0.06),
			Color("2f6fd6"),
			wing,
			6,
			4
		)
		MeshKit.blob(
			tool,
			top + Vector3(side * 0.05, 0.0, 0.0),
			Vector3(0.035, 0.02, 0.05),
			Color("8a8a8a"),
			Basis(),
			6,
			4
		)
	var feathers: PackedColorArray = [Color("e4372e"), Color("2f6fd6"), Color("ffd23f")]
	for feather: int in 3:
		var spread: float = (float(feather) - 1.0) * 0.22
		MeshKit.box(
			tool,
			top + Vector3(spread * 0.4, 0.02, 0.3),
			Vector3(0.05, 0.015, 0.36),
			feathers[feather],
			Basis(Vector3.UP, spread) * Basis(Vector3.RIGHT, 0.55)
		)
