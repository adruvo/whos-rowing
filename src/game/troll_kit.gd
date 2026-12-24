class_name TrollKit
extends RefCounted
## The parts of Bartholomew (TrollActor): the troll, his stone, his rope and what he wears.

const SKIN: Color = Color("7f9a6b")
const MOSS: Color = Color("5c7a3e")
const STONE: Color = Color("9a9288")
const RADII: Vector3 = Vector3(0.52, 0.46, 0.46)
const FLAGS: PackedColorArray = [Color("f0413f"), Color("ffc21f"), Color("2fa8e0"), Color("fff4e4")]


## From one side to the other (part: -1..1), hanging a little, bent down the river by its scale.
static func line(tool: SurfaceTool, half: float, part: Vector2, is_iron: bool) -> void:
	var steps: int = 12
	var before: Vector3 = Vector3.INF
	var tint: Color = Color("c9a368")
	for step: int in steps * 2 + 1:
		var x: float = -1.0 + float(step) / float(steps)
		if x < part.x - 0.001 or x > part.y + 0.001:
			continue
		var at: Vector3 = Vector3(x * half, 0.42 * x * x - 0.42, 1.0 - x * x)
		if before.is_finite():
			var way: Vector3 = at - before
			var side: Vector3 = way.cross(Vector3.UP).normalized()
			var turn: Basis = Basis(side, way.normalized(), side.cross(way.normalized()))
			if is_iron:
				var links: Color = MeshKit.glossy(Color("59636f"), 0.8)
				for link: int in 2:
					MeshKit.blob(
						tool,
						before + way * (0.25 + 0.5 * float(link)),
						Vector3(
							0.13 if link == 0 else 0.05,
							way.length() * 0.3,
							0.05 if link == 0 else 0.13
						),
						links,
						turn,
						8,
						6
					)
			else:
				MeshKit.prism_along(tool, before, turn, Vector2(0.06, 0.06), way.length(), tint)
			if step % 2 == 0:
				flag(tool, at, FLAGS[(step / 2) % FLAGS.size()])
		before = at


static func flag(tool: SurfaceTool, at: Vector3, color: Color) -> void:
	var points: Array[Vector3] = [
		at + Vector3(-0.26, 0.0, 0.0), at + Vector3(0.26, 0.0, 0.0), at + Vector3(0.0, -0.58, 0.0)
	]
	MeshKit.tri(tool, points[0], points[1], points[2], color, Vector3.BACK)


static func rock(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3(0.0, -0.1, 0.0), Vector3(1.25, 0.72, 1.1), STONE, Basis(), 13, 8)
	MeshKit.blob(tool, Vector3(-0.7, -0.2, 0.7), Vector3(0.7, 0.5, 0.6), STONE.darkened(0.1))
	MeshKit.blob(tool, Vector3(0.8, -0.2, -0.5), Vector3(0.6, 0.45, 0.6), STONE.lightened(0.06))
	MeshKit.blob(tool, Vector3(0.15, 0.45, 0.5), Vector3(0.6, 0.17, 0.4), MOSS, Basis(), 12, 6)


static func post(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3.ZERO, 0.19, 0.15, 1.85, 10, Color("7a5233"))
	MeshKit.blob(tool, Vector3(0.0, 1.88, 0.0), Vector3(0.22, 0.14, 0.22), Color("c8372d"))


## Feet, belly and a waistcoat that lost the fight against it.
static func trunk(tool: SurfaceTool) -> void:
	(
		CrewBody
		. lathe(
			tool,
			Vector3.ZERO,
			[
				Vector2(0.0, 0.3),
				Vector2(0.05, 0.5),
				Vector2(0.3, 0.62),
				Vector2(0.6, 0.6),
				Vector2(0.9, 0.46),
				Vector2(1.1, 0.3),
				Vector2(1.2, 0.1),
			],
			[SKIN],
			0.88,
			Basis.IDENTITY,
			22
		)
	)
	var cloth: Color = Color("6b3f6f")
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.34, 0.66, -0.12),
			Vector3(0.3, 0.44, 0.46),
			cloth,
			Basis(Vector3.BACK, side * 0.12),
			15,
			10
		)
		MeshKit.blob(
			tool,
			Vector3(side * 0.27, 0.05, -0.32),
			Vector3(0.22, 0.12, 0.34),
			SKIN.darkened(0.12),
			Basis(),
			12,
			8
		)
		for toe: int in 3:
			MeshKit.blob(
				tool,
				Vector3(side * 0.27 + 0.12 * float(toe - 1), 0.05, -0.64),
				Vector3(0.06, 0.05, 0.05),
				Color("e9dcb8"),
				Basis(),
				8,
				5
			)
	MeshKit.blob(tool, Vector3(0.0, 0.42, -0.4), Vector3(0.36, 0.34, 0.2), SKIN.lightened(0.14))
	MeshKit.blob(tool, Vector3(0.0, 0.4, -0.59), Vector3.ONE * 0.035, SKIN.darkened(0.3))


static func skull(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3.ZERO, RADII, SKIN, Basis(), 24, 16)
	MeshKit.blob(tool, Vector3(0.0, -0.26, -0.1), Vector3(0.42, 0.24, 0.35), SKIN, Basis(), 16, 10)
	# The nose of the family.
	MeshKit.blob(
		tool,
		Vector3(0.0, 0.0, -0.56),
		Vector3(0.125, 0.12, 0.2),
		SKIN.lerp(Color("d98a6a"), 0.55),
		Basis(),
		14,
		10
	)
	MeshKit.blob(tool, Vector3(0.09, 0.08, -0.64), Vector3.ONE * 0.035, SKIN.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.62, 0.03, 0.02),
			Vector3(0.24, 0.11, 0.06),
			SKIN,
			Basis(Vector3.BACK, side * 0.35),
			13,
			8
		)
		MeshKit.blob(
			tool,
			Vector3(side * 0.6, 0.03, -0.035),
			Vector3(0.16, 0.06, 0.04),
			SKIN.lerp(Color("d98a6a"), 0.5),
			Basis(Vector3.BACK, side * 0.35),
			11,
			7
		)
		# One tusk on each side of the grin.
		MeshKit.prism_along(
			tool,
			Vector3(side * 0.25, -0.27, -0.4),
			Basis(Vector3.RIGHT, -0.2),
			Vector2(0.045, 0.012),
			0.19,
			MeshKit.glossy(Color("f6ecd0"), 0.5)
		)
	# A meadow for hair, with a daisy.
	for tuft: int in 13:
		var turn: float = TAU * float(tuft) / 13.0
		var out: float = 0.2 + 0.18 * float(tuft % 2)
		MeshKit.blob(
			tool,
			Vector3(cos(turn) * out, 0.42 - 0.35 * out * out, 0.08 + sin(turn) * out),
			Vector3(0.14, 0.13, 0.14),
			MOSS.lightened(0.12 * RiverScenery.hash_of(tuft * 3)),
			Basis(),
			9,
			6
		)
	for petal: int in 6:
		var turn: float = TAU * float(petal) / 6.0
		MeshKit.blob(
			tool,
			Vector3(0.2 + cos(turn) * 0.065, 0.55 + sin(turn) * 0.065, -0.1),
			Vector3(0.042, 0.042, 0.02),
			Color.WHITE,
			Basis(),
			7,
			5
		)
	MeshKit.blob(tool, Vector3(0.2, 0.55, -0.125), Vector3.ONE * 0.035, Color("ffc21f"))


static func baton(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3(0.0, -0.05, 0.0), 0.028, 0.012, 0.85, 7, Color("fff4e4"))
	MeshKit.blob(tool, Vector3(0.0, -0.05, 0.0), Vector3.ONE * 0.06, Color("c8372d"))


static func bow_tie(tool: SurfaceTool) -> void:
	var red: Color = MeshKit.glossy(Color("d8313f"), 0.4)
	var at: Vector3 = Vector3(0.0, 0.93, -0.46)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			at + Vector3(side * 0.16, 0.0, 0.0),
			Vector3(0.16, 0.115, 0.06),
			red,
			Basis(Vector3.BACK, side * 0.15),
			12,
			8
		)
	MeshKit.blob(tool, at + Vector3(0.0, 0.0, -0.02), Vector3(0.06, 0.07, 0.06), red.darkened(0.2))


static func plaster(tool: SurfaceTool) -> void:
	var cloth: Color = Color("fbf4e6")
	for step: int in 12:
		var turn: float = TAU * float(step) / 12.0
		MeshKit.blob(
			tool,
			Vector3(cos(turn) * 0.47, 0.25 + 0.06 * cos(turn), sin(turn) * 0.42),
			Vector3(0.13, 0.075, 0.06),
			cloth,
			Basis(Vector3.UP, -turn + PI * 0.5),
			9,
			6
		)
	MeshKit.box(tool, Vector3(-0.27, 0.27, -0.4), Vector3(0.12, 0.035, 0.03), Color("d8413a"))
	MeshKit.box(tool, Vector3(-0.27, 0.27, -0.4), Vector3(0.035, 0.12, 0.03), Color("d8413a"))


## Business is good.
static func gold_cap(tool: SurfaceTool) -> void:
	HatModel.add(tool, "crown", Vector3(0.0, 0.48, 0.0))


static func board(tool: SurfaceTool) -> void:
	var wood: Color = Color("8a5a34")
	for side: float in [-1.0, 1.0]:
		MeshKit.prism(tool, Vector3(side * 0.6, -0.5, 0.0), 0.06, 0.05, 2.5, 8, wood.darkened(0.2))
	MeshKit.box(tool, Vector3(0.0, 1.62, 0.0), Vector3(1.55, 0.62, 0.09), wood)
	for line: int in 3:
		MeshKit.box(
			tool,
			Vector3(0.0, 1.47 + 0.15 * float(line), 0.05),
			Vector3(1.44, 0.018, 0.012),
			wood.lightened(0.3)
		)


static func note(tool: SurfaceTool, color: Color) -> void:
	MeshKit.blob(
		tool,
		Vector3(-0.04, -0.11, 0.0),
		Vector3(0.095, 0.07, 0.03),
		color,
		Basis(Vector3.BACK, 0.35),
		11,
		7
	)
	MeshKit.box(tool, Vector3(0.04, 0.04, 0.0), Vector3(0.028, 0.32, 0.03), color)
	MeshKit.box(
		tool, Vector3(0.09, 0.16, 0.0), Vector3(0.12, 0.05, 0.03), color, Basis(Vector3.BACK, -0.5)
	)


static func paper(tool: SurfaceTool) -> void:
	MeshKit.box(tool, Vector3.ZERO, Vector3(0.42, 0.02, 0.6), Color("fffbef"))
	for line: int in 4:
		MeshKit.box(
			tool,
			Vector3(-0.02, 0.014, -0.18 + 0.1 * float(line)),
			Vector3(0.3 - 0.05 * float(line % 2), 0.006, 0.025),
			Color("6f7a86")
		)
	MeshKit.blob(tool, Vector3(0.1, 0.014, 0.22), Vector3(0.07, 0.01, 0.07), Color("c8372d"))
