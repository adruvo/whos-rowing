class_name Landmarks
extends RefCounted
## One big thing per leg that a crew can name: "the windmill", "the giant duck". Built into
## a vertex colored mesh around the origin, about 8 to 14 m tall, facing the river along +X.

## One per leg, "" where the wonder of the leg (LegWonder) is all there is to see.
const LIST: Dictionary[String, String] = {
	"mellow": "windmill duck chapel castle",
	"murmur": "wreck stilts totem lighthouse",
	"gravel": "mine - - -",
	"thunder": "- - - -",
	"floes": "snowman - arch lighthouse",
	"whirls": "pumpkin - castle -",
}
const STONE: Color = Color("a89f92")
const WOOD: Color = Color("8a5a34")
const LIGHT: Color = Color("ffe0a0")

## Parts that turn: mesh, place and speed (rad/s).
var turning: Array[Dictionary] = []
## A head that can look around: mesh and where the neck is. null for most.
var head: ArrayMesh
var neck: Vector3 = Vector3.ZERO

var _tool: SurfaceTool = MeshKit.begin()


static func pick(river: River) -> String:
	var id: String = RiverDefs.IDS[clampi(river.river_index, 0, RiverDefs.IDS.size() - 1)]
	var list: PackedStringArray = LIST[id].split(" ")
	var name_of: String = list[posmod(river.leg_index, list.size())]
	return "" if name_of == "-" else name_of


func build(id: String, snowy: bool) -> ArrayMesh:
	match id:
		"windmill":
			_windmill()
		"duck":
			_duck()
		"chapel":
			_chapel(snowy)
		"castle":
			_castle()
		"wreck":
			_wreck()
		"stilts":
			_stilts()
		"totem":
			_totem()
		"lighthouse":
			_lighthouse()
		"mine":
			_mine()
		"arch":
			_arch(snowy)
		"snowman":
			_snowman()
		"pumpkin":
			_pumpkin()
	return MeshKit.commit(_tool)


func _windmill() -> void:
	MeshKit.prism(_tool, Vector3(0.0, -1.0, 0.0), 3.0, 2.8, 2.2, 16, STONE)
	for ring: int in 6:
		var part: float = float(ring) / 6.0
		var tint: Color = Color("f1e6cf") if ring % 2 == 0 else Color("e7d8ba")
		MeshKit.prism(
			_tool,
			Vector3(0.0, 1.2 + 1.2 * float(ring), 0.0),
			lerpf(2.6, 1.7, part),
			lerpf(2.6, 1.7, part + 0.166),
			1.2,
			16,
			tint
		)
	MeshKit.prism(_tool, Vector3(0.0, 2.9, 0.0), 2.75, 2.75, 0.16, 16, WOOD)
	for rail: int in 14:
		var turn: float = TAU * float(rail) / 14.0
		MeshKit.prism(
			_tool, Vector3(cos(turn) * 2.7, 3.0, sin(turn) * 2.7), 0.05, 0.05, 0.7, 5, WOOD
		)
	MeshKit.prism(_tool, Vector3(0.0, 8.4, 0.0), 2.0, 0.15, 2.2, 16, Color("b8432e"))
	MeshKit.box(_tool, Vector3(2.75, 0.9, 0.0), Vector3(0.3, 2.2, 1.3), Color("5a3a22"))
	for level: float in [4.4, 6.6]:
		MeshKit.box(
			_tool, Vector3(2.0 - 0.1 * level * 0.5, level, 0.7), Vector3(0.5, 0.9, 0.7), LIGHT
		)
	MeshKit.prism_along(
		_tool, Vector3(1.0, 8.6, 0.0), Basis(Vector3.BACK, -PI * 0.5), Vector2(0.25, 0.2), 1.9, WOOD
	)
	var sails: SurfaceTool = MeshKit.begin()
	for sail: int in 4:
		var turn: Basis = Basis(Vector3.RIGHT, TAU * float(sail) / 4.0 + 0.4)
		MeshKit.box(sails, turn * Vector3(0.0, 2.9, 0.0), Vector3(0.14, 5.8, 0.2), WOOD, turn)
		for slat: int in 7:
			MeshKit.box(
				sails,
				turn * Vector3(0.0, 1.5 + 0.65 * float(slat), 0.62),
				Vector3(0.07, 0.58, 1.15),
				Color("fbf3e0") if slat % 2 == 0 else Color("e4694f"),
				turn * Basis(Vector3.UP, 0.25)
			)
	turning.append({"mesh": MeshKit.commit(sails), "at": Vector3(2.8, 8.6, 0.0), "speed": 0.5})


## The town's pride: a rubber duck as big as a house, on a plinth.
func _duck() -> void:
	var yellow: Color = MeshKit.glossy(Color("ffc51f"), 0.75)
	neck = Vector3(1.5, 6.4, 0.0)
	var face: SurfaceTool = MeshKit.begin()
	MeshKit.prism(_tool, Vector3(0.0, -1.0, 0.0), 3.6, 3.4, 2.2, 20, STONE)
	MeshKit.prism(_tool, Vector3(0.0, 1.2, 0.0), 3.7, 3.7, 0.3, 20, STONE.lightened(0.15))
	MeshKit.blob(_tool, Vector3(0.0, 3.8, 0.0), Vector3(3.5, 2.5, 2.9), yellow, Basis(), 28, 18)
	MeshKit.blob(
		_tool,
		Vector3(-3.1, 4.9, 0.0),
		Vector3(1.3, 0.8, 1.2),
		yellow,
		Basis(Vector3.BACK, -0.6),
		16,
		10
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			_tool,
			Vector3(-0.3, 4.1, side * 2.5),
			Vector3(1.9, 1.2, 0.7),
			MeshKit.glossy(Color("f5b30f"), 0.7),
			Basis(Vector3.BACK, 0.2),
			18,
			10
		)
		MeshKit.blob(
			face, Vector3(3.05, 8.3, side * 0.85) - neck, Vector3(0.4, 0.55, 0.42), Color.WHITE
		)
		MeshKit.blob(
			face,
			Vector3(3.38, 8.3, side * 0.92) - neck,
			Vector3(0.16, 0.34, 0.26),
			MeshKit.glossy(Color("26202e"), 0.9)
		)
	MeshKit.blob(
		face, Vector3(1.5, 7.7, 0.0) - neck, Vector3(2.0, 1.95, 1.9), yellow, Basis(), 26, 16
	)
	MeshKit.blob(
		face,
		Vector3(3.6, 7.35, 0.0) - neck,
		Vector3(1.0, 0.3, 0.95),
		MeshKit.glossy(Color("ff7a1f"), 0.7)
	)
	MeshKit.prism(face, Vector3(1.4, 9.3, 0.0) - neck, 1.3, 1.2, 0.3, 18, Color("223a66"))
	MeshKit.blob(
		face, Vector3(1.4, 9.9, 0.0) - neck, Vector3(1.7, 0.6, 1.7), Color("f6f4ec"), Basis(), 20, 8
	)
	head = MeshKit.commit(face)


func _chapel(snowy: bool) -> void:
	RiverProps.house(_tool, Vector3.ZERO, PI * 0.5, Color("f3ead6"), Color("55627e"), snowy, 1.7)
	MeshKit.box(_tool, Vector3(0.0, 4.4, 4.6), Vector3(3.0, 10.4, 3.0), Color("f3ead6"))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		MeshKit.box(
			_tool,
			Vector3(corner.x * 1.5, 4.4, 4.6 + corner.y * 1.5),
			Vector3(0.4, 10.4, 0.4),
			STONE
		)
	MeshKit.box(_tool, Vector3(0.0, 9.7, 4.6), Vector3(3.6, 0.35, 3.6), STONE)
	MeshKit.prism(_tool, Vector3(0.0, 9.9, 4.6), 2.4, 0.05, 5.0, 4, Color("55627e"), PI * 0.25)
	MeshKit.box(_tool, Vector3(1.55, 7.9, 4.6), Vector3(0.2, 1.8, 1.2), Color("3a3140"))
	MeshKit.blob(
		_tool,
		Vector3(1.55, 7.6, 4.6),
		Vector3(0.42, 0.5, 0.42),
		MeshKit.glossy(Color("d9a13c"), 0.8)
	)
	MeshKit.prism(_tool, Vector3(1.56, 5.6, 4.6), 0.0, 0.0, 0.1, 6, STONE)
	MeshKit.blob(_tool, Vector3(1.55, 5.6, 4.6), Vector3(0.1, 0.75, 0.75), Color("fff6e0"))
	MeshKit.box(_tool, Vector3(1.68, 5.8, 4.6), Vector3(0.06, 0.55, 0.1), Color("26202e"))
	MeshKit.box(_tool, Vector3(1.68, 5.6, 4.75), Vector3(0.06, 0.1, 0.4), Color("26202e"))


func _tower(at: Vector3, radius: float, tall: float, broken: bool) -> void:
	var courses: int = int(tall / 0.8)
	for course: int in courses:
		var tint: Color = STONE.darkened(0.2 * RiverScenery.hash_of(course * 17 + int(at.z * 3.0)))
		MeshKit.prism(
			_tool, at + Vector3(0.0, 0.8 * float(course), 0.0), radius, radius * 0.99, 0.8, 14, tint
		)
	var top: float = 0.8 * float(courses)
	for tooth: int in 8:
		if broken and tooth in [1, 2, 3, 6]:
			continue
		var turn: float = TAU * float(tooth) / 8.0
		MeshKit.box(
			_tool,
			at + Vector3(cos(turn) * radius * 0.92, top + 0.4, sin(turn) * radius * 0.92),
			Vector3(0.5, 0.9, 0.8),
			STONE.darkened(0.08),
			Basis(Vector3.UP, -turn)
		)
	MeshKit.box(
		_tool, at + Vector3(radius, tall * 0.6, 0.0), Vector3(0.12, 1.1, 0.4), Color("332c38")
	)


func _castle() -> void:
	_tower(Vector3(0.0, -1.5, -4.2), 2.1, 11.5, false)
	_tower(Vector3(0.0, -1.5, 4.6), 1.8, 7.4, true)
	for block: int in 26:
		var column: int = block % 7
		var row: int = block / 7
		if row == 3 and column in [2, 3]:
			continue
		MeshKit.box(
			_tool,
			Vector3(
				0.0, -0.8 + 1.05 * float(row), -2.8 + 1.0 * float(column) + 0.4 * float(row % 2)
			),
			Vector3(1.1, 1.03, 0.98),
			STONE.darkened(0.2 * RiverScenery.hash_of(block * 7))
		)
	MeshKit.box(_tool, Vector3(0.62, 0.6, 0.4), Vector3(0.1, 2.4, 1.5), Color("3c2a1c"))
	MeshKit.prism(_tool, Vector3(0.0, 9.5, -4.2), 0.07, 0.05, 4.0, 6, WOOD)
	for flag: int in 3:
		MeshKit.box(
			_tool,
			Vector3(0.0, 12.9 - 0.1 * float(flag), -3.7 + 0.75 * float(flag)),
			Vector3(0.05, 1.1 - 0.28 * float(flag), 0.75),
			Color("d8412f")
		)
	MeshKit.prism(_tool, Vector3(0.0, 8.4, -4.2), 0.1, 0.1, 0.2, 6, STONE)


func _wreck() -> void:
	var lean: Basis = Basis(Vector3.BACK, 0.34) * Basis(Vector3.UP, 0.5)
	var hull: Color = Color("5f4633")
	for rib: int in 11:
		var z: float = -5.0 + float(rib)
		var wide: float = 2.3 * sqrt(maxf(1.0 - pow(z / 6.2, 2.0), 0.05))
		for side: float in [-1.0, 1.0]:
			MeshKit.box(
				_tool,
				lean * Vector3(side * wide, 1.5, z),
				Vector3(0.22, 3.6, 0.26),
				hull.darkened(0.25),
				lean * Basis(Vector3.BACK, -side * 0.28)
			)
			for plank: int in 5:
				if (rib * 3 + plank * 5 + int(side)) % 7 == 0 or rib == 10:
					continue
				MeshKit.box(
					_tool,
					(
						lean
						* Vector3(
							side * (wide + 0.1 + 0.14 * float(plank)),
							0.3 + 0.62 * float(plank),
							z + 0.5
						)
					),
					Vector3(0.12, 0.56, 1.08),
					hull.lightened(0.16 * RiverScenery.hash_of(rib * 9 + plank)),
					lean * Basis(Vector3.BACK, -side * 0.28)
				)
	MeshKit.prism_along(_tool, lean * Vector3(0.0, 0.0, 0.4), lean, Vector2(0.24, 0.13), 9.5, WOOD)
	MeshKit.box(_tool, lean * Vector3(0.0, 6.9, 0.4), Vector3(5.2, 0.18, 0.18), WOOD, lean)
	for rag: int in 5:
		MeshKit.box(
			_tool,
			lean * Vector3(-2.0 + 1.0 * float(rag), 6.1 - 0.35 * float(rag % 3), 0.45),
			Vector3(0.85, 1.4 + 0.7 * float(rag % 3), 0.05),
			Color("d8cdb8").darkened(0.12 * float(rag % 2)),
			lean
		)


func _stilts() -> void:
	for leg: Vector2 in [
		Vector2(-1.8, -2.2), Vector2(1.8, -2.2), Vector2(-1.8, 2.2), Vector2(1.8, 2.2)
	]:
		MeshKit.prism_along(
			_tool,
			Vector3(leg.x * 1.35, -1.5, leg.y * 1.25),
			Basis(Vector3.BACK, leg.x * 0.06) * Basis(Vector3.RIGHT, -leg.y * 0.05),
			Vector2(0.24, 0.17),
			5.4,
			Color("4f3b30")
		)
	MeshKit.box(_tool, Vector3(0.4, 3.75, 0.0), Vector3(6.4, 0.25, 6.6), Color("6b4d38"))
	RiverProps.house(
		_tool, Vector3(0.0, 3.8, 0.0), 0.08, Color("6f5a6e"), Color("3c3350"), false, 1.05
	)
	for step: int in 8:
		MeshKit.box(
			_tool,
			Vector3(3.4 + 0.42 * float(step), 3.4 - 0.5 * float(step), 1.8),
			Vector3(0.5, 0.1, 1.1),
			WOOD
		)
	MeshKit.prism(_tool, Vector3(3.3, 3.8, -2.8), 0.06, 0.06, 1.9, 6, WOOD)
	MeshKit.blob(_tool, Vector3(3.3, 5.8, -2.8), Vector3(0.26, 0.32, 0.26), LIGHT)


func _totem() -> void:
	var paints: PackedColorArray = [
		Color("c8452f"), Color("2f7f8c"), Color("e2a233"), Color("5a8f4a")
	]
	MeshKit.prism(_tool, Vector3(0.0, -1.0, 0.0), 2.4, 2.0, 1.5, 12, STONE)
	for face: int in 4:
		var y: float = 0.5 + 2.3 * float(face)
		var paint: Color = paints[face]
		MeshKit.prism(_tool, Vector3(0.0, y, 0.0), 1.15, 1.25, 2.1, 14, paint)
		MeshKit.prism(_tool, Vector3(0.0, y + 2.1, 0.0), 1.36, 1.3, 0.22, 14, Color("f0dfb8"))
		for side: float in [-1.0, 1.0]:
			MeshKit.blob(
				_tool,
				Vector3(1.05, y + 1.35, side * 0.5),
				Vector3(0.24, 0.32, 0.3),
				Color("fff6e0")
			)
			MeshKit.blob(
				_tool,
				Vector3(1.24, y + 1.32, side * 0.5),
				Vector3(0.1, 0.16, 0.14),
				Color("231c26")
			)
			if face % 2 == 1:
				MeshKit.box(
					_tool,
					Vector3(0.0, y + 1.2, side * 2.0),
					Vector3(0.24, 0.85, 1.9),
					paint.lightened(0.15),
					Basis(Vector3.RIGHT, -side * 0.25)
				)
		MeshKit.blob(_tool, Vector3(1.2, y + 0.95, 0.0), Vector3(0.42, 0.2, 0.24), Color("f0dfb8"))
		MeshKit.box(_tool, Vector3(1.18, y + 0.45, 0.0), Vector3(0.2, 0.28, 1.0), Color("fff6e0"))


func _lighthouse() -> void:
	MeshKit.prism(_tool, Vector3(0.0, -1.5, 0.0), 3.2, 2.8, 2.4, 16, STONE)
	for band: int in 7:
		var part: float = float(band) / 7.0
		var tint: Color = Color("d94b36") if band % 2 == 0 else Color("f6f0e2")
		MeshKit.prism(
			_tool,
			Vector3(0.0, 0.9 + 1.35 * float(band), 0.0),
			lerpf(2.1, 1.3, part),
			lerpf(2.1, 1.3, part + 0.143),
			1.35,
			18,
			tint
		)
	MeshKit.prism(_tool, Vector3(0.0, 10.35, 0.0), 1.8, 1.9, 0.3, 18, Color("3b4250"))
	MeshKit.prism(_tool, Vector3(0.0, 10.65, 0.0), 0.95, 0.95, 1.5, 12, LIGHT)
	for post: int in 8:
		var turn: float = TAU * float(post) / 8.0
		MeshKit.prism(
			_tool,
			Vector3(cos(turn) * 1.05, 10.65, sin(turn) * 1.05),
			0.06,
			0.06,
			1.5,
			5,
			Color("3b4250")
		)
	MeshKit.prism(_tool, Vector3(0.0, 12.15, 0.0), 1.35, 0.1, 1.2, 18, Color("d94b36"))
	MeshKit.box(_tool, Vector3(2.1, 1.9, 0.0), Vector3(0.3, 1.9, 1.1), Color("5a3a22"))


func _mine() -> void:
	for leg: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var way: Vector3 = Vector3(-leg.x * 1.5, 10.5, -leg.y * 1.7).normalized()
		var basis: Basis = Basis(Quaternion(Vector3.UP, way))
		MeshKit.prism_along(
			_tool, Vector3(leg.x * 2.6, -1.0, leg.y * 2.8), basis, Vector2(0.24, 0.18), 10.9, WOOD
		)
	for level: int in 4:
		var y: float = 1.2 + 2.3 * float(level)
		var wide: float = 2.5 - 0.34 * float(level)
		for side: float in [-1.0, 1.0]:
			MeshKit.box(
				_tool,
				Vector3(side * wide, y, 0.0),
				Vector3(0.2, 0.26, wide * 2.2),
				WOOD.darkened(0.15)
			)
			MeshKit.box(
				_tool,
				Vector3(0.0, y, side * wide * 1.06),
				Vector3(wide * 2.1, 0.26, 0.2),
				WOOD.darkened(0.15)
			)
			MeshKit.box(
				_tool,
				Vector3(side * wide * 0.95, y + 1.1, 0.0),
				Vector3(0.14, 0.18, wide * 2.7),
				WOOD.darkened(0.25),
				Basis(Vector3.RIGHT, 0.75 if level % 2 == 0 else -0.75)
			)
	MeshKit.box(_tool, Vector3(0.0, 9.7, 0.0), Vector3(3.4, 0.3, 3.4), WOOD)
	MeshKit.box(
		_tool,
		Vector3(0.0, 11.7, 0.0),
		Vector3(3.6, 0.22, 3.0),
		Color("8a3a2c"),
		Basis(Vector3.BACK, 0.22)
	)
	var wheel: SurfaceTool = MeshKit.begin()
	for spoke: int in 12:
		var turn: Basis = Basis(Vector3.RIGHT, TAU * float(spoke) / 12.0)
		MeshKit.box(
			wheel, turn * Vector3(0.0, 0.6, 0.0), Vector3(0.1, 1.2, 0.08), Color("4a4f58"), turn
		)
		MeshKit.box(
			wheel, turn * Vector3(0.0, 1.2, 0.0), Vector3(0.2, 0.16, 0.68), Color("4a4f58"), turn
		)
	turning.append({"mesh": MeshKit.commit(wheel), "at": Vector3(1.9, 10.6, 0.0), "speed": 0.9})
	MeshKit.box(_tool, Vector3(3.4, 0.3, 2.2), Vector3(1.5, 0.9, 1.1), Color("5d6570"))
	MeshKit.blob(_tool, Vector3(3.4, 0.9, 2.2), Vector3(0.7, 0.4, 0.5), Color("e0a83a"))


func _arch(icy: bool) -> void:
	var tones: PackedColorArray = [Color("a58a78"), Color("b9a08c"), Color("8f786c")]
	if icy:
		tones = [Color("a9d8ee"), Color("cbeaf6"), Color("84bfe0")]
	for block: int in 17:
		var part: float = float(block) / 16.0
		var turn: float = PI * part
		var at: Vector3 = Vector3(0.0, sin(turn) * 9.0 - 0.6, -cos(turn) * 6.6)
		var wide: float = lerpf(2.3, 1.25, sin(turn))
		var lies: Basis = Basis(Vector3.RIGHT, -turn + PI * 0.5) * Basis(Vector3.UP, float(block))
		WonderKit.block(
			_tool,
			block,
			tones[block % 3],
			Transform3D(
				lies.scaled_local(Vector3(wide * 1.25, 1.5, wide * 1.1)),
				at + Vector3(0.6 * sin(float(block) * 2.1), 0.0, 0.0)
			)
		)
	MeshKit.blob(_tool, Vector3(0.3, 9.7, 1.0), Vector3(1.5, 0.7, 1.9), tones[1], Basis(), 12, 7)


func _snowman() -> void:
	var snow: Color = Color("e3ecf7")
	MeshKit.blob(_tool, Vector3(0.0, 1.7, 0.0), Vector3(3.2, 2.7, 3.2), snow, Basis(), 26, 16)
	MeshKit.blob(_tool, Vector3(0.2, 5.4, 0.0), Vector3(2.2, 2.0, 2.2), snow, Basis(), 24, 14)
	neck = Vector3(0.3, 7.2, 0.0)
	var face: SurfaceTool = MeshKit.begin()
	MeshKit.blob(face, Vector3(0.3, 8.3, 0.0) - neck, Vector3(1.6, 1.5, 1.6), snow, Basis(), 22, 14)
	for button: float in [4.6, 5.5, 6.3]:
		MeshKit.blob(
			_tool,
			Vector3(2.3 - absf(button - 5.4) * 0.12, button, 0.0),
			Vector3(0.18, 0.2, 0.2),
			Color("2c2a33")
		)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			face, Vector3(1.72, 8.7, side * 0.55) - neck, Vector3(0.16, 0.24, 0.2), Color("2c2a33")
		)
		MeshKit.prism_along(
			_tool,
			Vector3(0.2, 5.8, side * 1.9),
			Basis(Vector3.RIGHT, side * 0.95),
			Vector2(0.14, 0.06),
			3.2,
			Color("5a3f2c")
		)
	MeshKit.prism_along(
		face,
		Vector3(1.7, 8.2, 0.0) - neck,
		Basis(Vector3.BACK, -PI * 0.5),
		Vector2(0.26, 0.02),
		1.7,
		Color("f07a26")
	)
	MeshKit.prism(_tool, Vector3(0.3, 6.95, 0.0), 1.75, 1.65, 0.55, 18, Color("d8412f"))
	MeshKit.box(_tool, Vector3(1.7, 6.0, 1.0), Vector3(0.3, 2.0, 0.7), Color("d8412f"))
	MeshKit.prism(face, Vector3(0.3, 9.5, 0.0) - neck, 1.9, 1.9, 0.16, 20, Color("2f3140"))
	MeshKit.prism(face, Vector3(0.3, 9.6, 0.0) - neck, 1.15, 1.25, 1.6, 20, Color("2f3140"))
	MeshKit.prism(face, Vector3(0.3, 9.7, 0.0) - neck, 1.2, 1.2, 0.35, 20, Color("e2a233"))
	head = MeshKit.commit(face)


func _pumpkin() -> void:
	for rib: int in 12:
		var turn: float = TAU * float(rib) / 12.0
		MeshKit.blob(
			_tool,
			Vector3(cos(turn) * 2.2, 3.0, sin(turn) * 2.2),
			Vector3(1.6, 3.3, 1.35),
			MeshKit.glossy(Color("ee7a1c").darkened(0.08 * float(rib % 2)), 0.35),
			Basis(Vector3.UP, -turn),
			12,
			12
		)
	MeshKit.prism_along(
		_tool,
		Vector3(0.0, 5.7, 0.0),
		Basis(Vector3.BACK, 0.3),
		Vector2(0.55, 0.3),
		1.9,
		Color("5b7a34")
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.prism_along(
			_tool,
			Vector3(3.45, 3.7, side * 1.2),
			Basis(Vector3.BACK, -PI * 0.5),
			Vector2(0.62, 0.62),
			0.32,
			LIGHT
		)
	MeshKit.box(_tool, Vector3(3.6, 1.9, 0.0), Vector3(0.4, 0.55, 2.7), LIGHT)
	for tooth: float in [-0.8, 0.5]:
		MeshKit.box(_tool, Vector3(3.72, 2.05, tooth), Vector3(0.3, 0.35, 0.4), Color("ee7a1c"))
	for small: int in 5:
		var at: Vector3 = Vector3(3.2 + 0.9 * float(small % 2), 0.4, -4.4 + 2.1 * float(small))
		MeshKit.blob(
			_tool, at, Vector3(0.65, 0.5, 0.65), Color("e88526").darkened(0.1 * float(small % 3))
		)
