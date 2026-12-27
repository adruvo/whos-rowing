class_name PennantModel
extends RefCounted
## The pennant at the stern: a pole with a gilded knob and its line tied to a cleat, a
## flag that flies in a wave, and the figure of each pennant painted on both faces.
## Flag space: u from the pole (0) to the tip (1), s across from the low edge (-1) to the
## top edge (1); the cloth narrows toward the tip, so s follows it.

const GOLD: Color = Color("ffc93c")
const ROPE: Color = Color("e8dcc0")
const HEIGHT: float = 2.6
## Where the middle of the flag meets the pole, its length and half its height there.
const FLAG_Y: float = 2.17
const LENGTH: float = 1.25
const HALF: float = 0.325
const GRID: Vector2i = Vector2i(6, 4)


## pole: foot of the pole on deck. name: a CosmeticDefs.PENNANTS id other than "none".
static func add(
	tool: SurfaceTool, pole: Vector3, name: String, field: Color, figure: Color, wood: Color
) -> void:
	MeshKit.prism(tool, pole, 0.05, 0.035, HEIGHT, 8, wood)
	MeshKit.blob(
		tool, pole + Vector3(0.0, HEIGHT + 0.04, 0.0), Vector3.ONE * 0.07, GOLD, Basis(), 8, 5
	)
	MeshKit.prism(tool, pole + Vector3(0.0, 0.45, 0.0), 0.06, 0.06, 0.04, 8, wood.darkened(0.2))
	# The line runs from the top down to a cleat low on the pole.
	var line_top: Vector3 = pole + Vector3(0.05, HEIGHT - 0.08, 0.02)
	var line_low: Vector3 = pole + Vector3(0.06, 0.62, 0.02)
	var turn: Quaternion = Quaternion(Vector3.UP, (line_top - line_low).normalized())
	MeshKit.prism_along(
		tool, line_low, Basis(turn), Vector2(0.008, 0.008), line_low.distance_to(line_top), ROPE
	)
	MeshKit.box(tool, pole + Vector3(0.065, 0.6, 0.0), Vector3(0.03, 0.03, 0.16), Color("3d4148"))
	var origin: Vector3 = pole + Vector3(0.0, FLAG_Y, 0.0)
	for side: float in [-1.0, 1.0]:
		var flag: Flag = Flag.new(origin, side)
		_cloth(tool, flag, field)
		_figure(tool, flag, name, field, figure)


static func _cloth(tool: SurfaceTool, flag: Flag, field: Color) -> void:
	for along: int in GRID.x:
		for across: int in GRID.y:
			var u0: float = float(along) / float(GRID.x)
			var u1: float = float(along + 1) / float(GRID.x)
			var s0: float = -1.0 + 2.0 * float(across) / float(GRID.y)
			var s1: float = -1.0 + 2.0 * float(across + 1) / float(GRID.y)
			# The cloth is a little darker where the wave turns away from the light.
			var shade: float = 0.06 * (0.5 + 0.5 * cos((u0 + u1) * PI * 1.6))
			MeshKit.quad(
				tool,
				flag.point(u0, s0, 0.0),
				flag.point(u1, s0, 0.0),
				flag.point(u1, s1, 0.0),
				flag.point(u0, s1, 0.0),
				field.darkened(shade),
				flag.out
			)
	# A hem along the pole.
	MeshKit.quad(
		tool,
		flag.point(0.0, -1.0, 0.004),
		flag.point(0.06, -1.0, 0.004),
		flag.point(0.06, 1.0, 0.004),
		flag.point(0.0, 1.0, 0.004),
		field.darkened(0.2),
		flag.out
	)


static func _figure(tool: SurfaceTool, flag: Flag, name: String, field: Color, ink: Color) -> void:
	match name:
		"stripes":
			for band: Vector2 in [Vector2(0.26, 0.4), Vector2(0.54, 0.66)]:
				flag.patch(tool, band.x, band.y, -1.0, 1.0, ink)
		"checker":
			for along: int in 4:
				for across: int in 2:
					if (along + across) % 2 == 0:
						var u0: float = 0.08 + 0.13 * float(along)
						var s0: float = -1.0 + float(across)
						flag.patch(tool, u0, u0 + 0.13, s0, s0 + 1.0, ink)
		"waves":
			for row: int in 3:
				var low: float = -0.72 + 0.56 * float(row)
				for step: int in 6:
					var u: float = 0.1 + 0.075 * float(step)
					var up: float = 0.16 if step % 2 == 0 else -0.16
					flag.bar(tool, Vector2(u, low - up), Vector2(u + 0.075, low + up), 0.22, ink)
		"auntie":
			flag.fan(tool, Vector2(0.27, 0.0), _round(Vector2(0.13, 0.6), 16), Color("fff7e6"))
			flag.fan(tool, Vector2(0.27, 0.0), _round(Vector2(0.075, 0.36), 14), ink, 0.012)
			flag.fan(tool, Vector2(0.28, 0.08), _round(Vector2(0.03, 0.14), 10), field, 0.02)
		"star":
			var points: PackedVector2Array = []
			for corner: int in 10:
				var angle: float = PI * 0.5 + TAU * float(corner) / 10.0
				var reach: float = 1.0 if corner % 2 == 0 else 0.42
				points.append(Vector2(cos(angle) * 0.12, sin(angle) * 0.55) * reach)
			flag.fan(tool, Vector2(0.27, 0.0), points, ink)
		"duck":
			flag.fan(tool, Vector2(0.25, -0.2), _round(Vector2(0.12, 0.38), 12), ink)
			flag.fan(tool, Vector2(0.34, 0.32), _round(Vector2(0.06, 0.25), 10), ink)
			flag.fan(
				tool,
				Vector2(0.39, 0.3),
				PackedVector2Array([Vector2(0.0, 0.08), Vector2(0.07, 0.0), Vector2(0.0, -0.1)]),
				Color("ff8c42")
			)
			flag.fan(tool, Vector2(0.35, 0.38), _round(Vector2(0.012, 0.05), 6), field, 0.02)
		"skull":
			for lean: float in [-1.0, 1.0]:
				flag.bar(tool, Vector2(0.17, -0.75 * lean), Vector2(0.4, 0.75 * lean), 0.22, ink)
			flag.fan(tool, Vector2(0.28, 0.18), _round(Vector2(0.1, 0.4), 12), ink)
			flag.patch(tool, 0.23, 0.33, -0.3, 0.0, ink)
			for eye: float in [-1.0, 1.0]:
				flag.fan(
					tool, Vector2(0.28 + eye * 0.035, 0.2), _round(Vector2(0.022, 0.1), 6), field
				)


static func _round(radii: Vector2, corners: int) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for corner: int in corners:
		var angle: float = TAU * float(corner) / float(corners)
		points.append(Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	return points


## One face of the flag: turns flag space into model space.
class Flag:
	extends RefCounted
	var origin: Vector3
	var side: float
	var out: Vector3

	func _init(at: Vector3, which: float) -> void:
		origin = at
		side = which
		out = Vector3(which, 0.0, 0.0)

	## lift: how far in front of the cloth, so figures sit on it.
	func point(u: float, s: float, lift: float) -> Vector3:
		var wave: float = sin(u * PI * 1.6) * 0.1 * u
		var x: float = wave + side * (0.01 + lift)
		var y: float = s * PennantModel.HALF * (1.0 - u * 0.97)
		return origin + Vector3(x, y, u * PennantModel.LENGTH)

	## A piece of cloth in another color between two u and two s.
	func patch(tool: SurfaceTool, u0: float, u1: float, s0: float, s1: float, color: Color) -> void:
		for step: int in 2:
			var a: float = lerpf(u0, u1, float(step) / 2.0)
			var b: float = lerpf(u0, u1, float(step + 1) / 2.0)
			MeshKit.quad(
				tool,
				point(a, s0, 0.008),
				point(b, s0, 0.008),
				point(b, s1, 0.008),
				point(a, s1, 0.008),
				color,
				out
			)

	## A shape around a center as a fan of triangles.
	func fan(
		tool: SurfaceTool,
		center: Vector2,
		offsets: PackedVector2Array,
		color: Color,
		lift: float = 0.012
	) -> void:
		var middle: Vector3 = point(center.x, center.y, lift)
		for index: int in offsets.size():
			var a: Vector2 = center + offsets[index]
			var b: Vector2 = center + offsets[(index + 1) % offsets.size()]
			MeshKit.tri(tool, middle, point(a.x, a.y, lift), point(b.x, b.y, lift), color, out)

	## A thick straight line, a bone for example.
	func bar(tool: SurfaceTool, from: Vector2, to: Vector2, thick: float, color: Color) -> void:
		var across: Vector2 = Vector2(0.0, thick * 0.5)
		MeshKit.quad(
			tool,
			point(from.x, from.y - across.y, 0.01),
			point(to.x, to.y - across.y, 0.01),
			point(to.x, to.y + across.y, 0.01),
			point(from.x, from.y + across.y, 0.01),
			color,
			out
		)
