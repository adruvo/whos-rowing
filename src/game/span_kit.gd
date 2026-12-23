class_name SpanKit
extends RefCounted
## The wonders of the legs (LegWonders) that go over the river or stand on both banks. They stand at
## the origin with the river running along Z, half meters of water to each side and the surface at
## y 0. Nothing hangs lower than CLEAR over the water, so boat and camera pass below.

const CLEAR: float = 9.4
const STONE: Color = WonderKit.STONE
const WOOD: Color = WonderKit.WOOD
const WOOD_DARK: Color = WonderKit.WOOD_DARK
const IRON: Color = WonderKit.IRON
const BONE: Color = WonderKit.BONE
const RED: Color = WonderKit.RED
const GOLD: Color = WonderKit.GOLD
const LIGHT: Color = WonderKit.LIGHT


## The gate of a town that is gone: two towers in the shallows of both banks and a wall with
## banners over the river. The grille is a mesh of its own.
static func gate(tool: SurfaceTool, half: float) -> void:
	for side: float in [-1.0, 1.0]:
		for course: int in 20:
			var tint: Color = STONE.darkened(0.2 * RiverScenery.hash_of(course * 7 + int(side)))
			MeshKit.prism(
				tool,
				Vector3(side * (half + 2.4), -2.5 + 0.8 * float(course), 0.0),
				2.7 if course < 17 else 3.1,
				2.7 if course < 17 else 3.1,
				0.8,
				14,
				tint
			)
		for tooth: int in 9:
			var turn: float = TAU * float(tooth) / 9.0
			MeshKit.box(
				tool,
				Vector3(side * (half + 2.4) + cos(turn) * 2.8, 13.9, sin(turn) * 2.8),
				Vector3(0.6, 1.1, 0.9),
				STONE,
				Basis(Vector3.UP, -turn)
			)
		MeshKit.prism(
			tool, Vector3(side * (half + 2.4), 13.5, 0.0), 2.2, 0.05, 4.6, 14, Color("4d5a73")
		)
	var blocks: int = 14
	for row: int in 3:
		for block: int in blocks:
			var x: float = lerpf(-half, half, (float(block) + 0.5) / float(blocks))
			var arch: float = 0.8 * pow(absf(x) / half, 2.0) if row == 0 else 0.0
			MeshKit.box(
				tool,
				Vector3(x, CLEAR + 0.55 + 1.05 * float(row) - arch * 0.5, 0.0),
				Vector3(2.0 * half / float(blocks) - 0.04, 1.02 + arch, 2.2),
				STONE.darkened(0.18 * RiverScenery.hash_of(block * 5 + row * 31))
			)
	for tooth: int in blocks:
		if tooth % 2 == 0:
			var x: float = lerpf(-half, half, (float(tooth) + 0.5) / float(blocks))
			MeshKit.box(tool, Vector3(x, CLEAR + 3.9, 0.8), Vector3(1.0, 0.9, 0.5), STONE)
			MeshKit.box(tool, Vector3(x, CLEAR + 3.9, -0.8), Vector3(1.0, 0.9, 0.5), STONE)
	for banner: int in 3:
		var x: float = (float(banner) - 1.0) * half * 0.55
		for strip: int in 4:
			MeshKit.box(
				tool,
				Vector3(x, CLEAR + 2.6 - 0.62 * float(strip), 1.18),
				Vector3(1.5 - 0.3 * float(maxi(strip - 2, 0)), 0.62, 0.06),
				RED if banner % 2 == 0 else Color("2f6fa8")
			)
		MeshKit.blob(tool, Vector3(x, CLEAR + 2.0, 1.24), Vector3(0.36, 0.36, 0.05), GOLD)


## The iron grille of the gate, 0 at its lower end.
static func grille(tool: SurfaceTool, half: float) -> void:
	var bars: int = maxi(roundi(half * 1.5), 6)
	for bar: int in bars:
		var x: float = lerpf(-half + 0.4, half - 0.4, float(bar) / float(bars - 1))
		MeshKit.prism(tool, Vector3(x, 0.5, 0.0), 0.12, 0.12, 9.6, 6, IRON)
		MeshKit.prism(tool, Vector3(x, 0.0, 0.0), 0.02, 0.16, 0.5, 6, IRON)
	for rail: int in 5:
		MeshKit.box(
			tool, Vector3(0.0, 1.4 + 2.0 * float(rail), 0.0), Vector3(half * 2.0, 0.2, 0.14), IRON
		)


## A trestle of timber over the river with rails on it.
static func trestle(tool: SurfaceTool, half: float) -> void:
	var out: float = half + 14.0
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			tool, Vector3(0.0, CLEAR + 0.35, side * 0.75), Vector3(out * 2.0, 0.45, 0.3), WOOD_DARK
		)
		MeshKit.box(
			tool, Vector3(0.0, CLEAR + 1.0, side * 0.55), Vector3(out * 2.0, 0.12, 0.1), IRON
		)
	var ties: int = int(out * 1.6)
	for tie: int in ties:
		MeshKit.box(
			tool,
			Vector3(lerpf(-out, out, float(tie) / float(ties - 1)), CLEAR + 0.75, 0.0),
			Vector3(0.36, 0.18, 2.3),
			WOOD.darkened(0.25 * RiverScenery.hash_of(tie * 3))
		)
	for side: float in [-1.0, 1.0]:
		for bent: int in 3:
			var x: float = side * (half + 1.6 + 5.2 * float(bent))
			for post: float in [-1.0, 1.0]:
				MeshKit.prism_along(
					tool,
					Vector3(x, -2.0, post * 2.2),
					Basis(Vector3.RIGHT, -post * 0.12),
					Vector2(0.27, 0.22),
					CLEAR + 2.2,
					WOOD_DARK
				)
			for level: int in 3:
				var y: float = 1.6 + 2.8 * float(level)
				MeshKit.box(tool, Vector3(x, y, 0.0), Vector3(0.2, 0.24, 4.0), WOOD)
				MeshKit.box(
					tool,
					Vector3(x, y + 1.3, 0.0),
					Vector3(0.16, 0.2, 4.4),
					WOOD,
					Basis(Vector3.RIGHT, 0.6 if level % 2 == 0 else -0.6)
				)
		# A brace from the first bent to the middle of the span.
		MeshKit.prism_along(
			tool,
			Vector3(side * (half + 1.4), 5.2, 0.0),
			Basis(Vector3.BACK, side * 0.98),
			Vector2(0.24, 0.2),
			6.6,
			WOOD_DARK
		)


## A mine cart full of gold with two people who are not in control of it. Rolls along X.
static func cart(tool: SurfaceTool) -> void:
	MeshKit.box(tool, Vector3(0.0, 1.0, 0.0), Vector3(2.5, 1.1, 1.6), Color("5d6570"))
	MeshKit.box(tool, Vector3(0.0, 1.56, 0.0), Vector3(2.7, 0.14, 1.8), IRON)
	for nugget: int in 7:
		MeshKit.blob(
			tool,
			Vector3(
				-0.8 + 0.27 * float(nugget),
				1.7 + 0.12 * float(nugget % 2),
				0.3 - 0.5 * float(nugget % 2)
			),
			Vector3(0.34, 0.26, 0.32),
			MeshKit.glossy(GOLD, 0.7),
			Basis(),
			7,
			5
		)
	for rider: int in 2:
		var at: Vector3 = Vector3(0.65 - 1.2 * float(rider), 2.0, 0.0)
		var shirt: Color = Color("2fa8e0") if rider == 0 else Color("6cc234")
		MeshKit.blob(tool, at, Vector3(0.36, 0.48, 0.34), shirt)
		MeshKit.blob(tool, at + Vector3(0.0, 0.75, 0.0), Vector3(0.38, 0.38, 0.38), Color("f2b98a"))
		MeshKit.blob(tool, at + Vector3(0.02, 1.02, 0.0), Vector3(0.42, 0.2, 0.42), GOLD)
		for side: float in [-1.0, 1.0]:
			MeshKit.prism_along(
				tool,
				at + Vector3(0.0, 0.2, side * 0.3),
				Basis(Vector3.RIGHT, side * 0.5),
				Vector2(0.11, 0.1),
				1.1,
				Color("f2b98a")
			)
			MeshKit.blob(
				tool, at + Vector3(0.32, 0.82, side * 0.14), Vector3(0.09, 0.12, 0.1), Color.WHITE
			)
	for wheel: Vector2 in [
		Vector2(-0.75, -0.8), Vector2(0.75, -0.8), Vector2(-0.75, 0.8), Vector2(0.75, 0.8)
	]:
		MeshKit.prism_along(
			tool,
			Vector3(wheel.x, 0.36, wheel.y - 0.08),
			Basis(Vector3.RIGHT, PI * 0.5),
			Vector2(0.36, 0.36),
			0.16,
			IRON
		)


## A wall of rock over the river with a hole in it the shape of a keyhole.
static func keyhole(tool: SurfaceTool, half: float, rock: Color) -> void:
	var tones: PackedColorArray = [rock, rock.lightened(0.12), rock.darkened(0.14)]
	# Up both sides to the shoulder, then the round top of the hole: broken rock, like the cliffs.
	for side: float in [-1.0, 1.0]:
		for step: int in 6:
			var up: float = float(step) / 5.0
			var x: float = half + 3.2 - 2.0 * sin(up * PI * 0.5)
			for layer: int in 2:
				var dice: int = step * 5 + layer * 3 + int(side)
				var tilt: Vector3 = Vector3(
					0.24 * sin(dice * 1.7), dice * 1.3, 0.2 * cos(dice * 2.1)
				)
				WonderKit.block(
					tool,
					dice % 5,
					tones[(step + layer) % 3],
					Transform3D(
						Basis.from_euler(tilt).scaled(Vector3(2.7, 2.3, 2.7)),
						Vector3(side * (x + 1.1 * layer), -0.9 + 9.4 * up, -1.0 + 2.0 * layer)
					)
				)
	for step: int in 12:
		var turn: float = PI * float(step) / 11.0
		var wide: float = half + 1.2
		var at: Vector3 = Vector3(cos(turn) * wide, 9.0 + sin(turn) * 7.8, 0.5 * sin(step * 1.9))
		var tilt: Basis = Basis(Vector3.BACK, turn) * Basis(Vector3.UP, 0.4 * sin(step * 2.7))
		WonderKit.block(
			tool, step % 5, tones[step % 3], Transform3D(tilt.scaled(Vector3(2.3, 3.0, 3.1)), at)
		)
	for tuft: int in 9:
		var x: float = lerpf(-half, half, float(tuft) / 8.0) * 0.8
		var y: float = 10.4 + 7.6 * sqrt(maxf(1.0 - pow(x / (half + 0.7), 2.0), 0.0))
		MeshKit.blob(
			tool, Vector3(x, y, 0.4), Vector3(1.4, 0.7, 1.5), Color("7f8f3c"), Basis(), 9, 5
		)


## The key of the hole, hung up over it on a chain. Hangs from the origin.
static func key(tool: SurfaceTool) -> void:
	var gold: Color = MeshKit.glossy(GOLD, 0.75)
	for link: int in 4:
		MeshKit.blob(
			tool, Vector3(0.0, -0.3 - 0.45 * float(link), 0.0), Vector3(0.12, 0.26, 0.12), IRON
		)
	for bead: int in 14:
		var turn: float = TAU * float(bead) / 14.0
		MeshKit.blob(
			tool,
			Vector3(cos(turn) * 0.95, -2.9 + sin(turn) * 0.95, 0.0),
			Vector3(0.34, 0.34, 0.24),
			gold,
			Basis(),
			8,
			6
		)
	MeshKit.prism(tool, Vector3(0.0, -7.0, 0.0), 0.26, 0.26, 3.3, 10, gold)
	MeshKit.box(tool, Vector3(0.6, -6.7, 0.0), Vector3(1.1, 0.42, 0.3), gold)
	MeshKit.box(tool, Vector3(0.5, -5.8, 0.0), Vector3(0.9, 0.42, 0.3), gold)


## The ribs of something that was very big, over the river.
static func ribs(tool: SurfaceTool, half: float) -> void:
	for rib: int in 7:
		var z: float = 9.0 - 3.0 * float(rib)
		var size: float = 1.0 - 0.012 * z * z * 0.25
		for side: float in [-1.0, 1.0]:
			var last: Vector3 = Vector3.INF
			for step: int in 9:
				var turn: float = PI * 0.5 * float(step) / 8.0
				var at: Vector3 = Vector3(
					side * (half + 2.6) * cos(turn * 0.98), -1.6 + (12.6 * size) * sin(turn), z
				)
				if last != Vector3.INF:
					var way: Vector3 = at - last
					MeshKit.prism_along(
						tool,
						last - way * 0.06,
						Basis(Quaternion(Vector3.UP, way.normalized())),
						Vector2(0.52 - 0.02 * float(step), 0.5 - 0.02 * float(step)),
						way.length() * 1.12,
						BONE.darkened(0.12 * RiverScenery.hash_of(rib * 9 + step))
					)
				last = at
		MeshKit.blob(
			tool,
			Vector3(0.0, -1.2 + 12.6 * size, z),
			Vector3(1.0, 0.8, 1.35),
			BONE.lightened(0.1),
			Basis(),
			10,
			7
		)


## Its skull, on the bank. The jaw is a mesh of its own.
static func skull(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3(-0.6, 4.4, 0.0), Vector3(3.1, 2.5, 2.7), BONE, Basis(), 20, 12)
	MeshKit.blob(
		tool, Vector3(2.4, 3.6, 0.0), Vector3(2.6, 1.3, 1.6), BONE.lightened(0.06), Basis(), 16, 9
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool, Vector3(1.5, 5.2, side * 1.5), Vector3(0.75, 0.85, 0.75), Color("2a2226")
		)
		MeshKit.blob(tool, Vector3(4.6, 4.1, side * 0.5), Vector3(0.4, 0.3, 0.22), Color("2a2226"))
		MeshKit.prism_along(
			tool,
			Vector3(-1.4, 6.3, side * 1.3),
			Basis(Vector3.BACK, 0.9) * Basis(Vector3.RIGHT, side * 0.4),
			Vector2(0.55, 0.04),
			3.4,
			BONE.darkened(0.15)
		)
		for tooth: int in 5:
			MeshKit.prism(
				tool,
				Vector3(1.2 + 0.75 * float(tooth), 1.9, side * (1.2 - 0.12 * float(tooth))),
				0.02,
				0.22,
				0.8,
				6,
				Color("fffaf0")
			)


static func jaw(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3(2.4, -0.2, 0.0), Vector3(2.5, 0.5, 1.35), BONE.darkened(0.08))
	for side: float in [-1.0, 1.0]:
		for tooth: int in 5:
			MeshKit.prism(
				tool,
				Vector3(1.1 + 0.75 * float(tooth), 0.05, side * (1.0 - 0.1 * float(tooth))),
				0.2,
				0.02,
				0.7,
				6,
				Color("fffaf0")
			)


## A king of stone with one hand held up over the river. Looks along +X. The head is apart.
static func king(tool: SurfaceTool, side: float) -> void:
	var rock: Color = Color("8f979c")
	MeshKit.box(tool, Vector3(0.0, -0.6, 0.0), Vector3(5.4, 3.6, 5.4), rock.darkened(0.22))
	MeshKit.prism(tool, Vector3(0.0, 1.2, 0.0), 2.3, 1.6, 5.6, 12, rock)
	for fold: int in 9:
		var turn: float = TAU * float(fold) / 9.0
		MeshKit.prism_along(
			tool,
			Vector3(cos(turn) * 2.2, 1.2, sin(turn) * 2.2),
			Basis(
				Quaternion(
					Vector3.UP, Vector3(-cos(turn) * 0.13, 1.0, -sin(turn) * 0.13).normalized()
				)
			),
			Vector2(0.42, 0.24),
			5.4,
			rock.darkened(0.12)
		)
	MeshKit.blob(tool, Vector3(0.0, 7.6, 0.0), Vector3(1.75, 2.0, 2.2), rock, Basis(), 16, 10)
	MeshKit.prism(tool, Vector3(0.0, 6.2, 0.0), 1.9, 1.9, 0.35, 14, GOLD.darkened(0.2))
	# One arm says stop, the other leans on a sword (or, over there, an oar).
	MeshKit.prism_along(
		tool,
		Vector3(0.4, 8.6, side * 1.8),
		Basis(Vector3.BACK, -1.15),
		Vector2(0.62, 0.46),
		3.4,
		rock.lightened(0.05)
	)
	MeshKit.box(tool, Vector3(3.8, 10.5, side * 1.8), Vector3(0.4, 1.5, 1.3), rock.lightened(0.1))
	for finger: int in 4:
		MeshKit.box(
			tool,
			Vector3(3.8, 11.6, side * 1.8 - 0.48 + 0.32 * float(finger)),
			Vector3(0.3, 1.0, 0.24),
			rock.lightened(0.1)
		)
	MeshKit.prism(tool, Vector3(2.1, 1.0, -side * 1.7), 0.2, 0.2, 6.6, 8, rock.darkened(0.2))
	MeshKit.box(tool, Vector3(2.1, 2.0, -side * 1.7), Vector3(0.24, 2.6, 0.9), rock.darkened(0.1))
	MeshKit.blob(tool, Vector3(1.6, 7.4, -side * 1.6), Vector3(0.8, 0.5, 0.5), rock.lightened(0.05))


static func king_head(tool: SurfaceTool) -> void:
	var rock: Color = Color("9aa2a6")
	MeshKit.blob(tool, Vector3(0.0, 1.3, 0.0), Vector3(1.35, 1.5, 1.3), rock, Basis(), 16, 10)
	MeshKit.blob(tool, Vector3(0.9, 0.2, 0.0), Vector3(0.8, 1.3, 0.95), rock.darkened(0.15))
	MeshKit.blob(tool, Vector3(1.4, 1.2, 0.0), Vector3(0.36, 0.44, 0.26), rock.lightened(0.08))
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool, Vector3(1.18, 1.65, side * 0.5), Vector3(0.2, 0.2, 0.24), Color("e9edf0")
		)
		MeshKit.blob(
			tool, Vector3(1.34, 1.63, side * 0.5), Vector3(0.09, 0.13, 0.11), Color("2a2f36")
		)
		MeshKit.box(
			tool,
			Vector3(1.24, 2.0, side * 0.5),
			Vector3(0.24, 0.16, 0.7),
			rock.darkened(0.3),
			Basis(Vector3.RIGHT, side * 0.22)
		)
	MeshKit.prism(tool, Vector3(0.0, 2.3, 0.0), 1.3, 1.45, 0.6, 14, GOLD)
	for point: int in 7:
		var turn: float = TAU * float(point) / 7.0
		MeshKit.prism(
			tool, Vector3(cos(turn) * 1.35, 2.9, sin(turn) * 1.35), 0.3, 0.03, 0.8, 6, GOLD
		)


## Two ends of a viaduct with nothing between them.
static func viaduct(tool: SurfaceTool, half: float) -> void:
	var brick: Color = Color("8d5f4e")
	for side: float in [-1.0, 1.0]:
		for pier: int in 2:
			var x: float = side * (half + 2.2 + 8.0 * float(pier))
			for course: int in 14:
				MeshKit.box(
					tool,
					Vector3(x, -2.2 + 0.9 * float(course), 0.0),
					Vector3(2.6 - 0.02 * float(course), 0.88, 4.2),
					brick.darkened(0.25 * RiverScenery.hash_of(course * 3 + pier * 17))
				)
		var last: int = 12 if side < 0.0 else 9
		for block: int in last:
			var x: float = side * (half + 15.0 - 1.5 * float(block))
			MeshKit.box(
				tool,
				Vector3(x, 10.6 + 0.12 * RiverScenery.hash_of(block), 0.0),
				Vector3(1.46, 1.5, 4.6),
				brick.darkened(0.2 * RiverScenery.hash_of(block * 7 + int(side)))
			)
			for rail: float in [-1.0, 1.0]:
				MeshKit.box(tool, Vector3(x, 11.45, rail * 0.8), Vector3(1.6, 0.14, 0.14), IRON)
		# Rails that bend down into the air.
		for rail: float in [-1.0, 1.0]:
			MeshKit.prism_along(
				tool,
				Vector3(side * (half - 1.2), 11.4, rail * 0.8),
				Basis(Vector3.BACK, side * (PI * 0.5 + 0.5)),
				Vector2(0.09, 0.07),
				3.4,
				IRON
			)


## An old engine. Its wheels stand on y 0, it drives along +X.
static func engine(tool: SurfaceTool) -> void:
	var green: Color = MeshKit.glossy(Color("2f6b4a"), 0.5)
	MeshKit.prism_along(
		tool,
		Vector3(-0.4, 2.1, 0.0),
		Basis(Vector3.BACK, -PI * 0.5),
		Vector2(1.15, 1.15),
		4.6,
		green
	)
	MeshKit.prism_along(
		tool, Vector3(4.2, 2.1, 0.0), Basis(Vector3.BACK, -PI * 0.5), Vector2(1.2, 0.9), 0.3, IRON
	)
	MeshKit.box(tool, Vector3(0.9, 0.9, 0.0), Vector3(6.6, 0.5, 2.0), RED)
	MeshKit.box(tool, Vector3(-1.5, 2.6, 0.0), Vector3(2.2, 3.0, 2.5), green)
	MeshKit.box(tool, Vector3(-1.5, 4.25, 0.0), Vector3(2.8, 0.25, 2.9), IRON)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(tool, Vector3(-1.5, 3.2, side * 1.27), Vector3(1.1, 0.95, 0.08), LIGHT)
		for wheel: int in 4:
			MeshKit.prism_along(
				tool,
				Vector3(-1.9 + 1.5 * float(wheel), 0.62, side * 1.05 - 0.1),
				Basis(Vector3.RIGHT, PI * 0.5),
				Vector2(0.66, 0.66),
				0.2,
				RED.darkened(0.2)
			)
	MeshKit.prism(tool, Vector3(3.3, 3.1, 0.0), 0.32, 0.5, 1.5, 12, IRON)
	MeshKit.prism(tool, Vector3(1.8, 3.1, 0.0), 0.42, 0.3, 0.6, 12, MeshKit.glossy(GOLD, 0.7))
	MeshKit.blob(tool, Vector3(4.6, 2.9, 0.0), Vector3(0.3, 0.42, 0.42), LIGHT)
	MeshKit.prism_along(
		tool, Vector3(4.3, 0.2, 0.0), Basis(Vector3.BACK, -0.9), Vector2(1.1, 0.3), 1.0, RED
	)


## A coach behind it.
static func coach(tool: SurfaceTool) -> void:
	MeshKit.box(tool, Vector3(0.0, 2.2, 0.0), Vector3(5.4, 2.4, 2.4), MeshKit.glossy(RED, 0.4))
	MeshKit.box(tool, Vector3(0.0, 3.5, 0.0), Vector3(5.8, 0.3, 2.7), Color("d8cdb8"))
	MeshKit.box(tool, Vector3(0.0, 0.9, 0.0), Vector3(5.6, 0.3, 2.0), IRON)
	for side: float in [-1.0, 1.0]:
		for window: int in 4:
			MeshKit.box(
				tool,
				Vector3(-1.95 + 1.3 * float(window), 2.5, side * 1.22),
				Vector3(0.9, 0.9, 0.08),
				LIGHT
			)
		for wheel: float in [-1.7, 1.7]:
			MeshKit.prism_along(
				tool,
				Vector3(wheel, 0.5, side * 1.0 - 0.1),
				Basis(Vector3.RIGHT, PI * 0.5),
				Vector2(0.5, 0.5),
				0.2,
				IRON
			)


## The sign before the long drop.
static func sign_board(tool: SurfaceTool) -> void:
	for post: float in [-1.7, 1.7]:
		MeshKit.prism(tool, Vector3(0.0, -1.0, post), 0.2, 0.17, 5.6, 8, WOOD_DARK)
	for plank: int in 3:
		MeshKit.box(
			tool,
			Vector3(0.1, 2.5 + 0.82 * float(plank), 0.1 * float(plank % 2)),
			Vector3(0.18, 0.78, 4.8 - 0.3 * float(plank % 2)),
			Color("d8b06a").darkened(0.1 * float(plank % 2))
		)
	# A boat that points straight down, and an arrow: nobody reads letters on a river.
	MeshKit.prism_along(
		tool, Vector3(0.26, 4.4, 1.0), Basis(Vector3.RIGHT, PI - 0.25), Vector2(0.34, 0.1), 1.5, RED
	)
	MeshKit.box(tool, Vector3(0.26, 3.7, -0.9), Vector3(0.1, 1.3, 0.3), Color("2a2226"))
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			tool,
			Vector3(0.26, 3.0, -0.9 + side * 0.28),
			Vector3(0.1, 0.26, 0.95),
			Color("2a2226"),
			Basis(Vector3.RIGHT, -side * 0.8)
		)
	MeshKit.blob(tool, Vector3(0.1, 5.3, 0.0), Vector3(0.55, 0.6, 0.55), BONE)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool, Vector3(0.52, 5.4, side * 0.2), Vector3(0.14, 0.17, 0.14), Color("2a2226")
		)
