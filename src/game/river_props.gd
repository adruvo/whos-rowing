class_name RiverProps
extends RefCounted
## What people built along the river: the dock with its warehouse, bridges and houses. All in
## one vertex colored mesh per leg.

const WOOD: Color = Color("b57d45")
const WOOD_DARK: Color = Color("6e4526")
const ROPE: Color = Color("d8bd86")
const STONE: Color = Color("b3aa9c")
const LIGHT: Color = Color("ffdf94")
## Walls and roofs of houses, taken in turn.
const WALLS: PackedColorArray = [
	Color("f0e2c4"), Color("d9785a"), Color("7fa7b8"), Color("e6b65c"), Color("b9c7a0")
]
const ROOFS: PackedColorArray = [
	Color("b8432e"), Color("4d5a73"), Color("8a4a2f"), Color("3f7d7a"), Color("a5552f")
]


static func dock(tool: SurfaceTool, boat: Vector2, snowy: bool) -> void:
	var height: float = 0.42
	var left: float = boat.x + CrewSim.DOCK_LEFT - 6.0
	var right: float = boat.x - BoatSpec.HALF_WIDTH - 0.15
	var planks: int = 15
	var deep: float = CrewSim.DOCK_Y * 2.0 + 0.8
	for plank: int in planks:
		var t: float = (float(plank) + 0.5) / float(planks)
		var z: float = lerpf(-CrewSim.DOCK_Y - 0.4, CrewSim.DOCK_Y + 0.4, t)
		var dice: float = RiverScenery.hash_of(plank * 7)
		var tint: Color = WOOD.darkened(dice * 0.22).lerp(Color("a89880"), 0.18)
		MeshKit.box(
			tool,
			Vector3((left + right) * 0.5 + (dice - 0.5) * 0.22, height - 0.08, -(boat.y + z)),
			Vector3(right - left, 0.16, deep / float(planks) - 0.035),
			tint,
			Basis(Vector3.UP, (dice - 0.5) * 0.012)
		)
	for beam: float in [right - 0.45, right - 3.4, left + 1.0]:
		MeshKit.box(
			tool, Vector3(beam, height - 0.26, -boat.y), Vector3(0.22, 0.22, deep), WOOD_DARK
		)
	for post: int in 6:
		var px: float = right - 0.2 if post % 2 == 0 else right - 4.6
		var pz: float = lerpf(-CrewSim.DOCK_Y, CrewSim.DOCK_Y, float(post / 2) / 2.0)
		var foot: Vector3 = Vector3(px, -3.0, -(boat.y + pz))
		MeshKit.prism(tool, foot, 0.2, 0.17, 3.95 + height, 10, WOOD_DARK)
		MeshKit.prism(tool, foot + Vector3(0.0, 3.95 + height, 0.0), 0.2, 0.12, 0.1, 10, WOOD)
		# A turn of rope round every post.
		for turn: int in 3:
			MeshKit.prism(
				tool,
				foot + Vector3(0.0, 3.62 + 0.09 * float(turn), 0.0),
				0.225,
				0.225,
				0.07,
				10,
				ROPE
			)
	_lantern(tool, Vector3(right - 4.6, 0.95 + height, -(boat.y + CrewSim.DOCK_Y)))
	house(
		tool, Vector3(left - 2.2, 1.0, -(boat.y + 1.0)), 0.0, Color("a8693b"), ROOFS[0], snowy, 1.15
	)
	barrel(tool, Vector3(left + 1.4, height, -(boat.y - 3.0)), Color("9a6234"))
	barrel(tool, Vector3(left + 2.1, height, -(boat.y - 3.3)), Color("8a5630"))
	MeshKit.blob(
		tool, Vector3(left + 1.3, height + 0.2, -(boat.y + 3.1)), Vector3(0.45, 0.28, 0.36), ROPE
	)


static func barrel(tool: SurfaceTool, at: Vector3, color: Color) -> void:
	var steps: PackedVector2Array = [
		Vector2(0.0, 0.26),
		Vector2(0.22, 0.33),
		Vector2(0.44, 0.35),
		Vector2(0.66, 0.33),
		Vector2(0.88, 0.26)
	]
	for step: int in steps.size() - 1:
		MeshKit.prism(
			tool,
			at + Vector3(0.0, steps[step].x, 0.0),
			steps[step].y,
			steps[step + 1].y,
			steps[step + 1].x - steps[step].x,
			12,
			color
		)
	for hoop: float in [0.16, 0.64]:
		MeshKit.prism(
			tool,
			at + Vector3(0.0, hoop, 0.0),
			0.345,
			0.35,
			0.07,
			12,
			MeshKit.glossy(Color("59606a"), 0.5)
		)


static func _lantern(tool: SurfaceTool, at: Vector3) -> void:
	MeshKit.prism(tool, at, 0.05, 0.05, 1.5, 6, WOOD_DARK)
	MeshKit.box(tool, at + Vector3(0.2, 1.48, 0.0), Vector3(0.5, 0.06, 0.06), WOOD_DARK)
	var lamp: Vector3 = at + Vector3(0.4, 1.12, 0.0)
	MeshKit.prism(tool, lamp, 0.11, 0.13, 0.24, 8, LIGHT)
	MeshKit.prism(tool, lamp + Vector3(0.0, 0.24, 0.0), 0.18, 0.03, 0.12, 8, Color("3a3f49"))
	MeshKit.prism(tool, lamp - Vector3(0.0, 0.05, 0.0), 0.14, 0.14, 0.05, 8, Color("3a3f49"))


## A little house: plinth, timber frame, a gable roof of shingles, a door and lit windows.
static func house(
	tool: SurfaceTool, at: Vector3, turn: float, wall: Color, roof: Color, snowy: bool, size: float
) -> void:
	var basis: Basis = Basis(Vector3.UP, turn) * Basis.from_scale(Vector3.ONE * size)
	var put: Callable = func(
		center: Vector3, extent: Vector3, color: Color, tilt: Basis = Basis.IDENTITY
	) -> void:
		MeshKit.box(tool, at + basis * center, extent, color, basis * tilt)
	var wide: float = 4.4
	var long: float = 5.4
	var tall: float = 2.5
	put.call(Vector3(0.0, -0.6, 0.0), Vector3(wide + 0.4, 1.8, long + 0.4), Color("7a7067"))
	put.call(Vector3(0.0, 0.3 + tall * 0.5, 0.0), Vector3(wide, tall, long), wall)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			put.call(
				Vector3(x * wide * 0.5, 0.3 + tall * 0.5, z * long * 0.5 * 0.985),
				Vector3(0.24, tall, 0.24),
				WOOD_DARK
			)
		put.call(
			Vector3(x * wide * 0.5, 0.3 + tall - 0.1, 0.0),
			Vector3(0.26, 0.24, long + 0.2),
			WOOD_DARK
		)
	# The gable: two walls that get narrower, then rows of shingles on both slopes.
	var pitch: float = 0.76
	var rise: float = tan(pitch) * wide * 0.5
	for step: int in 7:
		var part: float = (float(step) + 0.5) / 7.0
		put.call(
			Vector3(0.0, 0.3 + tall + rise * part, 0.0),
			Vector3(wide * (1.0 - part), rise / 7.0 + 0.01, long),
			wall.darkened(0.06)
		)
	var slope: float = (wide * 0.5 + 0.55) / cos(pitch)
	for side: float in [-1.0, 1.0]:
		for row: int in 6:
			var part: float = (float(row) + 0.5) / 6.0
			var down: float = slope * part
			var middle: Vector3 = Vector3(
				side * cos(pitch) * down, 0.42 + tall + rise - sin(pitch) * down, 0.0
			)
			var tint: Color = roof.darkened(0.09 * float(row % 2)).lightened(
				0.07 * RiverScenery.hash_of(row * 5 + int(side))
			)
			put.call(
				middle,
				Vector3(slope / 6.0 + 0.12, 0.13, long + 0.9),
				tint,
				Basis(Vector3.BACK, -side * (pitch - 0.07))
			)
			if snowy and row < 5:
				put.call(
					middle + Vector3(side * 0.05, 0.14, 0.0),
					Vector3(slope / 6.0 + 0.1, 0.2, long + 0.8),
					Color("dfe9f6"),
					Basis(Vector3.BACK, -side * pitch)
				)
	put.call(
		Vector3(0.0, 0.5 + tall + rise, 0.0), Vector3(0.3, 0.16, long + 1.0), roof.darkened(0.3)
	)
	put.call(
		Vector3(wide * 0.2, tall + rise + 0.4, -long * 0.25),
		Vector3(0.6, 1.5, 0.6),
		Color("8d6a58")
	)
	# Toward the river (+x of the house) a door and two windows that are lit.
	put.call(Vector3(wide * 0.5 + 0.04, 1.2, 0.5), Vector3(0.12, 1.75, 1.05), Color("4e2c14"))
	put.call(Vector3(wide * 0.5 + 0.1, 1.2, 0.86), Vector3(0.08, 0.1, 0.1), Color("e8b84a"))
	for z: float in [-1.35, 1.85]:
		put.call(Vector3(wide * 0.5 + 0.03, 1.65, z), Vector3(0.1, 0.95, 0.95), Color("fff1d0"))
		put.call(Vector3(wide * 0.5 + 0.07, 1.65, z), Vector3(0.08, 0.76, 0.76), LIGHT)
		put.call(Vector3(wide * 0.5 + 0.1, 1.65, z), Vector3(0.06, 0.76, 0.07), Color("fff1d0"))
		put.call(Vector3(wide * 0.5 + 0.1, 1.65, z), Vector3(0.06, 0.07, 0.76), Color("fff1d0"))
	put.call(Vector3(0.0, tall + 0.95, long * 0.5 + 0.04), Vector3(0.75, 0.75, 0.1), LIGHT)


## A low stone bridge with arches, a warning stripe and lamps on its ends.
static func bridge(tool: SurfaceTool, river: River, y: float, clear: float) -> void:
	var center: float = river.center_at(y)
	var half: float = river.half_width_at(y)
	var water: float = RiverScenery.surface_height(river, y)
	var deck: float = water + clear
	var piers: PackedFloat32Array = [-half * 0.46, half * 0.46]
	for x: float in piers:
		for course: int in 9:
			var tint: Color = STONE.darkened(
				0.1 + 0.16 * RiverScenery.hash_of(course * 13 + int(x))
			)
			var bulge: float = 0.1 * float(course % 2)
			MeshKit.box(
				tool,
				Vector3(center + x, water - 3.0 + 0.63 * (float(course) + 0.5), -y),
				Vector3(1.4 + bulge, 0.62, 3.0 + bulge),
				tint
			)
		# A pointed foot against the current.
		for way: float in [-1.0, 1.0]:
			MeshKit.prism(
				tool,
				Vector3(center + x, water - 3.0, -y + way * 1.5),
				0.78,
				0.7,
				3.9,
				10,
				STONE.darkened(0.2)
			)
			MeshKit.prism(
				tool, Vector3(center + x, water + 0.9, -y + way * 1.5), 0.78, 0.1, 0.5, 10, STONE
			)
	# Arches: wedges of stone between the piers and the banks, all above the clear height.
	var spans: Array[Vector2] = [
		Vector2(-half - 1.6, piers[0]), Vector2(piers[0], piers[1]), Vector2(piers[1], half + 1.6)
	]
	for span: Vector2 in spans:
		var wedges: int = 11
		for wedge: int in wedges:
			var part: float = (float(wedge) + 0.5) / float(wedges)
			var drop: float = 0.42 * pow(absf(part * 2.0 - 1.0), 2.0)
			var tint: Color = STONE.lightened(0.05).darkened(
				0.14 * RiverScenery.hash_of(wedge * 7 + int(span.x))
			)
			MeshKit.box(
				tool,
				Vector3(center + lerpf(span.x, span.y, part), deck + 0.16 - drop * 0.35, -y),
				Vector3((span.y - span.x) / float(wedges) - 0.02, 0.46 + drop * 0.5, 3.35),
				tint
			)
	var blocks: int = 22
	for block: int in blocks:
		var x: float = lerpf(-half - 6.5, half + 6.5, (float(block) + 0.5) / float(blocks))
		var wide: float = (half * 2.0 + 13.0) / float(blocks)
		var arch: float = 0.5 * (1.0 - pow(x / (half + 6.5), 2.0))
		var tint: Color = STONE.darkened(0.12 * RiverScenery.hash_of(block * 11 + 3))
		MeshKit.box(
			tool,
			Vector3(center + x, deck + 0.42 + arch * 0.5, -y),
			Vector3(wide, 0.3 + arch, 3.5),
			tint.lightened(0.05)
		)
		for side: float in [-1.0, 1.0]:
			MeshKit.box(
				tool,
				Vector3(center + x, deck + 0.95 + arch, -y + side * 1.6),
				Vector3(wide - 0.05, 0.62 + 0.14 * float(block % 2), 0.36),
				tint
			)
	for side: float in [-1.0, 1.0]:
		var end: float = center + side * (half + 3.4)
		MeshKit.box(
			tool, Vector3(end, deck - 1.4, -y), Vector3(3.8, 4.4, 4.0), STONE.darkened(0.16)
		)
		for z: float in [-1.6, 1.6]:
			var top: Vector3 = Vector3(center + side * (half + 1.7), deck + 1.2, -y + z)
			MeshKit.box(tool, top, Vector3(0.6, 1.5, 0.6), STONE.darkened(0.08))
			MeshKit.prism(tool, top + Vector3(0.0, 0.75, 0.0), 0.2, 0.24, 0.42, 8, LIGHT)
			MeshKit.prism(tool, top + Vector3(0.0, 1.17, 0.0), 0.34, 0.04, 0.24, 8, Color("3a3f49"))
	# Warning boards: this bridge is low.
	for stripe: int in 13:
		var x: float = center + (float(stripe) - 6.0) * half * 0.15
		var tint: Color = Color("f7bf2e") if stripe % 2 == 0 else Color("33302e")
		MeshKit.box(
			tool,
			Vector3(x, deck + 0.10, -y + 1.78),
			Vector3(half * 0.152, 0.36, 0.1),
			MeshKit.glossy(tint, 0.35),
			Basis.IDENTITY
		)
