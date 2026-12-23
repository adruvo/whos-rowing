class_name WonderKit
extends RefCounted
## The models of the wonders of the legs (LegWonders), built in code, and what makes them
## give light. What stands on a bank looks along +X like the Landmarks. What goes over the river is
## in SpanKit.

const STONE: Color = Color("a89f92")
const WOOD: Color = Color("8a5a34")
const WOOD_DARK: Color = Color("5a3a26")
const IRON: Color = Color("3b4250")
const BONE: Color = Color("e6dcc0")
const RED: Color = Color("c8372d")
const GOLD: Color = Color("e8b23a")
const LIGHT: Color = Color("ffdf94")

static var _glow: Dictionary[int, ShaderMaterial] = {}


static func node(tool: SurfaceTool, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var made: MeshInstance3D = MeshKit.instance(tool)
	made.position = at
	return made


## A mesh that gives light of its own.
static func lit(tool: SurfaceTool, strength: float = 1.6) -> MeshInstance3D:
	var made: MeshInstance3D = MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = glow(0, strength)
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


static func glow(way: int, strength: float) -> ShaderMaterial:
	var key: int = way * 1000 + roundi(strength * 10.0)
	if not _glow.has(key):
		var paint: ShaderMaterial = ShaderMaterial.new()
		paint.shader = preload("res://src/game/glow.gdshader")
		paint.set_shader_parameter("way", way)
		paint.set_shader_parameter("strength", strength)
		_glow[key] = paint
	_glow[key].set_shader_parameter("motion", 0.0 if Juice.reduced_motion else 1.0)
	return _glow[key]


static func air(kind: int, tint: Color, strength: float) -> ShaderMaterial:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = preload("res://src/game/beam.gdshader")
	paint.set_shader_parameter("kind", kind)
	paint.set_shader_parameter("tint", tint)
	paint.set_shader_parameter("strength", strength)
	paint.set_shader_parameter("foam_map", Look.FOAM)
	paint.set_shader_parameter("motion", 0.0 if Juice.reduced_motion else 1.0)
	return paint


## A block that broke off a cliff, somewhere in a bigger mesh. MeshKit.shard is about 2 m long.
static func block(tool: SurfaceTool, look: int, color: Color, at: Transform3D) -> void:
	var piece: SurfaceTool = MeshKit.begin()
	MeshKit.shard(piece, 71 + look * 7, color)
	tool.append_from(piece.commit(), 0, at)


## A face in the rock of the bank, asleep. Looks along +X. The lids and the mouth are apart.
static func giant(tool: SurfaceTool, rock: Color) -> void:
	MeshKit.blob(tool, Vector3(-3.4, 4.6, 0.0), Vector3(4.6, 6.4, 6.0), rock, Basis(), 18, 12)
	MeshKit.blob(tool, Vector3(-1.0, 8.4, 0.0), Vector3(2.4, 1.3, 4.9), rock.darkened(0.1))
	MeshKit.blob(tool, Vector3(1.6, 4.9, 0.0), Vector3(1.9, 1.5, 1.35), rock.lightened(0.12))
	MeshKit.blob(tool, Vector3(0.9, 6.3, 0.0), Vector3(1.2, 1.8, 0.8), rock.lightened(0.08))
	MeshKit.blob(tool, Vector3(-0.2, 0.9, 0.0), Vector3(2.2, 1.5, 3.4), rock.darkened(0.08))
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(0.3, 7.0, side * 2.0), Vector3(1.0, 1.05, 1.15), Color("f4ead2"))
		MeshKit.blob(tool, Vector3(1.1, 7.0, side * 1.9), Vector3(0.36, 0.5, 0.45), Color("2a2226"))
		MeshKit.blob(
			tool, Vector3(0.0, 4.2, side * 3.2), Vector3(1.7, 1.6, 1.5), rock.lightened(0.05)
		)
		MeshKit.blob(
			tool, Vector3(-3.0, 5.6, side * 5.8), Vector3(1.3, 2.0, 0.8), rock.darkened(0.1)
		)
	for stone: int in 9:
		# It lies in rock that broke, not on a lawn.
		var turn: float = lerpf(-2.3, 2.3, float(stone) / 8.0)
		var big: float = 1.9 + 1.5 * RiverScenery.hash_of(stone * 13)
		var tilt: Basis = Basis.from_euler(Vector3(0.3 * sin(turn * 5.0), turn * 3.0, 0.2))
		block(
			tool,
			stone % 4,
			rock.darkened(0.2 * RiverScenery.hash_of(stone * 7)),
			Transform3D(
				tilt.scaled(Vector3.ONE * big),
				Vector3(-3.6 + 3.4 * cos(turn), 0.5, 7.0 * sin(turn * 0.72))
			)
		)
	for tuft: int in 11:
		var turn: float = lerpf(-1.5, 1.5, float(tuft) / 10.0)
		MeshKit.blob(
			tool,
			Vector3(-2.6 + 0.8 * cos(turn * 3.0), 10.6 - 1.7 * turn * turn, sin(turn) * 5.0),
			Vector3(1.7, 1.2, 1.4),
			Color("7f8a3a").darkened(0.2 * RiverScenery.hash_of(tuft * 5)),
			Basis(),
			9,
			6
		)


## The two lids of the giant, turned about the middle of the eyes.
static func giant_lids(tool: SurfaceTool, rock: Color) -> void:
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool, Vector3(0.45, 0.12, side * 2.0), Vector3(1.12, 1.1, 1.24), rock.lightened(0.1)
		)


## A catapult without its arm.
static func catapult(tool: SurfaceTool) -> void:
	for side: float in [-1.0, 1.0]:
		MeshKit.box(tool, Vector3(0.0, 0.8, side * 1.5), Vector3(6.4, 0.5, 0.5), WOOD)
		MeshKit.prism_along(
			tool,
			Vector3(-1.4, 0.9, side * 1.5),
			Basis(Vector3.BACK, -0.35),
			Vector2(0.3, 0.24),
			3.9,
			WOOD_DARK
		)
		MeshKit.prism_along(
			tool,
			Vector3(1.4, 0.9, side * 1.5),
			Basis(Vector3.BACK, 0.35),
			Vector2(0.3, 0.24),
			3.9,
			WOOD_DARK
		)
		for wheel: float in [-2.3, 2.3]:
			MeshKit.prism_along(
				tool,
				Vector3(wheel, 0.6, side * 1.9 - 0.15),
				Basis(Vector3.RIGHT, PI * 0.5),
				Vector2(0.95, 0.95),
				0.3,
				WOOD.darkened(0.1)
			)
	MeshKit.prism_along(
		tool,
		Vector3(0.0, 4.4, -1.8),
		Basis(Vector3.RIGHT, PI * 0.5),
		Vector2(0.24, 0.24),
		3.6,
		IRON
	)
	for melon: int in 9:
		var row: int = 0 if melon < 5 else 1
		MeshKit.blob(
			tool,
			Vector3(
				-3.6 - 0.9 * float(row % 2), 0.6 + 0.9 * float(row), 3.6 - 1.05 * float(melon % 5)
			),
			Vector3(0.62, 0.55, 0.55),
			MeshKit.glossy(Color("4f9a3a").darkened(0.15 * float(melon % 2)), 0.5)
		)


## Its arm, turned about the axle: the spoon is at the long end.
static func catapult_arm(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3(0.0, -1.6, 0.0), 0.26, 0.2, 6.6, 8, WOOD)
	MeshKit.box(tool, Vector3(0.0, -2.0, 0.0), Vector3(1.3, 1.4, 1.5), IRON)
	MeshKit.blob(tool, Vector3(0.0, 5.2, 0.0), Vector3(0.7, 0.75, 0.75), WOOD_DARK)


static func melon(tool: SurfaceTool) -> void:
	MeshKit.blob(tool, Vector3.ZERO, Vector3(0.7, 0.62, 0.62), MeshKit.glossy(Color("4f9a3a"), 0.5))


## A ghost of a rower: a sheet with two eyes. Looks along +X.
static func ghost(tool: SurfaceTool) -> void:
	var pale: Color = Color("cfe9ee")
	MeshKit.blob(tool, Vector3(0.0, 1.5, 0.0), Vector3(0.6, 0.75, 0.6), pale, Basis(), 14, 9)
	MeshKit.prism(tool, Vector3(0.0, 0.0, 0.0), 0.78, 0.6, 1.5, 12, pale)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool, Vector3(0.52, 1.65, side * 0.22), Vector3(0.12, 0.17, 0.11), Color("23404a")
		)
		MeshKit.prism_along(
			tool,
			Vector3(0.1, 1.1, side * 0.5),
			Basis(Vector3.RIGHT, side * 1.0) * Basis(Vector3.BACK, -0.4),
			Vector2(0.2, 0.1),
			0.9,
			pale
		)
	MeshKit.blob(tool, Vector3(0.58, 1.3, 0.0), Vector3(0.09, 0.15, 0.12), Color("23404a"))


## A paper lantern, half a meter high.
static func lantern(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3(0.0, 0.0, 0.0), 0.2, 0.27, 0.22, 10, Color("ff9a2e"))
	MeshKit.prism(tool, Vector3(0.0, 0.22, 0.0), 0.27, 0.2, 0.24, 10, Color("ffb95a"))


## A hot-air balloon with stripes in the color of the instance, basket at y 0.
static func balloon(tool: SurfaceTool) -> void:
	var gores: int = 12
	for gore: int in gores:
		var tint: Color = Color.WHITE if gore % 2 == 0 else Color("fff3da")
		for ring: int in 8:
			var points: Array[Vector3] = []
			for corner: Vector2i in [
				Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)
			]:
				var turn: float = TAU * float(gore + corner.x) / float(gores)
				var up: float = PI * (0.04 + 0.86 * float(ring + corner.y) / 8.0)
				var wide: float = (
					sin(up) * (1.0 if up < PI * 0.5 else lerpf(1.0, 0.86, (up / PI - 0.5) * 2.0))
				)
				points.append(
					Vector3(cos(turn) * wide * 3.4, 7.4 + cos(up) * 4.0, sin(turn) * wide * 3.4)
				)
			var out: Vector3 = (points[0] + points[2]) * 0.5 - Vector3(0.0, 7.4, 0.0)
			MeshKit.quad(tool, points[0], points[1], points[2], points[3], tint, out)
	MeshKit.box(tool, Vector3(0.0, 0.5, 0.0), Vector3(1.4, 1.0, 1.4), Color("a9713c"))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		MeshKit.prism_along(
			tool,
			Vector3(corner.x * 0.6, 1.0, corner.y * 0.6),
			Basis(
				Quaternion(Vector3.UP, Vector3(corner.x * 0.16, 1.0, corner.y * 0.16).normalized())
			),
			Vector2(0.035, 0.035),
			2.9,
			Color("6b4a2c")
		)


## A whale, 11 m long, that swims along +X.
static func whale(tool: SurfaceTool) -> void:
	var back: Color = MeshKit.glossy(Color("35506e"), 0.6)
	var belly: Color = MeshKit.glossy(Color("d9e4ea"), 0.4)
	MeshKit.blob(tool, Vector3(0.8, 0.0, 0.0), Vector3(4.6, 1.9, 2.1), back, Basis(), 22, 14)
	MeshKit.blob(tool, Vector3(1.4, -0.55, 0.0), Vector3(3.9, 1.5, 1.8), belly, Basis(), 20, 12)
	MeshKit.blob(
		tool, Vector3(-3.9, 0.2, 0.0), Vector3(2.8, 0.85, 0.8), back, Basis(Vector3.BACK, -0.12)
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(-6.4, 0.6, side * 1.2),
			Vector3(0.8, 0.16, 1.5),
			back,
			Basis(Vector3.UP, side * 0.5)
		)
		MeshKit.blob(
			tool,
			Vector3(1.8, -0.8, side * 2.4),
			Vector3(0.8, 0.18, 1.7),
			back,
			Basis(Vector3.UP, -side * 0.5) * Basis(Vector3.RIGHT, side * 0.4)
		)
		MeshKit.blob(tool, Vector3(3.6, 0.1, side * 1.62), Vector3(0.2, 0.22, 0.16), Color.WHITE)
		MeshKit.blob(
			tool, Vector3(3.68, 0.1, side * 1.74), Vector3(0.1, 0.14, 0.08), Color("1d2530")
		)
	for groove: int in 5:
		MeshKit.box(
			tool,
			Vector3(2.4, -1.98 + 0.05 * absf(float(groove) - 2.0), -0.8 + 0.4 * float(groove)),
			Vector3(3.6, 0.08, 0.08),
			Color("a9bcc8")
		)


## One piece of an arm of something big: a ring with a sucker on the +X side, 1 m high.
static func tentacle(tool: SurfaceTool) -> void:
	var skin: Color = MeshKit.glossy(Color("a8434f"), 0.6)
	MeshKit.prism(tool, Vector3(0.0, -0.12, 0.0), 0.5, 0.46, 1.24, 12, skin)
	MeshKit.blob(tool, Vector3(0.0, 0.5, 0.0), Vector3(0.54, 0.4, 0.54), skin.lightened(0.05))
	MeshKit.blob(tool, Vector3(0.46, 0.45, 0.0), Vector3(0.14, 0.24, 0.26), Color("f3c9b4"))
