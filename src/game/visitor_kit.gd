class_name VisitorKit
extends RefCounted
## The visitors of the open river (VisitorDefs) as puppets: one table of builds, and what each of
## them wears on the head. What they sit in is in VisitorProps.

enum Ears { NONE, ROUND, LONG, SIDE }

const FEATHERS: PackedColorArray = [Color("7fd0e8"), Color("fff6e0"), Color("f2c033")]
const INK: Color = Color("2b3a63")
const RADII: Vector3 = Vector3(0.36, 0.34, 0.34)
## Three per visitor: fur or coat, face, hair. One flat list, for nested packed constants come out
## empty.
const COLORS: PackedColorArray = [
	Color("7a5236"),
	Color("8d6344"),
	Color("5a3a24"),
	Color("f4f1ea"),
	Color("f0b394"),
	Color("e8e4da"),
	Color("63a83f"),
	Color("74bd4a"),
	Color("3f7a2b"),
	Color("a774b8"),
	Color("f3c3a6"),
	Color("d9d6de"),
	Color("f3f3ee"),
	Color("ffffff"),
	Color("8d97a3"),
	Color("f3ead8"),
	Color("4a4148"),
	Color("fff8ea"),
	Color("ffc91f"),
	Color("ffd23c"),
	Color("d99a12"),
	Color("8a5b36"),
	Color("9c6b43"),
	Color("5d3b22"),
	Color("7d8590"),
	Color("a4abb3"),
	Color("3a3f49"),
	Color("5f9a4c"),
	Color("8fc06d"),
	Color("3f6b33"),
	Color("2f4a73"),
	Color("e9a888"),
	Color("ece7db"),
	Color("d8437a"),
	Color("f2bfa3"),
	Color("c8521f"),
	Color("2b3140"),
	Color("f8f8f4"),
	Color("2b3140"),
	Color("ffc91f"),
	Color("ffd23c"),
	Color("d99a12"),
]
## Height of the head, width of the trunk, length of the muzzle, and the ears.
const BUILDS: PackedVector4Array = [
	Vector4(1.0, 1.5, 0.24, Ears.SIDE),
	Vector4(0.95, 1.0, 0.0, Ears.NONE),
	Vector4(0.62, 1.05, 0.0, Ears.NONE),
	Vector4(0.86, 1.05, 0.0, Ears.NONE),
	Vector4(0.6, 0.8, 0.0, Ears.NONE),
	Vector4(0.82, 1.35, 0.12, Ears.SIDE),
	Vector4(0.62, 1.1, 0.0, Ears.NONE),
	Vector4(0.95, 1.45, 0.15, Ears.ROUND),
	Vector4(0.72, 0.9, 0.12, Ears.ROUND),
	Vector4(0.7, 0.8, 0.06, Ears.NONE),
	Vector4(0.95, 0.95, 0.0, Ears.NONE),
	Vector4(1.12, 1.35, 0.0, Ears.NONE),
	Vector4(0.8, 1.0, 0.0, Ears.NONE),
	Vector4(0.74, 1.35, 0.0, Ears.NONE),
]
const BEAKS: PackedByteArray = [
	VisitorDefs.Who.PHONE,
	VisitorDefs.Who.SHARK,
	VisitorDefs.Who.PENGUIN,
	VisitorDefs.Who.BIG_DUCK,
]


static func puppet(who: int) -> Puppet:
	var one: Puppet = Puppet.new()
	var build: Vector4 = BUILDS[who]
	var colors: PackedColorArray = COLORS.slice(who * 3, who * 3 + 3)
	one.setup(
		"visitor%d" % who,
		_trunk.bind(who),
		_skull.bind(who),
		Vector3(0.0, build.x, -0.04),
		RADII,
		colors[1],
		colors[2],
		who in BEAKS
	)
	for side: float in [-1.0, 1.0]:
		var shoulder: Vector3 = Vector3(0.28 * build.y, build.x - 0.36, -0.03)
		one.add_arm(
			side, shoulder, Vector2(0.26, 0.25), 0.085, [colors[0].darkened(0.08), colors[1]]
		)
	one.wear(one.head, "visitor hat %d" % who, _hat.bind(who))
	return one


static func _trunk(tool: SurfaceTool, who: int) -> void:
	var build: Vector4 = BUILDS[who]
	var coat: Color = MeshKit.glossy(COLORS[who * 3], 0.15)
	var top: float = build.x - 0.2
	(
		CrewBody
		. lathe(
			tool,
			Vector3.ZERO,
			[
				Vector2(-0.04, 0.2 * build.y),
				Vector2(0.05, 0.34 * build.y),
				Vector2(top * 0.4, 0.35 * build.y),
				Vector2(top * 0.8, 0.27 * build.y),
				Vector2(top, 0.15),
			],
			[coat],
			0.88,
			Basis.IDENTITY,
			20
		)
	)
	match who:
		VisitorDefs.Who.PENGUIN:
			_belly(tool, build, Color("f8f8f4"))
		VisitorDefs.Who.BEAR:
			_belly(tool, build, Color("c99a6a"))
		VisitorDefs.Who.PIANO:
			_belly(tool, build, Color("d9e8a4"))
		VisitorDefs.Who.SHEEP:
			_wool(tool, build)
		VisitorDefs.Who.ADMIRAL:
			_medals(tool, build)
		VisitorDefs.Who.SHARK, VisitorDefs.Who.BIG_DUCK:
			MeshKit.blob(tool, Vector3(0.0, 0.32, 0.36 * build.y), Vector3(0.14, 0.12, 0.2), coat)


static func _belly(tool: SurfaceTool, build: Vector4, color: Color) -> void:
	var at: Vector3 = Vector3(0.0, build.x * 0.36, -0.1 * build.y)
	MeshKit.blob(tool, at, Vector3(0.24 * build.y, build.x * 0.34, 0.24 * build.y), color)


static func _wool(tool: SurfaceTool, build: Vector4) -> void:
	for ring: int in 3:
		for lump: int in 9:
			var angle: float = TAU * (float(lump) + 0.5 * float(ring % 2)) / 9.0
			var out: float = (0.36 - 0.05 * float(ring)) * build.y
			var at: Vector3 = Vector3(cos(angle) * out, 0.12 + 0.2 * float(ring), sin(angle) * out)
			MeshKit.blob(tool, at, Vector3.ONE * 0.15, COLORS[15], Basis(), 9, 7)


static func _medals(tool: SurfaceTool, build: Vector4) -> void:
	var gold: Color = MeshKit.glossy(Color("f2c033"), 0.9)
	for index: int in 5:
		var at: Vector3 = Vector3(-0.17 + 0.085 * float(index), build.x * 0.52, -0.27)
		MeshKit.box(tool, at, Vector3(0.05, 0.1, 0.03), Color("c8372d") if index % 2 else INK)
		MeshKit.blob(tool, at - Vector3(0.0, 0.08, 0.02), Vector3.ONE * 0.036, gold, Basis(), 8, 6)


static func _skull(tool: SurfaceTool, who: int) -> void:
	var skin: Color = COLORS[who * 3 + 1]
	MeshKit.blob(tool, Vector3.ZERO, RADII, skin, Basis(), 22, 15)
	var build: Vector4 = BUILDS[who]
	if build.z > 0.0:
		var nose: Vector3 = Vector3(0.0, -0.1, -0.29 - build.z * 0.5)
		MeshKit.blob(tool, nose, Vector3(0.15, 0.1, 0.08 + build.z * 0.5), skin.lightened(0.18))
		var tip: Vector3 = nose + Vector3(0.0, 0.05, -0.07 - build.z * 0.45)
		MeshKit.blob(tool, tip, Vector3(0.06, 0.045, 0.04), Color("2a2233"), Basis(), 9, 7)
	elif who not in BEAKS and who != VisitorDefs.Who.PIANO:
		MeshKit.blob(tool, Vector3(0.0, -0.02, -0.36), Vector3(0.06, 0.055, 0.07), Color("e07f63"))
	for side: float in [-1.0, 1.0]:
		match roundi(build.w):
			Ears.ROUND:
				var at: Vector3 = Vector3(side * 0.27, 0.27, 0.04)
				MeshKit.blob(tool, at, Vector3(0.12, 0.12, 0.06), COLORS[who * 3])
				MeshKit.blob(tool, at + Vector3(0.0, 0.0, -0.04), Vector3(0.07, 0.07, 0.04), skin)
			Ears.SIDE:
				MeshKit.blob(
					tool,
					Vector3(side * 0.42, 0.1, 0.05),
					Vector3(0.16, 0.06, 0.08),
					COLORS[who * 3 + 1].darkened(0.1),
					Basis(Vector3.BACK, side * -0.35)
				)


## What sits on the head: it says from far away who that is.
static func _hat(tool: SurfaceTool, who: int) -> void:
	match who:
		VisitorDefs.Who.MOOSE:
			_antlers(tool)
		VisitorDefs.Who.ADMIRAL:
			_bicorne(tool)
		VisitorDefs.Who.PIANO:
			_top_hat(tool, Color("2a2a33"), Color("c8372d"))
		VisitorDefs.Who.GRANNY:
			_bun(tool)
		VisitorDefs.Who.PHONE:
			MeshKit.box(tool, Vector3(0.0, 0.33, -0.02), Vector3(0.36, 0.06, 0.36), INK)
			MeshKit.box(
				tool, Vector3(0.0, 0.32, -0.24), Vector3(0.3, 0.03, 0.14), INK.darkened(0.3)
			)
		VisitorDefs.Who.SHEEP:
			for lump: int in 7:
				var angle: float = TAU * float(lump) / 7.0
				var at: Vector3 = Vector3(cos(angle) * 0.17, 0.3, sin(angle) * 0.15 + 0.03)
				MeshKit.blob(tool, at, Vector3.ONE * 0.13, COLORS[who * 3 + 2], Basis(), 9, 7)
			MeshKit.blob(tool, Vector3(0.0, 0.4, 0.02), Vector3.ONE * 0.14, COLORS[who * 3 + 2])
		VisitorDefs.Who.BEAR:
			_night_cap(tool)
		VisitorDefs.Who.MACHINE:
			MeshKit.blob(
				tool, Vector3(0.0, 0.05, -0.27), Vector3(0.3, 0.09, 0.1), COLORS[who * 3 + 2]
			)
		VisitorDefs.Who.TORTOISE:
			_goggles(tool)
		VisitorDefs.Who.LIGHTHOUSE:
			_beard(tool)
		VisitorDefs.Who.DIVA:
			_plumes(tool)
		VisitorDefs.Who.PENGUIN:
			MeshKit.blob(tool, Vector3(0.0, 0.1, 0.07), Vector3(0.38, 0.34, 0.34), COLORS[who * 3])
			_scarf(tool)
		VisitorDefs.Who.BIG_DUCK:
			_crown(tool)


static func _antlers(tool: SurfaceTool) -> void:
	var horn: Color = Color("d9b98a")
	for side: float in [-1.0, 1.0]:
		var out: Basis = Basis(Vector3.BACK, side * -1.0)
		MeshKit.prism_along(
			tool, Vector3(side * 0.16, 0.24, 0.05), out, Vector2(0.05, 0.045), 0.36, horn
		)
		MeshKit.blob(tool, Vector3(side * 0.62, 0.5, 0.05), Vector3(0.24, 0.05, 0.17), horn)
		for tine: int in 4:
			var at: Vector3 = Vector3(side * (0.46 + 0.11 * float(tine)), 0.5, 0.0)
			var lean: Basis = Basis(Vector3.BACK, side * -0.12 * float(tine))
			MeshKit.prism_along(tool, at, lean, Vector2(0.045, 0.015), 0.27, horn)
	# Somebody nests there.
	MeshKit.blob(tool, Vector3(0.6, 0.62, 0.05), Vector3(0.17, 0.06, 0.15), Color("8a6a3c"))
	MeshKit.blob(tool, Vector3(0.6, 0.74, 0.05), Vector3(0.1, 0.1, 0.12), Color("4aa3d8"))
	MeshKit.blob(tool, Vector3(0.6, 0.87, -0.02), Vector3.ONE * 0.075, Color("5cb4e6"))
	MeshKit.blob(tool, Vector3(0.6, 0.86, -0.1), Vector3(0.025, 0.02, 0.05), Color("ff8a2b"))


static func _bicorne(tool: SurfaceTool) -> void:
	var felt: Color = Color("23305a")
	MeshKit.blob(tool, Vector3(0.0, 0.33, 0.02), Vector3(0.52, 0.2, 0.13), felt)
	MeshKit.blob(tool, Vector3(0.0, 0.44, 0.02), Vector3(0.3, 0.17, 0.11), felt)
	var gold: Color = MeshKit.glossy(Color("f2c033"), 0.9)
	for step: int in 9:
		var x: float = -0.44 + 0.11 * float(step)
		var y: float = 0.36 + 0.17 * cos(x * 3.2)
		MeshKit.blob(tool, Vector3(x, y, -0.09), Vector3(0.06, 0.03, 0.03), gold, Basis(), 8, 6)
	MeshKit.blob(tool, Vector3(0.2, 0.42, -0.11), Vector3.ONE * 0.065, Color("c8372d"))
	# And the whiskers of a sailor.
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(side * 0.1, -0.12, -0.36), Vector3(0.12, 0.04, 0.05), COLORS[5])


static func _top_hat(tool: SurfaceTool, felt: Color, band: Color) -> void:
	(
		CrewBody
		. lathe(
			tool,
			Vector3(0.0, 0.27, 0.0),
			[
				Vector2(0.0, 0.36),
				Vector2(0.03, 0.36),
				Vector2(0.04, 0.22),
				Vector2(0.12, 0.22),
				Vector2(0.36, 0.25),
				Vector2(0.37, 0.0),
			],
			[felt, felt, band, felt],
			1.0,
			Basis(Vector3.BACK, 0.14),
			20
		)
	)


static func _bun(tool: SurfaceTool) -> void:
	var hair: Color = COLORS[11]
	MeshKit.blob(tool, Vector3(0.0, 0.12, 0.08), Vector3(0.38, 0.32, 0.33), hair)
	MeshKit.blob(tool, Vector3(0.0, 0.46, 0.08), Vector3(0.17, 0.15, 0.17), hair)
	for side: float in [-1.0, 1.0]:
		var rod: Basis = Basis(Vector3.BACK, side * 1.0)
		MeshKit.prism_along(
			tool, Vector3(side * -0.2, 0.36, 0.08), rod, Vector2(0.015, 0.012), 0.5, Color("c8372d")
		)
		_ring(tool, Vector3(side * 0.14, 0.02, -0.37), 0.1, Color("6b4a8a"))


## Glasses and goggles: a ring that looks at us.
static func _ring(tool: SurfaceTool, at: Vector3, size: float, color: Color) -> void:
	for part: int in 12:
		var angle: float = TAU * float(part) / 12.0
		var spot: Vector3 = at + Vector3(cos(angle), sin(angle), 0.0) * size
		MeshKit.blob(tool, spot, Vector3.ONE * 0.022, color, Basis(), 6, 5)


static func _night_cap(tool: SurfaceTool) -> void:
	for step: int in 6:
		var part: float = float(step) / 5.0
		var at: Vector3 = Vector3(0.36 * part, 0.32 + 0.2 * sin(part * 2.6), 0.05)
		var color: Color = Color("4f78c4") if step % 2 == 0 else Color("f4f1ea")
		MeshKit.blob(tool, at, Vector3.ONE * lerpf(0.27, 0.07, part), color, Basis(), 12, 8)
	MeshKit.blob(tool, Vector3(0.42, 0.36, 0.05), Vector3.ONE * 0.09, Color("f4f1ea"))


static func _goggles(tool: SurfaceTool) -> void:
	for side: float in [-1.0, 1.0]:
		_ring(tool, Vector3(side * 0.14, 0.26, -0.27), 0.095, Color("3b4250"))
		MeshKit.blob(
			tool, Vector3(side * 0.14, 0.26, -0.26), Vector3(0.08, 0.08, 0.02), Color("9fe0f2")
		)
	CrewBody.lathe(
		tool,
		Vector3(0.0, 0.2, 0.0),
		[Vector2(0.0, 0.35), Vector2(0.01, 0.36), Vector2(0.08, 0.32), Vector2(0.09, 0.3)],
		[Color("c8372d")]
	)


static func _beard(tool: SurfaceTool) -> void:
	for tuft: int in 9:
		var turn: float = PI + PI * (float(tuft) + 0.5) / 9.0
		MeshKit.blob(
			tool,
			Vector3(cos(turn) * 0.27, -0.14 + sin(turn) * 0.2, -0.2 + 0.05 * absf(cos(turn))),
			Vector3(0.11, 0.14, 0.1),
			COLORS[32],
			Basis(),
			9,
			7
		)
	MeshKit.blob(tool, Vector3(0.0, 0.25, 0.02), Vector3(0.37, 0.2, 0.35), Color("c8372d"))
	MeshKit.blob(tool, Vector3(0.0, 0.46, 0.02), Vector3.ONE * 0.08, Color("f4f1ea"))


static func _plumes(tool: SurfaceTool) -> void:
	var hair: Color = COLORS[35]
	MeshKit.blob(tool, Vector3(0.0, 0.14, 0.09), Vector3(0.42, 0.34, 0.33), hair)
	for side: float in [-1.0, 1.0]:
		for curl: int in 3:
			var at: Vector3 = Vector3(side * 0.38, 0.02 - 0.15 * float(curl), 0.04)
			MeshKit.blob(tool, at, Vector3.ONE * (0.12 - 0.015 * float(curl)), hair)
	for plume: int in 3:
		var lean: float = -0.4 + 0.4 * float(plume)
		var up: Basis = Basis(Vector3.BACK, lean)
		MeshKit.blob(
			tool,
			Vector3(0.0, 0.34, 0.1) + up * Vector3(0.0, 0.32, 0.0),
			Vector3(0.09, 0.34, 0.05),
			FEATHERS[plume],
			up
		)


static func _scarf(tool: SurfaceTool) -> void:
	for part: int in 14:
		var angle: float = TAU * float(part) / 14.0
		var color: Color = Color("c8372d") if part % 4 < 2 else Color("f4f1ea")
		var at: Vector3 = Vector3(cos(angle) * 0.27, -0.33, sin(angle) * 0.25)
		MeshKit.blob(tool, at, Vector3(0.09, 0.07, 0.09), color, Basis(), 8, 6)
	MeshKit.box(tool, Vector3(0.14, -0.5, -0.27), Vector3(0.12, 0.28, 0.05), Color("c8372d"))


static func _crown(tool: SurfaceTool) -> void:
	var gold: Color = MeshKit.glossy(Color("f2c033"), 0.9)
	CrewBody.lathe(
		tool,
		Vector3(0.0, 0.28, 0.0),
		[Vector2(0.0, 0.2), Vector2(0.0, 0.23), Vector2(0.12, 0.24), Vector2(0.12, 0.2)],
		[gold]
	)
	for spike: int in 7:
		var angle: float = TAU * float(spike) / 7.0
		var at: Vector3 = Vector3(cos(angle) * 0.22, 0.38, sin(angle) * 0.22)
		MeshKit.prism(tool, at, 0.055, 0.01, 0.13, 6, gold)
		MeshKit.blob(tool, at + Vector3(0.0, 0.14, 0.0), Vector3.ONE * 0.03, Color("c8372d"))
