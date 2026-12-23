class_name MeshKit
extends RefCounted
## Helpers for building vertex colored meshes in code: soft edged boxes, round poles, blobs
## and stones. Every triangle gets its own winding, turned to the side of a hint, so the order
## of the corners never matters.

const SOLID: Shader = preload("res://src/game/solid.gdshader")
## The widest bevel of a box (m) and its share of the thinnest side.
const BEVEL: float = 0.035
const BEVEL_SHARE: float = 0.22
const BOX_FACES: int = 6

## Points of a unit ball per (sides, rings): thousands of blobs are cut from a few balls.
static var _balls: Dictionary[Vector2i, PackedVector3Array] = {}
## The template of a box: a way out per face, where its corners begin, and the corners.
static var _box_ways: PackedVector3Array = PackedVector3Array()
static var _box_from: PackedInt32Array = PackedInt32Array()
static var _box_sides: PackedVector3Array = PackedVector3Array()
static var _box_outs: PackedVector3Array = PackedVector3Array()
static var _kept: Dictionary[String, ArrayMesh] = {}
static var _shared: StandardMaterial3D
static var _solid: ShaderMaterial


static func begin() -> SurfaceTool:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## The material of almost everything: grain, gloss, light along the edges (solid.gdshader).
static func solid() -> ShaderMaterial:
	if _solid == null:
		_solid = ShaderMaterial.new()
		_solid.shader = SOLID
		_solid.set_shader_parameter("grain_map", Look.GRAIN)
	return _solid


## A color that shines: 0 matt like cloth, 1 like fresh varnish. Kept in the alpha.
static func glossy(color: Color, amount: float) -> Color:
	return Color(color, 1.0 - amount)


## A plain material with the colors of the vertices, for things that are lit or
## see-through in their own way.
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
		mesh.surface_set_material(0, solid())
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


## A part that is needed again and again (the crew of every leg): built the first time, afterwards
## only a new instance of the same mesh. key: everything its look depends on. build gets the tool.
static func kept(key: Array, build: Callable, shadows: bool = true) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	var name_of: String = str(key)
	if not _kept.has(name_of):
		var tool: SurfaceTool = begin()
		build.call(tool)
		_kept[name_of] = commit(tool)
	node.mesh = _kept[name_of]
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	# The tool keeps color and normal until told otherwise.
	tool.set_color(color)
	tool.set_normal(normal)
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)


static func quad(
	tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, hint: Vector3
) -> void:
	tri(tool, a, b, c, color, hint)
	tri(tool, a, c, d, color, hint)


## A box with bevelled edges that catch the light.
static func box(
	tool: SurfaceTool,
	center: Vector3,
	size: Vector3,
	color: Color,
	basis: Basis = Basis.IDENTITY,
	top_color: Color = Color(0.0, 0.0, 0.0, 0.0)
) -> void:
	if _is_plain(basis):
		_box_fast(tool, center, size, color, basis, top_color)
		return
	var half: Vector3 = size * 0.5
	var least: float = minf(half.x, minf(half.y, half.z)) * 2.0
	var cut: float = minf(BEVEL, least * BEVEL_SHARE) if least >= 0.05 else 0.0
	var lit: Color = Color(color.lightened(0.10), color.a)
	for axis: int in 3:
		for way: float in [-1.0, 1.0]:
			var out: Vector3 = Vector3.ZERO
			out[axis] = way
			var u: Vector3 = Vector3.ZERO
			u[(axis + 1) % 3] = half[(axis + 1) % 3] - cut
			var v: Vector3 = Vector3.ZERO
			v[(axis + 2) % 3] = half[(axis + 2) % 3] - cut
			var middle: Vector3 = out * half[axis]
			var tint: Color = color
			if axis == 1 and way > 0.0 and top_color.a > 0.0:
				tint = top_color
			elif axis == 1 and way < 0.0:
				# Cheap baked shading so boxes read even in flat light.
				tint = Color(color.darkened(0.25), color.a)
			quad(
				tool,
				center + basis * (middle - u - v),
				center + basis * (middle + u - v),
				center + basis * (middle + u + v),
				center + basis * (middle - u + v),
				tint,
				basis * out
			)
	if cut <= 0.0:
		return
	# Twelve edges, then eight corners.
	for axis: int in 3:
		var one: int = (axis + 1) % 3
		var two: int = (axis + 2) % 3
		for a: float in [-1.0, 1.0]:
			for b: float in [-1.0, 1.0]:
				var corner_a: Vector3 = Vector3.ZERO
				corner_a[one] = a * half[one]
				corner_a[two] = b * (half[two] - cut)
				var corner_b: Vector3 = Vector3.ZERO
				corner_b[one] = a * (half[one] - cut)
				corner_b[two] = b * half[two]
				var run: Vector3 = Vector3.ZERO
				run[axis] = half[axis] - cut
				var out: Vector3 = Vector3.ZERO
				out[one] = a
				out[two] = b
				quad(
					tool,
					center + basis * (corner_a - run),
					center + basis * (corner_a + run),
					center + basis * (corner_b + run),
					center + basis * (corner_b - run),
					lit,
					basis * out
				)
	for index: int in 8:
		var way: Vector3 = Vector3(
			-1.0 if index & 1 == 0 else 1.0,
			-1.0 if index & 2 == 0 else 1.0,
			-1.0 if index & 4 == 0 else 1.0
		)
		var tip: Vector3 = way * (half - Vector3.ONE * cut)
		tri(
			tool,
			center + basis * (tip + Vector3(way.x * cut, 0.0, 0.0)),
			center + basis * (tip + Vector3(0.0, way.y * cut, 0.0)),
			center + basis * (tip + Vector3(0.0, 0.0, way.z * cut)),
			lit,
			basis * way
		)


## Turned but not stretched or mirrored: the normals of a box turn along with it.
static func _is_plain(basis: Basis) -> bool:
	return basis == Basis.IDENTITY or (basis.is_conformal() and basis.determinant() > 0.0)


## The same box out of a template: where every corner lies on a box of any size is always the
## same, so it is worked out once.
static func _box_fast(
	tool: SurfaceTool, center: Vector3, size: Vector3, color: Color, basis: Basis, top_color: Color
) -> void:
	var half: Vector3 = size * 0.5
	var least: float = minf(half.x, minf(half.y, half.z)) * 2.0
	var cut: float = minf(BEVEL, least * BEVEL_SHARE) if least >= 0.05 else 0.0
	if _box_ways.is_empty():
		_plan_box()
	var inner: Vector3 = half - Vector3.ONE * cut
	var faces: int = _box_ways.size() if cut > 0.0 else BOX_FACES
	var shade: Color = Color(color.darkened(0.25), color.a)
	var lit: Color = Color(color.lightened(0.10), color.a)
	for face: int in faces:
		var way: Vector3 = _box_ways[face]
		if face >= BOX_FACES:
			if face == BOX_FACES:
				tool.set_color(lit)
		else:
			if way.y < 0.0:
				# Cheap baked shading so boxes read even in flat light.
				tool.set_color(shade)
			elif way.y > 0.0 and top_color.a > 0.0:
				tool.set_color(top_color)
			else:
				tool.set_color(color)
		tool.set_normal((basis * way).normalized())
		for index: int in range(_box_from[face], _box_from[face + 1]):
			tool.add_vertex(center + basis * (_box_sides[index] * inner + _box_outs[index] * cut))


## Six faces, twelve edges, eight corners. A corner of a face: the inner box (sides) plus the
## bevel (outs), both as signs.
static func _plan_box() -> void:
	var shapes: Array[PackedVector3Array] = []
	for axis: int in 3:
		for way: float in [-1.0, 1.0]:
			var out: Vector3 = Vector3.ZERO
			out[axis] = way
			var u: Vector3 = Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v: Vector3 = Vector3.ZERO
			v[(axis + 2) % 3] = 1.0
			_box_ways.append(out)
			shapes.append([out - u - v, out, out + u - v, out, out + u + v, out, out - u + v, out])
	for axis: int in 3:
		for a: float in [-1.0, 1.0]:
			for b: float in [-1.0, 1.0]:
				var one: Vector3 = Vector3.ZERO
				one[(axis + 1) % 3] = a
				var two: Vector3 = Vector3.ZERO
				two[(axis + 2) % 3] = b
				var run: Vector3 = Vector3.ZERO
				run[axis] = 1.0
				var edge: Vector3 = one + two
				_box_ways.append(edge)
				shapes.append([edge - run, one, edge + run, one, edge + run, two, edge - run, two])
	for index: int in 8:
		var way: Vector3 = Vector3(
			-1.0 if index & 1 == 0 else 1.0,
			-1.0 if index & 2 == 0 else 1.0,
			-1.0 if index & 4 == 0 else 1.0
		)
		_box_ways.append(way)
		shapes.append(
			[way, Vector3(way.x, 0, 0), way, Vector3(0, way.y, 0), way, Vector3(0, 0, way.z)]
		)
	_box_from.append(0)
	for face: int in shapes.size():
		var shape: PackedVector3Array = shapes[face]
		for third: int in range(2, shape.size() / 2):
			var corners: PackedInt32Array = [0, third - 1, third]
			var places: Array[Vector3] = []
			for corner: int in corners:
				places.append(shape[corner * 2] * 2.0 + shape[corner * 2 + 1])
			var normal: Vector3 = (places[1] - places[0]).cross(places[2] - places[0])
			# Front faces are clockwise, as in tri.
			if normal.dot(_box_ways[face]) >= 0.0:
				corners = [0, third, third - 1]
			for corner: int in corners:
				_box_sides.append(shape[corner * 2])
				_box_outs.append(shape[corner * 2 + 1])
		_box_from.append(_box_sides.size())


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
		var shade: Color = Color(color.darkened(0.12 * (0.5 - 0.5 * out.x)), color.a)
		if radius_top > 0.001:
			_side(
				tool,
				[
					base + dir_a * radius_bottom,
					base + dir_b * radius_bottom,
					top + dir_b * radius_top,
					top + dir_a * radius_top
				],
				[dir_a, dir_b],
				shade,
				sides > 5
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


## One side of a pole: its two edges have their own normals when it is round, so a pole with
## few sides still looks turned on a lathe.
static func _side(
	tool: SurfaceTool, corners: Array[Vector3], ways: Array[Vector3], color: Color, smooth: bool
) -> void:
	if not smooth:
		quad(tool, corners[0], corners[1], corners[2], corners[3], color, ways[0] + ways[1])
		return
	var normals: Array[Vector3] = [ways[0], ways[1], ways[1], ways[0]]
	var turned: bool = (
		(corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(ways[0] + ways[1]) > 0.0
	)
	var order: PackedInt32Array = [0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]
	tool.set_color(color)
	for index: int in order:
		tool.set_normal(normals[index])
		tool.add_vertex(corners[index])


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
		_side(
			tool,
			[
				start + dir_a * radii.x,
				start + dir_b * radii.x,
				end + dir_b * radii.y,
				end + dir_a * radii.y
			],
			[dir_a, dir_b],
			color,
			true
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
	var ball: PackedVector3Array = _ball(sides, rings)
	var row: int = sides + 1
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	points.resize(ball.size())
	normals.resize(ball.size())
	colors.resize(ball.size())
	for index: int in ball.size():
		var unit: Vector3 = ball[index]
		var normal: Vector3 = (basis * (unit / radii)).normalized()
		points[index] = center + basis * (unit * radii)
		normals[index] = normal
		colors[index] = Color(color.darkened(0.14 * clampf(-normal.y, 0.0, 1.0)), color.a)
	for ring: int in rings:
		for side: int in sides:
			var one: int = ring * row + side
			for index: int in [one, one + row + 1, one + 1, one, one + row, one + row + 1]:
				tool.set_color(colors[index])
				tool.set_normal(normals[index])
				tool.add_vertex(points[index])


static func _ball(sides: int, rings: int) -> PackedVector3Array:
	var key: Vector2i = Vector2i(sides, rings)
	if _balls.has(key):
		return _balls[key]
	var points: PackedVector3Array = PackedVector3Array()
	for ring: int in rings + 1:
		for side: int in sides + 1:
			var around: float = TAU * float(side) / float(sides)
			var down: float = PI * float(ring) / float(rings)
			points.append(Vector3(sin(down) * cos(around), cos(down), sin(down) * sin(around)))
	_balls[key] = points
	return points


## A weathered rock around the origin with radius about 1, shaped by a seed: a ball with
## flat cuts and lumps, standing well below the origin so clear water shows its foot.
static func rock(
	tool: SurfaceTool,
	seed_value: int,
	color: Color,
	foot: float = -1.6,
	sides: int = 20,
	rings: int = 13
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var cuts: Array[Plane] = []
	for cut: int in 9:
		var way: Vector3 = Vector3(rng.randfn(), rng.randfn() * 0.7 + 0.25, rng.randfn())
		cuts.append(Plane(way.normalized(), rng.randf_range(0.70, 0.98)))
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.1
	var points: PackedVector3Array = PackedVector3Array()
	for ring: int in rings + 1:
		for side: int in sides:
			var around: float = TAU * float(side) / float(sides)
			var down: float = PI * float(ring) / float(rings)
			var way: Vector3 = Vector3(sin(down) * cos(around), cos(down), sin(down) * sin(around))
			var far: float = 1.12
			for plane: Plane in cuts:
				var facing: float = way.dot(plane.normal)
				if facing > 0.05:
					far = minf(far, plane.d / facing)
			far *= 1.0 + noise.get_noise_3dv(way * 1.6) * 0.16
			var point: Vector3 = way * far
			point.y = point.y * 0.95 + 0.12 if way.y > -0.1 else point.y * absf(foot)
			points.append(point)
	var normals: PackedVector3Array = PackedVector3Array()
	for index: int in points.size():
		normals.append(_rock_normal(points, index, sides, rings))
	tool.set_color(color)
	for ring: int in rings:
		for side: int in sides:
			var next: int = (side + 1) % sides
			var corners: PackedInt32Array = [
				ring * sides + side,
				ring * sides + next,
				(ring + 1) * sides + next,
				(ring + 1) * sides + side
			]
			for index: int in [0, 2, 1, 0, 3, 2]:
				tool.set_normal(normals[corners[index]])
				tool.add_vertex(points[corners[index]])


## A block that broke off a cliff: about 2 m long before scaling, flat faces, sharp edges.
static func shard(tool: SurfaceTool, seed_value: int, color: Color) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	# Three pairs of cuts make a crooked box, the others take corners off.
	var cuts: Array[Plane] = []
	for axis: int in 3:
		for way: float in [-1.0, 1.0]:
			var normal: Vector3 = Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.13
			normal[axis] += way
			var far: float = [0.95, 0.62, 0.72][axis]
			cuts.append(Plane(normal.normalized(), far * rng.randf_range(0.88, 1.1)))
	for corner: int in 4:
		var normal: Vector3 = Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		cuts.append(Plane(normal, rng.randf_range(0.72, 0.9)))
	var hull: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	hull.points = Geometry3D.compute_convex_mesh_points(cuts)
	for plane: Plane in cuts:
		var face: PackedVector3Array = PackedVector3Array()
		var middle: Vector3 = Vector3.ZERO
		for point: Vector3 in hull.points:
			if absf(plane.distance_to(point)) < 0.002:
				face.append(point)
				middle += point
		if face.size() < 3:
			continue
		middle /= float(face.size())
		var side: Vector3 = (face[0] - middle).normalized()
		var up: Vector3 = plane.normal.cross(side)
		var ring: Array = Array(face)
		ring.sort_custom(
			func(a: Vector3, b: Vector3) -> bool:
				return (
					atan2((a - middle).dot(up), (a - middle).dot(side))
					< atan2((b - middle).dot(up), (b - middle).dot(side))
				)
		)
		var tone: Color = color.darkened(rng.randf() * 0.14)
		for index: int in ring.size():
			var one: Vector3 = ring[index]
			var two: Vector3 = ring[(index + 1) % ring.size()]
			for point: Vector3 in [middle, two, one]:
				tool.set_color(tone)
				tool.set_normal(plane.normal)
				tool.add_vertex(point)


static func _rock_normal(points: PackedVector3Array, index: int, sides: int, rings: int) -> Vector3:
	var ring: int = index / sides
	var side: int = index % sides
	if ring == 0 or ring == rings:
		return Vector3.UP if ring == 0 else Vector3.DOWN
	var left: Vector3 = points[ring * sides + (side + sides - 1) % sides]
	var right: Vector3 = points[ring * sides + (side + 1) % sides]
	var above: Vector3 = points[(ring - 1) * sides + side]
	var below: Vector3 = points[(ring + 1) * sides + side]
	var normal: Vector3 = (right - left).cross(above - below).normalized()
	return normal if normal.dot(points[index]) > 0.0 else -normal
