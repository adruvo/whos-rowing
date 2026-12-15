class_name HatKit
extends RefCounted
## Shapes the hats are made of: bands, brims, rings of little things, sticks.


## An open band around the Y axis, no lids: a brim's turned up edge, a ribbon, a cuff.
static func tube(
	tool: SurfaceTool,
	base: Vector3,
	radii: Vector2,
	height: float,
	color: Color,
	sides: int = 16,
	shade: bool = true
) -> void:
	for side: int in sides:
		var angle_a: float = TAU * float(side) / float(sides)
		var angle_b: float = TAU * float(side + 1) / float(sides)
		var dir_a: Vector3 = Vector3(cos(angle_a), 0.0, sin(angle_a))
		var dir_b: Vector3 = Vector3(cos(angle_b), 0.0, sin(angle_b))
		var out: Vector3 = (dir_a + dir_b).normalized()
		var tint: Color = color.darkened(0.1 * (0.5 - 0.5 * out.x)) if shade else color
		MeshKit.quad(
			tool,
			base + dir_a * radii.x,
			base + dir_b * radii.x,
			base + dir_b * radii.y + Vector3.UP * height,
			base + dir_a * radii.y + Vector3.UP * height,
			tint,
			out
		)


## A flat brim with a thickness and a lighter edge that catches the light.
static func brim(
	tool: SurfaceTool, base: Vector3, radius: float, color: Color, curl: float = 0.0
) -> void:
	MeshKit.prism(tool, base, radius, radius * 0.985, 0.03, 20, color)
	tube(tool, base + Vector3(0.0, 0.03, 0.0), Vector2(radius * 0.985, radius + curl), curl, color)
	tube(
		tool, base + Vector3(0.0, -0.005, 0.0), Vector2(radius, radius), 0.012, color.lightened(0.2)
	)


## Little round things in a ring: stitches, rivets, pom-poms, jewels.
static func ring_of(
	tool: SurfaceTool,
	center: Vector3,
	radius: float,
	count: int,
	size: Vector3,
	color: Color,
	turn: float = 0.0
) -> void:
	for index: int in count:
		var angle: float = turn + TAU * float(index) / float(count)
		var at: Vector3 = center + Vector3(cos(angle), 0.0, sin(angle)) * radius
		MeshKit.blob(tool, at, size, color, Basis(Vector3.UP, -angle), 6, 4)


## A round pole from one point to another.
static func stick(
	tool: SurfaceTool, from: Vector3, to: Vector3, radius: float, color: Color
) -> void:
	var way: Vector3 = to - from
	if way.length() < 0.001:
		return
	var turn: Quaternion = Quaternion(Vector3.UP, way.normalized())
	MeshKit.prism_along(tool, from, Basis(turn), Vector2(radius, radius * 0.9), way.length(), color)
