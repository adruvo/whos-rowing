class_name VisitorProps
extends RefCounted
## What the visitors of the open river (VisitorDefs) float in, on or beside, built in code around
## the waterline: a bathtub, a piano, a phone box, a fridge.

const WOOD: Color = Color("a8743f")
const WHITE: Color = Color("f4f3ee")

## Where the puppet sits (m), and how big all of it is.
const SEATS: PackedVector3Array = [
	Vector3(0.0, -0.55, -0.5),
	Vector3(0.0, 0.02, 0.1),
	Vector3(0.0, 0.42, 0.85),
	Vector3(0.0, 0.16, 0.1),
	Vector3(0.0, 2.06, 0.0),
	Vector3(0.0, 0.16, 0.0),
	Vector3(0.0, -0.62, 0.0),
	Vector3(0.0, 0.0, 0.1),
	Vector3(0.95, 0.16, 0.0),
	Vector3(0.0, -0.1, -0.5),
	Vector3(0.0, 0.3, -0.85),
	Vector3(0.0, 0.3, 0.0),
	Vector3(0.0, 0.35, -0.12),
	Vector3(0.0, -0.1, 0.0),
]
const SIZES: PackedFloat32Array = [
	2.0, 1.75, 1.7, 1.75, 1.4, 1.75, 1.8, 2.0, 1.5, 1.8, 1.5, 1.7, 1.5, 2.9
]


static func build(tool: SurfaceTool, who: int) -> void:
	match who:
		VisitorDefs.Who.MOOSE:
			MeshKit.blob(tool, Vector3(0.0, 0.0, 0.35), Vector3(0.46, 0.34, 0.9), Color("7a5236"))
			MeshKit.blob(tool, Vector3(0.0, 0.2, 1.2), Vector3(0.1, 0.14, 0.12), Color("8d6344"))
		VisitorDefs.Who.ADMIRAL:
			_bath(tool)
		VisitorDefs.Who.PIANO:
			_piano(tool)
		VisitorDefs.Who.GRANNY:
			_lilo(tool)
		VisitorDefs.Who.PHONE:
			_phone(tool)
		VisitorDefs.Who.SHEEP:
			_planks(tool, 3, 1.5)
			MeshKit.blob(tool, Vector3(0.6, 0.2, 0.4), Vector3(0.2, 0.08, 0.2), Color("7cb04a"))
		VisitorDefs.Who.SHARK:
			_fin(tool)
		VisitorDefs.Who.BEAR:
			_swim_ring(tool, 0.72, 0.27, Color("e8543f"))
		VisitorDefs.Who.MACHINE:
			_planks(tool, 5, 1.6)
			_machine(tool)
		VisitorDefs.Who.TORTOISE:
			_shell(tool)
		VisitorDefs.Who.LIGHTHOUSE:
			_tower(tool)
		VisitorDefs.Who.DIVA:
			_stage(tool)
		VisitorDefs.Who.PENGUIN:
			_fridge(tool)
		VisitorDefs.Who.BIG_DUCK:
			_duck(tool)


static func _bath(tool: SurfaceTool) -> void:
	var enamel: Color = MeshKit.glossy(WHITE, 0.9)
	(
		CrewBody
		. lathe(
			tool,
			Vector3(0.0, -0.32, 0.0),
			[
				Vector2(0.0, 0.4),
				Vector2(0.08, 0.55),
				Vector2(0.5, 0.7),
				Vector2(0.76, 0.76),
				Vector2(0.82, 0.82),
				Vector2(0.86, 0.78),
				Vector2(0.8, 0.68),
				Vector2(0.5, 0.6),
				Vector2(0.48, 0.0),
			],
			[enamel],
			1.55,
			Basis.IDENTITY,
			26
		)
	)
	for lump: int in 14:
		var angle: float = TAU * float(lump) / 14.0
		var at: Vector3 = Vector3(cos(angle) * 0.46, 0.38, sin(angle) * 0.82)
		var big: float = 0.17 + 0.05 * float(lump % 3)
		MeshKit.blob(tool, at, Vector3(big, big * 0.8, big), Color("ffffff"), Basis(), 9, 7)
	var brass: Color = MeshKit.glossy(Color("e2b04a"), 0.9)
	MeshKit.prism(tool, Vector3(0.0, 0.45, 1.2), 0.04, 0.04, 0.36, 8, brass)
	MeshKit.box(tool, Vector3(0.0, 0.8, 1.08), Vector3(0.09, 0.08, 0.3), brass)
	MeshKit.prism(tool, Vector3(0.0, 0.8, 1.2), 0.02, 0.02, 0.9, 6, WOOD)
	MeshKit.box(tool, Vector3(0.24, 1.5, 1.2), Vector3(0.46, 0.3, 0.02), Color("23305a"))
	MeshKit.blob(tool, Vector3(0.24, 1.5, 1.2), Vector3(0.1, 0.08, 0.03), Color("ffc91f"))


static func _piano(tool: SurfaceTool) -> void:
	var black: Color = MeshKit.glossy(Color("23232c"), 0.95)
	MeshKit.box(tool, Vector3(0.0, 0.4, -0.35), Vector3(1.7, 0.42, 1.1), black)
	MeshKit.blob(tool, Vector3(0.25, 0.4, -0.95), Vector3(0.6, 0.2, 0.5), black)
	var lid: Basis = Basis(Vector3.BACK, 0.75)
	MeshKit.box(tool, Vector3(0.12, 1.12, -0.5), Vector3(1.6, 0.05, 1.3), black, lid)
	MeshKit.prism(tool, Vector3(0.55, 0.6, -0.5), 0.025, 0.025, 0.85, 6, WOOD)
	MeshKit.box(tool, Vector3(0.0, 0.5, 0.32), Vector3(1.6, 0.08, 0.3), black)
	for key: int in 14:
		var x: float = -0.65 + 0.1 * float(key)
		MeshKit.box(tool, Vector3(x, 0.56, 0.36), Vector3(0.088, 0.04, 0.24), WHITE)
		if key % 7 not in [2, 6]:
			MeshKit.box(tool, Vector3(x + 0.05, 0.6, 0.3), Vector3(0.05, 0.04, 0.14), black)
	MeshKit.prism(tool, Vector3(0.0, -0.1, 0.85), 0.05, 0.05, 0.45, 8, black)
	MeshKit.blob(tool, Vector3(0.0, 0.4, 0.85), Vector3(0.32, 0.07, 0.28), Color("c8372d"))
	var brass: Color = MeshKit.glossy(Color("e2b04a"), 0.9)
	MeshKit.prism(tool, Vector3(-0.6, 0.6, 0.05), 0.05, 0.03, 0.1, 8, brass)
	MeshKit.prism(tool, Vector3(-0.6, 0.7, 0.05), 0.035, 0.035, 0.22, 8, WHITE)
	MeshKit.blob(tool, Vector3(-0.6, 0.98, 0.05), Vector3(0.04, 0.08, 0.04), Color("ffb83c"))


static func _lilo(tool: SurfaceTool) -> void:
	for tube: int in 5:
		var at: Vector3 = Vector3(-0.56 + 0.28 * float(tube), 0.04, 0.1)
		var color: Color = Color("f08bb4") if tube % 2 == 0 else Color("fff0f5")
		MeshKit.blob(tool, at, Vector3(0.17, 0.15, 1.25), MeshKit.glossy(color, 0.6))
	MeshKit.blob(tool, Vector3(0.0, 0.18, 1.12), Vector3(0.68, 0.17, 0.24), Color("f08bb4"))
	MeshKit.blob(tool, Vector3(0.52, 0.32, -0.55), Vector3.ONE * 0.2, Color("4aa3a0"))
	MeshKit.blob(tool, Vector3(0.52, 0.32, -0.55), Vector3(0.21, 0.06, 0.21), Color("6cc4c0"))
	# Half of a scarf that is much too long.
	for part: int in 9:
		var y: float = 0.44 - 0.02 * float(part)
		var stripe: Color = Color("4aa3a0") if part % 2 == 0 else Color("fff6e0")
		MeshKit.box(
			tool, Vector3(0.0, y, -0.4 - 0.13 * float(part)), Vector3(0.3, 0.04, 0.14), stripe
		)


static func _phone(tool: SurfaceTool) -> void:
	var red: Color = MeshKit.glossy(Color("c9282d"), 0.7)
	MeshKit.box(tool, Vector3(0.0, -0.1, 0.0), Vector3(1.12, 0.3, 1.12), red.darkened(0.2))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector3 = Vector3(corner.x * 0.46, 0.95, corner.y * 0.46)
		MeshKit.box(tool, at, Vector3(0.12, 1.9, 0.12), red)
	for bar: int in 4:
		for side: float in [-1.0, 1.0]:
			var y: float = 0.4 + 0.36 * float(bar)
			MeshKit.box(tool, Vector3(0.0, y, side * 0.47), Vector3(0.86, 0.04, 0.04), red)
			MeshKit.box(tool, Vector3(side * 0.47, y, 0.0), Vector3(0.04, 0.04, 0.86), red)
	MeshKit.box(tool, Vector3(0.0, 1.88, 0.0), Vector3(1.14, 0.24, 1.14), red)
	MeshKit.box(tool, Vector3(0.0, 1.88, -0.58), Vector3(0.8, 0.13, 0.02), WHITE)
	MeshKit.blob(tool, Vector3(0.0, 2.0, 0.0), Vector3(0.52, 0.12, 0.52), red)
	MeshKit.box(tool, Vector3(0.0, 1.0, 0.2), Vector3(0.36, 0.56, 0.16), Color("2b2f38"))
	MeshKit.blob(tool, Vector3(0.0, 1.05, 0.08), Vector3(0.1, 0.1, 0.03), WHITE)


## The part that is taken off: it rings until somebody does.
static func receiver(tool: SurfaceTool) -> void:
	var black: Color = MeshKit.glossy(Color("23232c"), 0.8)
	MeshKit.box(tool, Vector3.ZERO, Vector3(0.44, 0.08, 0.09), black)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(side * 0.21, -0.07, 0.0), Vector3(0.09, 0.08, 0.09), black)


static func _planks(tool: SurfaceTool, count: int, long: float) -> void:
	for plank: int in count:
		var x: float = (float(plank) - float(count - 1) * 0.5) * 0.42
		var tint: Color = WOOD.lightened(0.07 * float(plank % 3))
		var end: float = long + 0.14 * float((plank * 5) % 3)
		MeshKit.box(tool, Vector3(x, 0.04, 0.0), Vector3(0.4, 0.2, end), tint)
	for side: float in [-1.0, 1.0]:
		var wide: float = 0.42 * float(count)
		MeshKit.box(
			tool, Vector3(0.0, 0.15, side * long * 0.32), Vector3(wide, 0.05, 0.08), Color("e3b76a")
		)


## Cardboard, a strap, and the drawing of a gill.
static func _fin(tool: SurfaceTool) -> void:
	var grey: Color = Color("6d7a8a")
	for step: int in 7:
		var part: float = float(step) / 6.0
		var at: Vector3 = Vector3(0.0, 0.62 * part, 0.12 + 0.3 * part * part)
		MeshKit.box(tool, at, Vector3(0.09, 0.14, lerpf(0.78, 0.12, part)), grey)
	MeshKit.box(tool, Vector3(0.05, 0.2, 0.1), Vector3(0.02, 0.06, 0.4), Color("e3b76a"))


static func _swim_ring(tool: SurfaceTool, out: float, thick: float, color: Color) -> void:
	for part: int in 22:
		var angle: float = TAU * float(part) / 22.0
		var tint: Color = color if part % 6 < 3 else WHITE
		var at: Vector3 = Vector3(cos(angle) * out, 0.06, sin(angle) * out)
		MeshKit.blob(
			tool,
			at,
			Vector3(thick, thick * 0.9, thick * 0.75),
			MeshKit.glossy(tint, 0.6),
			Basis(Vector3.UP, -angle),
			10,
			8
		)


static func _machine(tool: SurfaceTool) -> void:
	var body: Color = MeshKit.glossy(Color("2f7fc1"), 0.6)
	MeshKit.box(tool, Vector3(-0.3, 1.1, 0.0), Vector3(1.15, 2.0, 0.85), body)
	MeshKit.box(tool, Vector3(-0.42, 1.28, -0.43), Vector3(0.78, 1.3, 0.04), Color("1c2430"))
	for shelf: int in 4:
		var y: float = 0.78 + 0.31 * float(shelf)
		MeshKit.box(tool, Vector3(-0.42, y - 0.09, -0.46), Vector3(0.74, 0.03, 0.05), WHITE)
		for can: int in 4:
			var x: float = -0.7 + 0.185 * float(can)
			var tint: Color = Color.from_hsv(fmod(0.13 * float(shelf * 3 + can), 1.0), 0.6, 0.95)
			MeshKit.prism(tool, Vector3(x, y - 0.07, -0.48), 0.055, 0.055, 0.18, 8, tint)
	MeshKit.box(tool, Vector3(-0.42, 0.42, -0.44), Vector3(0.74, 0.24, 0.05), Color("10151d"))
	MeshKit.box(tool, Vector3(0.13, 1.3, -0.44), Vector3(0.16, 0.34, 0.05), WHITE)
	MeshKit.box(tool, Vector3(-0.3, 1.98, -0.44), Vector3(1.0, 0.16, 0.04), Color("ffd23c"))


static func _shell(tool: SurfaceTool) -> void:
	var green: Color = MeshKit.glossy(Color("4d7a3c"), 0.4)
	MeshKit.blob(tool, Vector3(0.0, 0.1, 0.25), Vector3(0.74, 0.55, 0.85), green)
	for ring: int in 2:
		for plate: int in 6 if ring == 0 else 1:
			var angle: float = TAU * float(plate) / 6.0
			var out: float = 0.47 if ring == 0 else 0.0
			var at: Vector3 = Vector3(cos(angle) * out, 0.5 + 0.13 * float(ring), 0.25)
			at.z += sin(angle) * out * 1.15
			MeshKit.blob(tool, at, Vector3(0.21, 0.08, 0.22), Color("8fbf5a"), Basis(), 7, 6)
	# A racing number and a flag.
	MeshKit.blob(tool, Vector3(0.0, 0.68, 0.25), Vector3(0.24, 0.05, 0.24), WHITE)
	MeshKit.box(tool, Vector3(0.0, 0.73, 0.25), Vector3(0.06, 0.03, 0.26), Color("23232c"))
	MeshKit.prism(tool, Vector3(0.3, 0.45, 0.85), 0.025, 0.02, 1.15, 6, WOOD)
	for square: int in 12:
		var at: Vector3 = Vector3(
			0.4 + 0.15 * float(square % 4), 1.5 - 0.13 * float(square / 4), 0.85
		)
		var tint: Color = WHITE if (square % 4 + square / 4) % 2 == 0 else Color("23232c")
		MeshKit.box(tool, at, Vector3(0.15, 0.13, 0.02), tint)
	for corner: Vector2 in [Vector2(-1, -0.4), Vector2(1, -0.4), Vector2(-1, 1), Vector2(1, 1)]:
		var foot: Vector3 = Vector3(corner.x * 0.68, -0.05, 0.25 + corner.y * 0.6)
		MeshKit.blob(tool, foot, Vector3(0.24, 0.1, 0.16), Color("8fc06d"))


static func _tower(tool: SurfaceTool) -> void:
	for lump: int in 7:
		var angle: float = TAU * float(lump) / 7.0
		var at: Vector3 = Vector3(cos(angle) * 0.62, 0.0, sin(angle) * 0.75 - 0.15)
		MeshKit.blob(tool, at, Vector3(0.42, 0.3, 0.42), Color("7f8791"), Basis(), 8, 6)
	MeshKit.blob(tool, Vector3(0.0, 0.1, -0.2), Vector3(0.75, 0.3, 0.9), Color("8d959f"))
	for stripe: int in 5:
		var low: float = 0.46 - 0.045 * float(stripe)
		var tint: Color = Color("d23b36") if stripe % 2 == 0 else WHITE
		MeshKit.prism(
			tool, Vector3(0.0, 0.25 + 0.36 * float(stripe), 0.1), low, low - 0.045, 0.37, 18, tint
		)
	MeshKit.prism(tool, Vector3(0.0, 2.05, 0.1), 0.36, 0.36, 0.07, 16, Color("3b4250"))
	for post: int in 6:
		var angle: float = TAU * float(post) / 6.0
		var at: Vector3 = Vector3(cos(angle) * 0.23, 2.1, 0.1 + sin(angle) * 0.23)
		MeshKit.prism(tool, at, 0.02, 0.02, 0.36, 5, Color("3b4250"))
	MeshKit.prism(tool, Vector3(0.0, 2.46, 0.1), 0.34, 0.03, 0.28, 16, Color("d23b36"))
	# The switch, as big as it can be.
	MeshKit.box(tool, Vector3(0.0, 0.95, -0.35), Vector3(0.26, 0.36, 0.06), WHITE)
	MeshKit.box(tool, Vector3(0.0, 0.9, -0.4), Vector3(0.1, 0.16, 0.08), Color("23232c"))


static func _stage(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3(0.0, -0.25, 0.0), 1.05, 1.0, 0.5, 24, Color("7a2a4a"))
	MeshKit.prism(tool, Vector3(0.0, 0.25, 0.0), 1.02, 1.02, 0.06, 24, WOOD)
	for lamp: int in 9:
		var angle: float = PI + PI * float(lamp) / 8.0
		var at: Vector3 = Vector3(cos(angle) * 0.98, 0.36, sin(angle) * 0.98)
		MeshKit.blob(tool, at, Vector3.ONE * 0.085, MeshKit.glossy(Color("ffe08a"), 0.9))
	# The gown, in three layers.
	for layer: int in 3:
		(
			CrewBody
			. lathe(
				tool,
				Vector3(0.0, 0.3 + 0.17 * float(layer), 0.0),
				[
					Vector2(0.0, 0.84 - 0.16 * float(layer)),
					Vector2(0.05, 0.86 - 0.16 * float(layer)),
					Vector2(0.26, 0.5 - 0.08 * float(layer)),
				],
				[Color("d8437a").lightened(0.12 * float(layer))],
				1.0,
				Basis.IDENTITY,
				22
			)
		)
	for side: float in [-1.0, 1.0]:
		for fold: int in 4:
			var at: Vector3 = Vector3(side * (0.75 + 0.12 * float(fold)), 1.3, 0.62)
			MeshKit.blob(tool, at, Vector3(0.11, 1.1, 0.12), Color("a3203c"), Basis(), 8, 7)
	MeshKit.blob(tool, Vector3(0.0, 2.35, 0.62), Vector3(1.25, 0.2, 0.2), Color("c02c4c"))


static func _fridge(tool: SurfaceTool) -> void:
	var white: Color = MeshKit.glossy(Color("eef3f4"), 0.7)
	MeshKit.box(tool, Vector3(0.0, 1.0, 0.42), Vector3(1.15, 2.1, 0.12), white)
	MeshKit.box(tool, Vector3(0.0, 0.1, 0.05), Vector3(1.15, 0.4, 0.85), white)
	MeshKit.box(tool, Vector3(0.0, 2.0, 0.05), Vector3(1.15, 0.14, 0.85), white)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(tool, Vector3(side * 0.53, 1.0, 0.05), Vector3(0.1, 2.0, 0.85), white)
	MeshKit.box(tool, Vector3(0.0, 1.52, 0.1), Vector3(0.96, 0.04, 0.6), Color("bfe6f0"))
	MeshKit.blob(tool, Vector3(-0.28, 1.66, 0.0), Vector3(0.13, 0.11, 0.13), Color("7cb04a"))
	MeshKit.box(tool, Vector3(0.18, 1.66, 0.0), Vector3(0.2, 0.22, 0.2), Color("f2c033"))
	for drop: int in 5:
		var at: Vector3 = Vector3(-0.42 + 0.21 * float(drop), 0.16, -0.4)
		MeshKit.blob(tool, at, Vector3(0.05, 0.14, 0.05), Color("d6f2fa"), Basis(), 7, 6)


## Hangs on its left side.
static func door(tool: SurfaceTool) -> void:
	var white: Color = MeshKit.glossy(Color("f8fbfb"), 0.7)
	MeshKit.box(tool, Vector3(0.57, 1.0, 0.0), Vector3(1.15, 2.1, 0.12), white)
	MeshKit.box(tool, Vector3(1.0, 1.15, -0.1), Vector3(0.06, 0.6, 0.06), Color("8d97a3"))
	MeshKit.box(tool, Vector3(0.45, 1.5, -0.07), Vector3(0.24, 0.3, 0.02), Color("ffd23c"))
	MeshKit.blob(tool, Vector3(0.45, 1.67, -0.09), Vector3.ONE * 0.05, Color("c8372d"))


static func _duck(tool: SurfaceTool) -> void:
	var rubber: Color = MeshKit.glossy(Color("ffc91f"), 0.8)
	MeshKit.blob(tool, Vector3(0.0, 0.12, 0.12), Vector3(0.6, 0.4, 0.78), rubber)
	MeshKit.blob(tool, Vector3(0.0, 0.42, 0.8), Vector3(0.22, 0.2, 0.2), rubber)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(side * 0.56, 0.24, 0.2), Vector3(0.12, 0.2, 0.36), rubber)
