class_name ForkKit
extends RefCounted
## The things that stand around an island, built in code: the signpost with its pictures, the mill,
## the gate, the vault of the cave, the smugglers' lanterns and buoys, the piers. A picture looks
## toward +Z, up the river, where the boat comes from.

const WOOD: Color = Color("9a6b3d")
const WOOD_DARK: Color = Color("5a3a22")
const STONE: Color = Color("a89f92")
const NIGHT: Color = Color("252a3c")
const LIGHT: Color = Color("ffe0a0")
const PAPER: Color = Color("fff4dc")
const BOARD: float = 2.5


## The post of an island. Its boards hang on it (picture), the origin is the water at its foot.
static func post(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3(0.0, -1.5, 0.0), 0.3, 0.2, 8.1, 10, WOOD_DARK)
	MeshKit.prism(tool, Vector3(0.0, 6.6, 0.0), 0.34, 0.04, 0.5, 10, Color("c8503c"))
	for band: float in [1.2, 3.1, 5.6]:
		MeshKit.prism(tool, Vector3(0.0, band, 0.0), 0.31, 0.31, 0.18, 10, PAPER)
	for lamp: float in [-0.45, 0.45]:
		MeshKit.prism(tool, Vector3(lamp, 5.95, 0.2), 0.12, 0.14, 0.26, 8, LIGHT)
		MeshKit.prism(tool, Vector3(lamp, 6.21, 0.2), 0.2, 0.03, 0.14, 8, NIGHT)


## A board with a point toward its side, and what waits there on it.
static func picture(tool: SurfaceTool, side: float, arm: RiverFork.Arm) -> void:
	var at: Vector3 = Vector3(side * 1.75, 4.35, 0.18)
	MeshKit.box(tool, at, Vector3(BOARD + 0.22, BOARD + 0.22, 0.16), WOOD_DARK)
	MeshKit.box(tool, at + Vector3(0.0, 0.0, 0.05), Vector3(BOARD, BOARD, 0.14), PAPER)
	var tip: Vector3 = at + Vector3(side * (BOARD * 0.5 + 0.1), 0.0, 0.0)
	for face: float in [0.1, -0.08]:
		MeshKit.tri(
			tool,
			tip + Vector3(0.0, BOARD * 0.5, face),
			tip + Vector3(0.0, -BOARD * 0.5, face),
			tip + Vector3(side * 0.95, 0.0, face),
			Color("e8a92e"),
			Vector3(0.0, 0.0, face)
		)
	_draw(tool, at + Vector3(0.0, 0.0, 0.15), side, arm)


static func _draw(tool: SurfaceTool, at: Vector3, side: float, arm: RiverFork.Arm) -> void:
	var flat: Callable = func(
		center: Vector2, extent: Vector2, color: Color, turn: float = 0.0
	) -> void:
		MeshKit.box(
			tool,
			at + Vector3(center.x, center.y, 0.0),
			Vector3(extent.x, extent.y, 0.08),
			color,
			Basis(Vector3.BACK, turn)
		)
	match arm:
		RiverFork.Arm.SHORT_CUT:
			var blue: Color = Color("2f8fc4")
			for wave: int in 3:
				var y: float = -0.75 + 0.62 * float(wave)
				for part: int in 4:
					var up: float = 0.62 if part % 2 == 0 else -0.62
					flat.call(Vector2(-0.78 + 0.52 * float(part), y), Vector2(0.7, 0.2), blue, up)
			for arrow: float in [-0.35, 0.35]:
				for half: float in [-1.0, 1.0]:
					flat.call(
						Vector2(side * arrow, 0.92 + half * 0.13),
						Vector2(0.46, 0.17),
						Color("e0432f"),
						-half * side * 0.7
					)
		RiverFork.Arm.VILLAGE:
			flat.call(Vector2(0.0, -0.42), Vector2(1.45, 1.1), Color("e7c48c"))
			for half: float in [-1.0, 1.0]:
				flat.call(
					Vector2(half * 0.46, 0.47), Vector2(1.3, 0.24), Color("c8503c"), -half * 0.75
				)
			flat.call(Vector2(0.3, -0.58), Vector2(0.4, 0.78), WOOD_DARK)
			flat.call(Vector2(-0.35, -0.3), Vector2(0.42, 0.42), Color("5aa9d6"))
		RiverFork.Arm.MILL:
			for spoke: int in 4:
				flat.call(Vector2.ZERO, Vector2(1.9, 0.14), WOOD, PI * float(spoke) / 4.0)
			for step: int in 16:
				var turn: float = TAU * float(step) / 16.0
				var out: Vector2 = Vector2(cos(turn), sin(turn))
				flat.call(out * 0.82, Vector2(0.16, 0.36), WOOD_DARK, turn)
			flat.call(Vector2.ZERO, Vector2(0.34, 0.34), Color("e8a92e"), 0.78)
		RiverFork.Arm.CAVE:
			MeshKit.blob(
				tool,
				at + Vector3(0.0, -0.1, -0.02),
				Vector3(1.05, 1.0, 0.06),
				NIGHT,
				Basis(),
				18,
				8
			)
			flat.call(Vector2(0.0, -0.98), Vector2(2.2, 0.32), Color("8a8078"))
			MeshKit.blob(
				tool, at + Vector3(0.0, -0.1, 0.03), Vector3(0.5, 0.55, 0.05), Color("ffd45e")
			)
			flat.call(Vector2(0.0, 0.42), Vector2(0.5, 0.16), Color("c8503c"))
			flat.call(Vector2(0.0, -0.55), Vector2(0.62, 0.14), Color("c8503c"))
		RiverFork.Arm.CREEK:
			MeshKit.blob(tool, at, Vector3(0.85, 0.95, 0.06), Color("f2b98a"), Basis(), 16, 8)
			flat.call(Vector2(0.0, 0.62), Vector2(1.75, 0.42), Color("c22f2f"))
			flat.call(Vector2(0.0, 0.32), Vector2(1.7, 0.09), NIGHT, 0.18)
			flat.call(Vector2(-0.33, 0.12), Vector2(0.5, 0.42), NIGHT)
			MeshKit.blob(tool, at + Vector3(0.34, 0.12, 0.05), Vector3(0.12, 0.14, 0.05), NIGHT)
			for half: float in [-1.0, 1.0]:
				flat.call(
					Vector2(half * 0.26, -0.4), Vector2(0.6, 0.17), Color("5a3a22"), -half * 0.25
				)


## The mill house beside its gate: it looks at the water along +X.
static func mill(tool: SurfaceTool, snowy: bool) -> void:
	for course: int in 5:
		var tint: Color = STONE.darkened(0.08 * float(course % 2))
		MeshKit.box(
			tool, Vector3(0.0, -0.6 + 0.8 * float(course), 0.0), Vector3(5.2, 0.8, 6.2), tint
		)
	MeshKit.box(tool, Vector3(0.0, 4.6, 0.0), Vector3(5.6, 2.4, 6.6), Color("e2cfa4"))
	for beam: float in [-3.2, -1.1, 1.1, 3.2]:
		MeshKit.box(tool, Vector3(2.78, 4.6, beam), Vector3(0.2, 2.4, 0.24), WOOD_DARK)
	var roof: Color = Color("dfe9f6") if snowy else Color("a8462f")
	for half: float in [-1.0, 1.0]:
		for row: int in 5:
			var part: float = (float(row) + 0.5) / 5.0
			MeshKit.box(
				tool,
				Vector3(0.0, 8.7 - 3.0 * part, half * 3.9 * part),
				Vector3(6.4, 0.24, 1.15),
				roof.darkened(0.08 * float(row % 2)),
				Basis(Vector3.RIGHT, half * 0.65)
			)
	# The window of the miller, the chute for the sacks and the axle of the wheel.
	MeshKit.box(tool, Vector3(2.85, 4.75, 1.5), Vector3(0.2, 1.7, 1.7), WOOD_DARK)
	MeshKit.box(tool, Vector3(2.92, 4.75, 1.5), Vector3(0.16, 1.4, 1.4), LIGHT)
	MeshKit.box(
		tool, Vector3(3.7, 3.1, -2.2), Vector3(2.6, 0.14, 1.0), WOOD, Basis(Vector3.BACK, -0.42)
	)
	for sack: int in 3:
		MeshKit.blob(
			tool,
			Vector3(3.2, 0.6, 2.6 - 0.8 * float(sack)),
			Vector3(0.42, 0.55, 0.4),
			Color("eadcb8")
		)


## The wheel turns around the X axis.
static func wheel(tool: SurfaceTool) -> void:
	for rim: float in [-0.55, 0.55]:
		for step: int in 18:
			var turn: Basis = Basis(Vector3.RIGHT, TAU * float(step) / 18.0)
			MeshKit.box(
				tool, turn * Vector3(rim, 2.7, 0.0), Vector3(0.14, 0.3, 1.0), WOOD_DARK, turn
			)
	for step: int in 9:
		var turn: Basis = Basis(Vector3.RIGHT, TAU * float(step) / 9.0)
		MeshKit.box(tool, turn * Vector3(0.0, 1.35, 0.0), Vector3(0.12, 2.6, 0.16), WOOD, turn)
		MeshKit.box(tool, turn * Vector3(0.0, 2.7, 0.0), Vector3(1.1, 0.75, 0.1), WOOD, turn)
	MeshKit.prism_along(
		tool,
		Vector3(-1.0, 0.0, 0.0),
		Basis(Vector3.BACK, -PI * 0.5),
		Vector2(0.24, 0.24),
		2.0,
		WOOD_DARK
	)


## The frame of the gate, from one side of the arm to the other, open at the top.
static func gate_frame(tool: SurfaceTool, half: float) -> void:
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			tool,
			Vector3(side * (half + 0.1), 2.0, 0.0),
			Vector3(1.0, 8.0, 1.3),
			STONE.darkened(0.1)
		)
		MeshKit.box(tool, Vector3(side * (half + 0.1), 6.2, 0.0), Vector3(1.3, 0.5, 1.6), STONE)
	MeshKit.box(tool, Vector3(0.0, 6.75, 0.0), Vector3(half * 2.0 + 1.6, 0.5, 0.6), WOOD_DARK)


## The gate itself: it stands in the water and rises by its own height.
static func gate(tool: SurfaceTool, half: float) -> void:
	var boards: int = 11
	var wide: float = (half * 2.0 - 0.7) / float(boards)
	for board: int in boards:
		var x: float = (float(board) - float(boards - 1) * 0.5) * wide
		MeshKit.box(
			tool,
			Vector3(x, 0.55, 0.0),
			Vector3(wide - 0.04, 3.1, 0.24),
			WOOD.darkened(0.1 * float(board % 2))
		)
	for y: float in [0.2, 1.6]:
		MeshKit.box(tool, Vector3(0.0, y, 0.16), Vector3(half * 2.0 - 0.8, 0.26, 0.16), WOOD_DARK)
	# What to do, for everybody who can see: a horn in a red ring.
	MeshKit.prism_along(
		tool,
		Vector3(0.0, 1.0, 0.2),
		Basis(Vector3.RIGHT, PI * 0.5),
		Vector2(0.86, 0.86),
		0.12,
		PAPER
	)
	for step: int in 16:
		var turn: Basis = Basis(Vector3.BACK, TAU * float(step) / 16.0)
		MeshKit.box(
			tool,
			Vector3(0.0, 1.0, 0.34) + turn * Vector3(0.0, 0.78, 0.0),
			Vector3(0.34, 0.16, 0.08),
			Color("e0432f"),
			turn
		)
	var horn: Basis = Basis(Vector3.BACK, -PI * 0.5 + 0.2)
	MeshKit.prism_along(
		tool,
		Vector3(-0.42, 0.92, 0.38),
		horn,
		Vector2(0.08, 0.34),
		0.75,
		MeshKit.glossy(Color("e8a92e"), 0.7)
	)
	MeshKit.blob(tool, Vector3(-0.5, 0.9, 0.38), Vector3(0.17, 0.17, 0.12), NIGHT)


## One rib of the cave: two leaning pillars that nearly meet far above the boat, with teeth.
static func rib(tool: SurfaceTool, half: float, seed_value: int, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		for step: int in 7:
			var part: float = float(step) / 6.0
			var dice: float = RiverScenery.hash_of(seed_value * 31 + step * 7 + int(side))
			var x: float = side * (half + 1.7 - 6.0 * pow(part, 2.2))
			var fat: float = lerpf(2.4, 1.5, part) * (0.85 + dice * 0.3)
			MeshKit.blob(
				tool,
				Vector3(x, -0.6 + part * 11.5, (dice - 0.5) * 1.6),
				Vector3(fat, 1.5, 2.3),
				color.darkened(0.12 * dice),
				Basis(Vector3.BACK, dice),
				9,
				6
			)
	for tooth: int in 3:
		var dice: float = RiverScenery.hash_of(seed_value * 17 + tooth)
		MeshKit.prism(
			tool,
			Vector3((dice - 0.5) * 5.0, 8.4 + dice, float(tooth) - 1.0),
			0.03,
			0.4,
			2.6,
			7,
			color.lightened(0.08)
		)


## A post with a green lantern and an eye, at the smugglers'.
static func spy(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3(0.0, -1.2, 0.0), 0.12, 0.09, 3.9, 7, WOOD_DARK)
	MeshKit.box(tool, Vector3(0.0, 1.5, 0.12), Vector3(1.5, 0.75, 0.1), NIGHT)
	MeshKit.blob(tool, Vector3(0.0, 1.5, 0.2), Vector3(0.5, 0.24, 0.05), Color.WHITE)
	MeshKit.blob(tool, Vector3(0.12, 1.5, 0.24), Vector3(0.17, 0.2, 0.05), Color("2a2226"))
	MeshKit.prism(tool, Vector3(0.0, 2.7, 0.0), 0.16, 0.2, 0.42, 8, Color("8dffa0"))
	MeshKit.prism(tool, Vector3(0.0, 3.12, 0.0), 0.28, 0.04, 0.2, 8, NIGHT)


## A tent of old sails with barrels, where the brothers keep their things.
static func hideout(tool: SurfaceTool) -> void:
	for half: float in [-1.0, 1.0]:
		MeshKit.box(
			tool,
			Vector3(0.0, 1.5, half * 1.25),
			Vector3(5.0, 0.12, 3.9),
			Color("b9a27c") if half > 0.0 else Color("a48d69"),
			Basis(Vector3.RIGHT, half * 0.95)
		)
	MeshKit.prism(tool, Vector3(2.6, -0.4, 0.0), 0.1, 0.08, 5.4, 7, WOOD_DARK)
	MeshKit.box(tool, Vector3(3.3, 4.4, 0.0), Vector3(1.3, 0.85, 0.06), NIGHT)
	MeshKit.blob(tool, Vector3(3.3, 4.46, 0.05), Vector3(0.24, 0.22, 0.05), PAPER)
	MeshKit.box(tool, Vector3(3.3, 4.18, 0.05), Vector3(0.26, 0.12, 0.06), PAPER)
	for barrel: Vector3 in [
		Vector3(3.4, 0.0, 1.9), Vector3(3.9, 0.0, 1.1), Vector3(3.5, 0.0, -1.8)
	]:
		RiverProps.barrel(tool, barrel, WOOD)


## What a crate in the creek is tied to: a ball that floats, with a small lamp.
static func buoy(tool: SurfaceTool) -> void:
	var red: Color = MeshKit.glossy(Color("e0432f"), 0.5)
	MeshKit.blob(tool, Vector3(0.8, 0.12, 0.0), Vector3(0.4, 0.36, 0.4), red)
	MeshKit.prism(tool, Vector3(0.8, 0.08, 0.0), 0.42, 0.42, 0.12, 12, PAPER)
	MeshKit.prism(tool, Vector3(0.8, 0.4, 0.0), 0.05, 0.04, 0.8, 6, WOOD_DARK)
	MeshKit.prism(tool, Vector3(0.8, 1.15, 0.0), 0.11, 0.13, 0.24, 8, Color("8dffa0"))
	MeshKit.box(tool, Vector3(0.35, 0.1, 0.0), Vector3(0.7, 0.06, 0.06), PAPER)


## A pier: its head is the origin, at the water, and it runs back toward +X to the bank.
static func pier(tool: SurfaceTool, mark: int, snowy: bool) -> void:
	for plank: int in 13:
		var tint: Color = WOOD.darkened(0.14 * RiverScenery.hash_of(plank * 7 + mark))
		MeshKit.box(
			tool, Vector3(-0.8 + 0.5 * float(plank), 0.62, 0.0), Vector3(0.45, 0.14, 2.3), tint
		)
		if snowy:
			MeshKit.box(
				tool,
				Vector3(-0.8 + 0.5 * float(plank), 0.71, -0.7),
				Vector3(0.5, 0.08, 0.7),
				Color("eef6fc")
			)
	for x: float in [-0.7, 1.7, 4.1]:
		for z: float in [-1.05, 1.05]:
			MeshKit.prism(tool, Vector3(x, -2.4, z), 0.16, 0.14, 3.5, 8, WOOD_DARK)
	# The sign, as tall as a house and in the colours of its parcel.
	MeshKit.prism(tool, Vector3(1.7, 0.6, -0.9), 0.13, 0.1, 5.0, 8, WOOD_DARK)
	MarkKit.board(tool, Vector3(1.7, 5.0, -0.78), mark, 2.3)
	for step: int in 4:
		MeshKit.box(
			tool,
			Vector3(0.55 + 0.6 * float(step), 3.55, -0.78),
			Vector3(0.6, 0.36, 0.08),
			MarkKit.color_of(mark) if step % 2 == 0 else PAPER
		)
