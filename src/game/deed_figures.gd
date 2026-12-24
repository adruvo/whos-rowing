class_name DeedFigures
extends RefCounted
## The bodies of what waits for the whole crew (DeedView), built in code: the pieces of a jam and
## the beaver on it.

const EYE: Color = Color("2a2226")


## One piece of a jam, 1 m thick around its origin and lying along X. look: the river.
static func piece(look: int, index: int) -> MeshInstance3D:
	return MeshKit.kept(
		["jam", look, index % 3], func(tool: SurfaceTool) -> void: _piece(tool, look, index % 3)
	)


static func beaver() -> MeshInstance3D:
	return MeshKit.kept(["beaver"], _beaver)


static func _piece(tool: SurfaceTool, look: int, index: int) -> void:
	var turn: Basis = Basis(Vector3.BACK, PI * 0.5)
	if look == 1:
		# The fen: a mat of moss and lilies on old roots.
		var moss: Color = Color("5d8a45").darkened(0.08 * float(index))
		MeshKit.blob(tool, Vector3.ZERO, Vector3(2.1, 0.42, 1.0), moss, Basis(), 14, 8)
		MeshKit.prism_along(
			tool, Vector3(-1.9, 0.2, 0.3), turn.inverse(), Vector2(0.16, 0.1), 3.4, Color("5b4636")
		)
		for leaf: int in 3:
			var at: Vector3 = Vector3(-1.2 + 1.2 * float(leaf), 0.42, 0.45 - 0.4 * float(leaf % 2))
			MeshKit.prism(tool, at, 0.46, 0.42, 0.06, 11, Color("7db556"))
		MeshKit.blob(
			tool, Vector3(0.1, 0.62, -0.1), Vector3(0.24, 0.2, 0.24), Color("f6b7cf"), Basis(), 9, 6
		)
	elif look == 4:
		var ice: Color = MeshKit.glossy(Color("b9e2f7").darkened(0.05 * float(index)), 0.5)
		var tilt: Basis = Basis(Vector3.BACK, 0.12 * float(index - 1))
		MeshKit.box(tool, Vector3.ZERO, Vector3(3.6, 0.6, 1.9), ice, tilt)
		MeshKit.box(
			tool, Vector3(0.5, 0.45, 0.2), Vector3(1.7, 0.5, 1.0), Color("f6fcff"), tilt.inverse()
		)
	elif look == 5:
		# An arm of the kraken, thick as a barrel, suckers up.
		var skin: Color = MeshKit.glossy(Color("8d4a78"), 0.6)
		MeshKit.blob(tool, Vector3.ZERO, Vector3(1.9, 0.68, 0.68), skin, Basis(), 16, 10)
		for spot: int in 3:
			var at: Vector3 = Vector3(-1.0 + float(spot), 0.42, 0.42)
			MeshKit.blob(tool, at, Vector3(0.27, 0.2, 0.2), Color("f3c9b4"), Basis(), 10, 6)
	else:
		var bark: Color = [Color("7a5233"), Color("8b6240"), Color("6a4a33")][index]
		MeshKit.prism_along(
			tool, Vector3(-2.0, 0.0, 0.0), turn.inverse(), Vector2(0.5, 0.44), 4.0, bark
		)
		for side: float in [-1.0, 1.0]:
			MeshKit.prism_along(
				tool,
				Vector3(side * 2.0, 0.0, 0.0),
				turn if side < 0.0 else turn.inverse(),
				Vector2(0.4, 0.37),
				0.05,
				Color("e6c48f")
			)
		if index == 1:
			var up: Basis = Basis(Vector3.BACK, -0.5)
			MeshKit.prism_along(
				tool, Vector3(0.6, 0.3, 0.0), up, Vector2(0.13, 0.08), 0.9, bark.lightened(0.1)
			)
			MeshKit.blob(tool, Vector3(1.05, 1.1, 0.0), Vector3(0.34, 0.2, 0.3), Color("7db556"))


static func _beaver(tool: SurfaceTool) -> void:
	var fur: Color = Color("5f4130")
	MeshKit.blob(tool, Vector3(0.0, 0.5, 0.0), Vector3(0.46, 0.52, 0.42), fur)
	MeshKit.blob(tool, Vector3(0.0, 0.45, 0.24), Vector3(0.3, 0.36, 0.26), Color("c99a68"))
	MeshKit.blob(tool, Vector3(0.0, 1.12, 0.08), Vector3(0.36, 0.33, 0.34), fur)
	MeshKit.blob(tool, Vector3(0.0, 1.03, 0.36), Vector3(0.2, 0.15, 0.16), Color("c99a68"))
	MeshKit.blob(tool, Vector3(0.0, 1.12, 0.5), Vector3(0.09, 0.07, 0.06), EYE, Basis(), 8, 5)
	MeshKit.box(tool, Vector3(0.0, 0.82, 0.49), Vector3(0.24, 0.3, 0.07), Color("ffe9b0"))
	# The flat tail stands up beside it, or nobody would know it from the bears.
	MeshKit.blob(
		tool,
		Vector3(0.78, 0.62, -0.2),
		Vector3(0.32, 0.62, 0.08),
		Color("3a2a26"),
		Basis(Vector3.BACK, -0.6)
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(side * 0.28, 1.4, 0.0), Vector3.ONE * 0.11, fur.darkened(0.2))
		MeshKit.blob(tool, Vector3(side * 0.14, 1.2, 0.36), Vector3.ONE * 0.06, EYE, Basis(), 8, 5)
		MeshKit.blob(
			tool,
			Vector3(side * 0.42, 0.62, 0.2),
			Vector3(0.12, 0.26, 0.12),
			fur.darkened(0.1),
			Basis(Vector3.BACK, side * 0.7)
		)
