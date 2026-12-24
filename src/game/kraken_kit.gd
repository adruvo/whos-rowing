class_name KrakenKit
extends RefCounted
## The parts of Auntie (KrakenActor): a head with one very large eye, arms in pieces, a hat with
## cherries and a cup of tea.

const SKIN: Color = Color("a8506e")
const PALE: Color = Color("f3c3b4")
const EYE: float = 0.66


static func head(tool: SurfaceTool) -> void:
	var skin: Color = MeshKit.glossy(SKIN, 0.6)
	MeshKit.blob(tool, Vector3(0.0, 0.2, 0.25), Vector3(1.32, 1.25, 1.2), skin, Basis(), 28, 18)
	MeshKit.blob(tool, Vector3(0.0, 1.0, 0.75), Vector3(1.0, 0.95, 1.05), skin, Basis(), 24, 15)
	for spot: Vector4 in [
		Vector4(0.85, 0.95, -0.1, 0.17),
		Vector4(-0.95, 0.75, 0.0, 0.13),
		Vector4(-0.7, 1.3, 0.05, 0.19),
		Vector4(1.1, 0.35, -0.1, 0.12),
	]:
		MeshKit.blob(
			tool,
			Vector3(spot.x, spot.y, spot.z),
			Vector3(spot.w, spot.w, spot.w * 0.6),
			skin.lightened(0.16),
			Basis(),
			10,
			7
		)
	# Rouge on both cheeks.
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.82, -0.12, -0.66),
			Vector3(0.21, 0.13, 0.08),
			Color("ff7d86"),
			Basis(Vector3.UP, side * -0.75),
			12,
			8
		)


static func white(tool: SurfaceTool) -> void:
	MeshKit.blob(
		tool,
		Vector3.ZERO,
		Vector3(EYE, EYE, 0.42),
		MeshKit.glossy(Color("fffdf0"), 0.95),
		Basis(),
		28,
		18
	)


static func iris(tool: SurfaceTool) -> void:
	MeshKit.blob(
		tool,
		Vector3.ZERO,
		Vector3(0.34, 0.34, 0.07),
		MeshKit.glossy(Color("ffc83d"), 0.9),
		Basis(),
		22,
		8
	)
	MeshKit.blob(
		tool, Vector3(0.0, 0.0, -0.045), Vector3(0.25, 0.13, 0.05), Color("2a2233"), Basis(), 18, 7
	)
	MeshKit.blob(tool, Vector3(0.12, 0.14, -0.075), Vector3(0.075, 0.075, 0.02), Color.WHITE)


## Half a shell over the eye. way 1: the upper one with blue on it and lashes, -1: the lower one.
static func lid(tool: SurfaceTool, way: float) -> void:
	var tint: Color = Color("5f8fd6") if way > 0.0 else SKIN.lightened(0.08)
	var paint: Color = MeshKit.glossy(tint, 0.5)
	var size: Vector3 = Vector3(EYE * 1.06, EYE * 1.06, 0.5)
	for ring: int in 7:
		for side: int in 16:
			var points: Array[Vector3] = []
			for corner: Vector2i in [
				Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)
			]:
				var down: float = PI * 0.5 * float(ring + corner.y) / 7.0
				var around: float = PI * float(side + corner.x) / 16.0
				points.append(
					(
						Vector3(
							cos(around), cos(down) * sin(around) * way, -sin(down) * sin(around)
						)
						* size
					)
				)
			var out: Vector3 = (points[0] + points[2]) * Vector3(1.0, 1.0, 3.0)
			MeshKit.quad(tool, points[0], points[1], points[2], points[3], paint, out)
	if way < 0.0:
		return
	for lash: int in 5:
		var turn: float = PI * (0.18 + 0.16 * float(lash))
		var at: Vector3 = Vector3(cos(turn) * size.x, 0.0, -sin(turn) * size.z)
		var tilt: Basis = Basis(Vector3.UP, turn - PI * 0.5) * Basis(Vector3.RIGHT, -1.1)
		MeshKit.prism_along(tool, at, tilt, Vector2(0.035, 0.008), 0.24, Color("2a2233"))


static func lips(tool: SurfaceTool) -> void:
	var red: Color = MeshKit.glossy(Color("d1203f"), 0.8)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.13, 0.06, 0.0),
			Vector3(0.17, 0.075, 0.08),
			red,
			Basis(Vector3.BACK, side * -0.25),
			12,
			8
		)
	MeshKit.blob(tool, Vector3(0.0, -0.05, 0.0), Vector3(0.23, 0.085, 0.08), red, Basis(), 13, 8)
	MeshKit.blob(tool, Vector3(0.0, 0.01, -0.05), Vector3(0.19, 0.022, 0.05), Color("4a1626"))


static func open_mouth(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3.ZERO, Vector3(0.4, 0.34, 0.1), Color("d1203f"), Basis(), 18, 10)
	MeshKit.blob(
		tool, Vector3(0.0, 0.0, -0.045), Vector3(0.31, 0.26, 0.08), Color("3a1020"), Basis(), 18, 10
	)
	MeshKit.blob(tool, Vector3(0.0, -0.13, -0.09), Vector3(0.2, 0.1, 0.05), Color("ff7d7d"))


## A piece of an arm, 1 m long from its origin along +Y, 1 m thick, suckers toward -Z.
static func piece(tool: SurfaceTool) -> void:
	var skin: Color = MeshKit.glossy(SKIN, 0.6)
	MeshKit.blob(tool, Vector3(0.0, 0.5, 0.0), Vector3(0.5, 0.68, 0.5), skin, Basis(), 13, 9)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.2, 0.5 + 0.22 * side, -0.42),
			Vector3(0.15, 0.17, 0.12),
			PALE,
			Basis(),
			9,
			6
		)


static func hat(tool: SurfaceTool) -> void:
	var straw: Color = Color("f3dc97")
	(
		CrewBody
		. lathe(
			tool,
			Vector3.ZERO,
			[
				Vector2(0.0, 0.0),
				Vector2(0.0, 0.78),
				Vector2(0.05, 0.8),
				Vector2(0.09, 0.45),
				Vector2(0.36, 0.4),
				Vector2(0.44, 0.3),
				Vector2(0.45, 0.0),
			],
			[straw],
			1.0,
			Basis.IDENTITY,
			26
		)
	)
	CrewBody.lathe(
		tool,
		Vector3(0.0, 0.1, 0.0),
		[Vector2(0.0, 0.46), Vector2(0.12, 0.445)],
		[Color("3f8f6a")],
		1.0,
		Basis.IDENTITY,
		26
	)
	for cherry: int in 3:
		var at: Vector3 = Vector3(
			-0.12 + 0.17 * float(cherry), 0.2 + 0.05 * float(cherry % 2), -0.5
		)
		MeshKit.blob(
			tool, at, Vector3.ONE * 0.1, MeshKit.glossy(Color("d81f3a"), 0.95), Basis(), 12, 9
		)
		MeshKit.prism_along(
			tool,
			at,
			Basis(Vector3.BACK, 0.3 - 0.3 * float(cherry)),
			Vector2(0.014, 0.01),
			0.3,
			Color("4f7a35")
		)
	MeshKit.blob(tool, Vector3(0.06, 0.48, -0.44), Vector3(0.17, 0.05, 0.09), Color("6cab45"))


static func cup(tool: SurfaceTool) -> void:
	var china: Color = MeshKit.glossy(Color("fbf6ee"), 0.9)
	(
		CrewBody
		. lathe(
			tool,
			Vector3.ZERO,
			[
				Vector2(0.0, 0.0),
				Vector2(0.0, 0.12),
				Vector2(0.1, 0.2),
				Vector2(0.27, 0.24),
				Vector2(0.27, 0.21),
				Vector2(0.23, 0.0),
			],
			[china, china, china, china, Color("a5622e")],
			1.0,
			Basis.IDENTITY,
			18
		)
	)
	for dot: int in 6:
		var turn: float = TAU * float(dot) / 6.0
		MeshKit.blob(
			tool,
			Vector3(cos(turn) * 0.225, 0.16, sin(turn) * 0.225),
			Vector3.ONE * 0.035,
			Color("d1203f"),
			Basis(),
			7,
			5
		)


static func toothpick(tool: SurfaceTool) -> void:
	var wood: Color = Color("d9a566")
	MeshKit.prism(tool, Vector3(0.0, -0.7, 0.0), 0.055, 0.06, 1.0, 8, wood)
	MeshKit.blob(tool, Vector3(0.0, 0.6, 0.0), Vector3(0.2, 0.42, 0.05), wood.lightened(0.12))


static func napkin(tool: SurfaceTool) -> void:
	var cloth: Color = Color("fffaf0")
	MeshKit.blob(
		tool,
		Vector3(0.0, -0.72, -0.86),
		Vector3(0.62, 0.42, 0.14),
		cloth,
		Basis(Vector3.RIGHT, 0.3),
		16,
		9
	)
	for stripe: int in 3:
		MeshKit.blob(
			tool,
			Vector3(-0.3 + 0.3 * float(stripe), -0.74, -0.99),
			Vector3(0.05, 0.3, 0.03),
			Color("e5383f"),
			Basis(Vector3.RIGHT, 0.3),
			8,
			6
		)
