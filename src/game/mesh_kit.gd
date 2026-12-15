class_name MeshKit
extends RefCounted
## Helpers for building flat shaded, vertex colored low-poly meshes in code.
## Every triangle gets its own normal and winding, turned to the side of a hint, so the
## order of the corners never matters.

static var _shared: StandardMaterial3D


static func begin() -> SurfaceTool:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## The one material all vertex colored meshes share.
static func material() -> StandardMaterial3D:
	if _shared == null:
		_shared = StandardMaterial3D.new()
		_shared.vertex_color_use_as_albedo = true
		# The palette is written in sRGB. Read as linear it washes out to near white.
		_shared.vertex_color_is_srgb = true
		_shared.roughness = 0.95
		_shared.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _shared


static func commit(tool: SurfaceTool) -> ArrayMesh:
	var mesh: ArrayMesh = tool.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material())
	return mesh


static func instance(tool: SurfaceTool, shadows: bool = true) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = commit(tool)
	node.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	return node


## hint: a direction the face should look at (for example away from the shape's center).
static func tri(
	tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, hint: Vector3
) -> void:
	var normal: Vector3 = (b - a).cross(c - a).normalized()
	# Front faces are clockwise. The renderer turns the normal of a back face around, so a
	# wrong order would light the triangle from the wrong side.
	if normal.dot(hint) < 0.0:
		normal = -normal
	else:
		var swap: Vector3 = b
		b = c
		c = swap
	tool.set_color(color)
	tool.set_normal(normal)
	tool.add_vertex(a)
	tool.set_color(color)
	tool.set_normal(normal)
	tool.add_vertex(b)
	tool.set_color(color)
	tool.set_normal(normal)
	tool.add_vertex(c)


static func quad(
	tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, hint: Vector3
) -> void:
	tri(tool, a, b, c, color, hint)
	tri(tool, a, c, d, color, hint)


static func box(
	tool: SurfaceTool,
	center: Vector3,
	size: Vector3,
	color: Color,
	basis: Basis = Basis.IDENTITY,
	top_color: Color = Color(0.0, 0.0, 0.0, 0.0)
) -> void:
	var half: Vector3 = size * 0.5
	var corners: Array[Vector3] = []
	for index: int in 8:
		var corner: Vector3 = Vector3(
			-half.x if index & 1 == 0 else half.x,
			-half.y if index & 2 == 0 else half.y,
			-half.z if index & 4 == 0 else half.z
		)
		corners.append(center + basis * corner)
	var faces: Array[PackedInt32Array] = [
		[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]
	]
	var hints: Array[Vector3] = [
		Vector3.FORWARD, Vector3.BACK, Vector3.DOWN, Vector3.UP, Vector3.LEFT, Vector3.RIGHT
	]
	for face: int in 6:
		var ids: PackedInt32Array = faces[face]
		var tint: Color = top_color if face == 3 and top_color.a > 0.0 else color
		# Cheap baked shading so boxes read even in flat light.
		if face == 2:
			tint = tint.darkened(0.25)
		quad(
			tool,
			corners[ids[0]],
			corners[ids[1]],
			corners[ids[2]],
			corners[ids[3]],
			tint,
			basis * hints[face]
		)


## A cone, cylinder or anything between, standing on base along +Y.
static func prism(
	tool: SurfaceTool,
	base: Vector3,
	radius_bottom: float,
	radius_top: float,
	height: float,
	sides: int,
	color: Color,
	turn: float = 0.0
) -> void:
	var top: Vector3 = base + Vector3(0.0, height, 0.0)
	for side: int in sides:
		var angle_a: float = turn + TAU * float(side) / float(sides)
		var angle_b: float = turn + TAU * float(side + 1) / float(sides)
		var dir_a: Vector3 = Vector3(cos(angle_a), 0.0, sin(angle_a))
		var dir_b: Vector3 = Vector3(cos(angle_b), 0.0, sin(angle_b))
		var out: Vector3 = (dir_a + dir_b).normalized()
		var shade: Color = color.darkened(0.12 * (0.5 - 0.5 * out.x))
		if radius_top > 0.001:
			quad(
				tool,
				base + dir_a * radius_bottom,
				base + dir_b * radius_bottom,
				top + dir_b * radius_top,
				top + dir_a * radius_top,
				shade,
				out
			)
			tri(tool, top, top + dir_a * radius_top, top + dir_b * radius_top, color, Vector3.UP)
		else:
			tri(tool, base + dir_a * radius_bottom, base + dir_b * radius_bottom, top, shade, out)
		tri(
			tool,
			base,
			base + dir_a * radius_bottom,
			base + dir_b * radius_bottom,
			color.darkened(0.3),
			Vector3.DOWN
		)


## A round pole that starts at a point and runs along the Y axis of a basis.
## radii: at the start and at the end.
static func prism_along(
	tool: SurfaceTool, start: Vector3, basis: Basis, radii: Vector2, height: float, color: Color
) -> void:
	var sides: int = 8
	var end: Vector3 = start + basis.y * height
	for side: int in sides:
		var angle_a: float = TAU * float(side) / float(sides)
		var angle_b: float = TAU * float(side + 1) / float(sides)
		var dir_a: Vector3 = basis.x * cos(angle_a) + basis.z * sin(angle_a)
		var dir_b: Vector3 = basis.x * cos(angle_b) + basis.z * sin(angle_b)
		quad(
			tool,
			start + dir_a * radii.x,
			start + dir_b * radii.x,
			end + dir_b * radii.y,
			end + dir_a * radii.y,
			color,
			dir_a + dir_b
		)
		tri(tool, end, end + dir_a * radii.y, end + dir_b * radii.y, color, basis.y)
		tri(tool, start, start + dir_a * radii.x, start + dir_b * radii.x, color, -basis.y)


## A smooth, round shape: an ellipsoid with the given radii. Darker below, so it reads
## as round in flat light too.
static func blob(
	tool: SurfaceTool,
	center: Vector3,
	radii: Vector3,
	color: Color,
	basis: Basis = Basis.IDENTITY,
	sides: int = 14,
	rings: int = 9
) -> void:
	for ring: int in rings:
		for side: int in sides:
			var corners: Array[Vector2] = [
				Vector2(side, ring),
				Vector2(side + 1, ring + 1),
				Vector2(side + 1, ring),
				Vector2(side, ring),
				Vector2(side, ring + 1),
				Vector2(side + 1, ring + 1),
			]
			for corner: Vector2 in corners:
				var around: float = TAU * corner.x / float(sides)
				var down: float = PI * corner.y / float(rings)
				var unit: Vector3 = Vector3(
					sin(down) * cos(around), cos(down), sin(down) * sin(around)
				)
				var normal: Vector3 = (basis * (unit / radii)).normalized()
				tool.set_color(color.darkened(0.14 * clampf(-normal.y, 0.0, 1.0)))
				tool.set_normal(normal)
				tool.add_vertex(center + basis * (unit * radii))


## A lumpy rock around the origin with radius about 1, shaped by a seed. The lowest ring is
## dark and wet; top: the color of moss or snow on the cap, transparent for bare stone.
static func rock(
	tool: SurfaceTool, seed_value: int, color: Color, top: Color = Color(0.0, 0.0, 0.0, 0.0)
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var rings: int = 3
	var sides: int = 7
	var points: Array[Vector3] = []
	for ring: int in rings + 1:
		var lift: float = float(ring) / float(rings)
		var radius: float = lerpf(1.15, 0.35, lift * lift)
		for side: int in sides:
			var angle: float = TAU * float(side) / float(sides) + float(ring) * 0.4
			var wobble: float = rng.randf_range(0.82, 1.15)
			points.append(
				Vector3(
					cos(angle) * radius * wobble, lift * 1.25 - 0.3, sin(angle) * radius * wobble
				)
			)
	for ring: int in rings:
		for side: int in sides:
			var a: Vector3 = points[ring * sides + side]
			var b: Vector3 = points[ring * sides + (side + 1) % sides]
			var c: Vector3 = points[(ring + 1) * sides + (side + 1) % sides]
			var d: Vector3 = points[(ring + 1) * sides + side]
			var shade: Color = color.lightened(0.1 * float(ring)).darkened(rng.randf() * 0.08)
			if ring == 0:
				shade = shade.darkened(0.28)
			elif ring == rings - 1 and top.a > 0.0 and side % 3 != 1:
				shade = shade.lerp(top, 0.55)
			tri(tool, a, b, c, shade, a + b + c)
			tri(tool, a, c, d, shade.darkened(0.05), a + c + d)
	var cap: Vector3 = Vector3(0.0, 1.05, 0.0)
	for side: int in sides:
		var a: Vector3 = points[rings * sides + side]
		var b: Vector3 = points[rings * sides + (side + 1) % sides]
		var crown: Color = color.lightened(0.28) if top.a <= 0.0 else top
		tri(tool, a, b, cap, crown, Vector3.UP)
