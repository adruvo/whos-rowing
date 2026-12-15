class_name BoatLivery
extends RefCounted
## The pattern a paint draws along both sides of the hull, below the rail, so a boat in a
## paint the crew earned reads as more than a color: waves, bands, dots, stars and so on.
## Painted in the trim color into the boat's one mesh (CosmeticDefs.PAINT_PATTERNS).

const PATTERNS: PackedStringArray = [
	"plain",
	"waves",
	"bands",
	"pinstripe",
	"dots",
	"checker",
	"chevrons",
	"flakes",
	"zigzag",
	"stars",
	"rivets",
]
const GOLD: Color = Color("ffc93c")
## How far the pattern stands off the planks: in front of the seams and the scuffs.
const LIFT: float = 0.016


## sections: the hull shape as in BoatModel. Nothing for the raft (kind 4) or "plain".
static func add(
	tool: SurfaceTool,
	kind: int,
	sections: Array[Vector4],
	pattern: String,
	paint: Color,
	trim: Color
) -> void:
	if kind == 4 or pattern == "plain" or not PATTERNS.has(pattern):
		return
	var ink: Color = trim
	if absf(trim.get_luminance() - paint.get_luminance()) < 0.12:
		ink = paint.darkened(0.35) if paint.get_luminance() > 0.5 else paint.lightened(0.45)
	for index: int in sections.size() - 1:
		var a: Vector4 = sections[index]
		var b: Vector4 = sections[index + 1]
		var length: float = absf(b.x - a.x)
		var height: float = maxf(a.w, b.w) - 0.2 - minf(a.z, b.z) * 0.35
		if length < 0.3 or height < 0.15:
			continue
		# u units per v unit, so round marks stay round on long and short planks.
		var ratio: float = height / length
		for side: float in [-1.0, 1.0]:
			_draw(tool, Plank.new(a, b, side, ratio, index), pattern, ink, paint)


static func _draw(tool: SurfaceTool, at: Plank, pattern: String, ink: Color, paint: Color) -> void:
	match pattern:
		"bands":
			_strip(tool, at, 0.55, 0.64, ink)
			_strip(tool, at, 0.7, 0.75, ink)
		"pinstripe":
			_strip(tool, at, 0.77, 0.8, GOLD)
			_strip(tool, at, 0.2, 0.22, GOLD)
		"waves":
			_wave(tool, at, 0.38, 0.07, ink)
			_wave(tool, at, 0.6, 0.05, ink.lerp(paint, 0.4))
		"dots":
			for u: float in [0.25, 0.75]:
				_poly(tool, at, Vector2(u, 0.52), _round(0.13, 10), ink)
				_poly(tool, at, Vector2(u + 0.25, 0.28), _round(0.06, 8), ink)
		"checker":
			for cell: int in 8:
				var u0: float = float(cell) / 8.0
				var row: float = 0.62 if cell % 2 == 0 else 0.46
				_quad(tool, at, Vector2(u0, row), Vector2(u0 + 0.125, row + 0.16), ink)
		"chevrons":
			for u: float in [0.3, 0.7]:
				var arms: PackedVector2Array = [
					Vector2(-0.12, 0.18), Vector2(0.06, 0.0), Vector2(-0.12, -0.18)
				]
				_line(tool, at, Vector2(u, 0.5), arms, 0.07, ink)
		"flakes":
			for u: float in [0.3, 0.72]:
				for arm: int in 3:
					var angle: float = PI * float(arm) / 3.0
					var reach: Vector2 = Vector2(cos(angle), sin(angle)) * 0.16
					var bar: PackedVector2Array = [-reach, reach]
					_line(tool, at, Vector2(u, 0.5), bar, 0.035, ink)
		"zigzag":
			var bolt: PackedVector2Array = []
			for step: int in 5:
				bolt.append(Vector2(float(step) * 0.25 - 0.5, 0.13 if step % 2 == 0 else -0.13))
			_line(tool, at, Vector2(0.5, 0.48), bolt, 0.07, ink)
		"stars":
			for u: float in [0.3, 0.75]:
				_poly(tool, at, Vector2(u, 0.5 + (0.08 if u > 0.5 else -0.05)), _star(0.16), ink)
		"rivets":
			for rivet: int in 6:
				var u: float = (float(rivet) + 0.5) / 6.0
				for v: float in [0.14, 0.86]:
					_poly(tool, at, Vector2(u, v), _round(0.035, 6), ink.darkened(0.2))
			_strip(tool, at, 0.84, 0.88, ink)


## A band along the whole plank between two heights.
static func _strip(tool: SurfaceTool, at: Plank, low: float, high: float, color: Color) -> void:
	_quad(tool, at, Vector2(0.0, low), Vector2(1.0, high), color)


static func _quad(tool: SurfaceTool, at: Plank, low: Vector2, high: Vector2, color: Color) -> void:
	MeshKit.quad(
		tool,
		at.point(Vector2(low.x, low.y)),
		at.point(Vector2(high.x, low.y)),
		at.point(Vector2(high.x, high.y)),
		at.point(Vector2(low.x, high.y)),
		color,
		at.out
	)


## A wavy band: phase runs on from plank to plank.
static func _wave(tool: SurfaceTool, at: Plank, middle: float, thick: float, color: Color) -> void:
	var steps: int = 8
	for step: int in steps:
		var u0: float = float(step) / float(steps)
		var u1: float = float(step + 1) / float(steps)
		var v0: float = middle + 0.08 * sin((float(at.index) + u0) * TAU)
		var v1: float = middle + 0.08 * sin((float(at.index) + u1) * TAU)
		MeshKit.quad(
			tool,
			at.point(Vector2(u0, v0 - thick * 0.5)),
			at.point(Vector2(u1, v1 - thick * 0.5)),
			at.point(Vector2(u1, v1 + thick * 0.5)),
			at.point(Vector2(u0, v0 + thick * 0.5)),
			color,
			at.out
		)


## A shape around a center, as a fan; offsets in units of the hull's height.
static func _poly(
	tool: SurfaceTool, at: Plank, center: Vector2, offsets: PackedVector2Array, color: Color
) -> void:
	var middle: Vector3 = at.point(center)
	for index: int in offsets.size():
		var next: Vector2 = offsets[(index + 1) % offsets.size()]
		MeshKit.tri(
			tool,
			middle,
			at.point(center + at.squeeze(offsets[index])),
			at.point(center + at.squeeze(next)),
			color,
			at.out
		)


## A thick line through points given as offsets from a center.
static func _line(
	tool: SurfaceTool,
	at: Plank,
	center: Vector2,
	points: PackedVector2Array,
	thick: float,
	color: Color
) -> void:
	for index: int in points.size() - 1:
		var from: Vector2 = points[index]
		var to: Vector2 = points[index + 1]
		var across: Vector2 = (to - from).orthogonal().normalized() * thick * 0.5
		MeshKit.quad(
			tool,
			at.point(center + at.squeeze(from - across)),
			at.point(center + at.squeeze(to - across)),
			at.point(center + at.squeeze(to + across)),
			at.point(center + at.squeeze(from + across)),
			color,
			at.out
		)


static func _round(radius: float, corners: int) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for corner: int in corners:
		var angle: float = TAU * float(corner) / float(corners)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


static func _star(radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for corner: int in 10:
		var angle: float = PI * 0.5 + TAU * float(corner) / 10.0
		var reach: float = radius if corner % 2 == 0 else radius * 0.42
		points.append(Vector2(cos(angle), sin(angle)) * reach)
	return points


## One side of one plank between two hull sections.
class Plank:
	extends RefCounted
	var a: Vector4
	var b: Vector4
	var side: float
	var ratio: float
	var index: int
	var out: Vector3

	func _init(from: Vector4, to: Vector4, which: float, aspect: float, number: int) -> void:
		a = from
		b = to
		side = which
		ratio = aspect
		index = number
		out = Vector3(which, 0.0, 0.0)

	## u along the plank, v from the chine to below the rail.
	func point(uv: Vector2) -> Vector3:
		var u: float = clampf(uv.x, 0.0, 1.0)
		var v: float = clampf(uv.y, 0.02, 0.98)
		return BoatTrim.side_point(a, b, side, u, v) + out * BoatLivery.LIFT

	## An offset in height units turned into plank units.
	func squeeze(offset: Vector2) -> Vector2:
		return Vector2(offset.x * ratio, offset.y)
