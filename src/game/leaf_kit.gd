class_name LeafKit
extends RefCounted
## Builds plants from cards of leaves around a core (leaves.gdshader): trees, bushes, grass
## and reeds. Every kind of plant is one mesh with one surface, made once and drawn many times.

enum Card { LEAVES, NEEDLES, WILLOW, GRASS }
enum Plant { PINE, OAK, BIRCH, POPLAR, WILLOW, DEAD, BUSH, GRASS, REED, FERN, FAR_PINE, FAR_OAK }

## How fine a plant is built: up close, the same on the low level, and the light ones that
## take over at a distance.
enum Detail { FULL, THIN, FAR, FAR_THIN }

const SHADER: Shader = preload("res://src/game/leaves.gdshader")
const BARK: float = 0.0
const CORE: float = 0.5
const LEAF: float = 1.0
## Per Detail: part of the cards that is drawn, and how much bigger they are to close the gaps.
const SHARES: PackedFloat32Array = [1.0, 0.5, 0.34, 0.2]
const GROWTH: PackedFloat32Array = [1.0, 1.3, 1.5, 1.75]
## Per Detail: part of the sides of trunks and cores.
const SIDES: PackedFloat32Array = [1.0, 0.72, 0.6, 0.5]

## Plant times 4 plus the Detail.
static var _meshes: Dictionary[int, ArrayMesh] = {}

var _tool: SurfaceTool = SurfaceTool.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _detail: Detail = Detail.FULL
var _share: float = 1.0


## far: the light version for things some way off.
static func mesh(plant: Plant, far: bool = false) -> ArrayMesh:
	var detail: Detail = Detail.THIN if Look.is_low() else Detail.FULL
	if far:
		detail = Detail.FAR_THIN if Look.is_low() else Detail.FAR
	var key: int = plant * 4 + detail
	if not _meshes.has(key):
		var kit: LeafKit = LeafKit.new()
		kit._detail = detail
		kit._share = SHARES[detail]
		_meshes[key] = kit._build(plant)
	return _meshes[key]


## The material of all plants of a leg. snow: 1 on Icebell Inlet.
static func material(snow: float) -> ShaderMaterial:
	var paint: ShaderMaterial = Look.paint(SHADER)
	paint.set_shader_parameter("leaf_map", Look.LEAVES)
	paint.set_shader_parameter("grain_map", Look.GRAIN)
	paint.set_shader_parameter("snow", snow)
	paint.set_shader_parameter("wind", 0.15 if Juice.reduced_motion else 1.0)
	return paint


func _build(plant: Plant) -> ArrayMesh:
	_rng.seed = 100 + plant
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match plant:
		Plant.PINE:
			_pine()
		Plant.OAK:
			_oak()
		Plant.BIRCH:
			_birch()
		Plant.POPLAR:
			_poplar()
		Plant.WILLOW:
			_willow()
		Plant.DEAD:
			_dead()
		Plant.BUSH:
			_crown(Vector3(0.0, 0.42, 0.0), Vector3(0.72, 0.5, 0.68), 26, 0.62)
			_crown(Vector3(0.55, 0.3, 0.25), Vector3(0.45, 0.34, 0.42), 12, 0.5)
		Plant.GRASS:
			_blades(5, 0.62, 0.5, 0.16)
		Plant.REED:
			_reed()
		Plant.FERN:
			for frond: int in 7:
				var turn: float = TAU * float(frond) / 7.0
				_branch(Vector3(0.0, 0.12, 0.0), turn, 0.62, 0.25, 0.42, 0.95)
		Plant.FAR_PINE:
			_far_pine()
		Plant.FAR_OAK:
			_core(Vector3(0.0, 2.6, 0.0), Vector3(1.9, 1.7, 1.9), 0.95, 8, 5)
			_core(Vector3(1.0, 2.1, 0.5), Vector3(1.2, 1.1, 1.2), 0.85, 7, 4)
			_core(Vector3(-0.9, 2.2, -0.4), Vector3(1.3, 1.2, 1.2), 0.9, 7, 4)
	return _tool.commit()


func _pine() -> void:
	_trunk(
		PackedVector3Array([Vector3.ZERO, Vector3(0.05, 2.4, 0.0), Vector3(0.0, 5.2, 0.0)]), 0.26
	)
	var tiers: int = 8 if _share > 0.4 else 5
	var wider: float = 1.0 if _share > 0.4 else 1.6
	for tier: int in tiers:
		var part: float = float(tier) / float(tiers - 1)
		var y: float = lerpf(1.3, 5.3, part)
		var wide: float = lerpf(1.85, 0.38, pow(part, 0.85))
		var count: int = roundi(lerpf(9.0, 5.0, part) / (1.0 if _share > 0.6 else 1.35 * wider))
		for branch: int in count:
			var turn: float = TAU * (float(branch) + 0.5 * float(tier % 2)) / float(count)
			turn += _rng.randf_range(-0.16, 0.16)
			var long: float = wide * _rng.randf_range(0.86, 1.12)
			_branch(Vector3(0.0, y, 0.0), turn, long, -0.42 * long, long * wider, 0.72 + 0.3 * part)
	_cone(Vector3(0.0, 1.05, 0.0), 1.15, 4.3, 0.42)
	# The top shoot.
	_card(Vector3(0.0, 5.45, 0.0), Basis(Vector3.RIGHT, PI), 0.6, Card.NEEDLES, Vector3.UP, 1.05)
	_card(
		Vector3(0.0, 5.45, 0.0),
		Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, PI),
		0.6,
		Card.NEEDLES,
		Vector3.UP,
		1.05
	)


func _far_pine() -> void:
	for tier: int in 4:
		var part: float = float(tier) / 3.0
		_cone(
			Vector3(0.0, 0.7 + part * 3.1, 0.0),
			lerpf(1.7, 0.7, part),
			lerpf(2.3, 1.7, part),
			lerpf(0.72, 1.05, part),
			7
		)


func _oak() -> void:
	_trunk(PackedVector3Array([Vector3.ZERO, Vector3(0.12, 1.2, 0.0), Vector3(0.0, 2.6, 0.1)]), 0.3)
	_trunk(PackedVector3Array([Vector3(0.1, 1.3, 0.0), Vector3(0.9, 2.5, 0.3)]), 0.13)
	_trunk(PackedVector3Array([Vector3(0.05, 1.5, 0.0), Vector3(-0.8, 2.6, -0.4)]), 0.12)
	_crown(Vector3(0.0, 3.5, 0.0), Vector3(1.55, 1.25, 1.5), 46, 1.15)
	_crown(Vector3(1.05, 2.75, 0.4), Vector3(0.95, 0.75, 0.9), 20, 0.95)
	_crown(Vector3(-1.0, 2.85, -0.4), Vector3(1.0, 0.8, 0.95), 20, 0.95)
	_crown(Vector3(0.1, 4.55, 0.2), Vector3(0.85, 0.65, 0.85), 16, 0.9)


func _birch() -> void:
	var stem: PackedVector3Array = [
		Vector3.ZERO, Vector3(0.12, 1.8, 0.05), Vector3(0.0, 3.6, 0.0), Vector3(0.1, 5.0, 0.0)
	]
	_trunk(stem, 0.15, 1.0)
	_trunk(PackedVector3Array([Vector3(0.08, 2.2, 0.0), Vector3(0.7, 3.4, 0.2)]), 0.06, 0.9)
	_trunk(PackedVector3Array([Vector3(0.05, 2.6, 0.0), Vector3(-0.6, 3.7, -0.3)]), 0.06, 0.9)
	_crown(Vector3(0.0, 4.3, 0.0), Vector3(0.95, 1.25, 0.9), 26, 0.85)
	_crown(Vector3(0.7, 3.4, 0.2), Vector3(0.6, 0.55, 0.6), 11, 0.7)
	_crown(Vector3(-0.6, 3.6, -0.3), Vector3(0.62, 0.55, 0.6), 11, 0.7)


func _poplar() -> void:
	_trunk(PackedVector3Array([Vector3.ZERO, Vector3(0.0, 2.0, 0.0)]), 0.2)
	_crown(Vector3(0.0, 2.2, 0.0), Vector3(0.72, 1.3, 0.72), 24, 0.85)
	_crown(Vector3(0.0, 3.9, 0.0), Vector3(0.6, 1.4, 0.6), 22, 0.78)
	_crown(Vector3(0.0, 5.5, 0.0), Vector3(0.36, 0.9, 0.36), 12, 0.6)


func _willow() -> void:
	var stem: PackedVector3Array = [
		Vector3(0.0, -0.3, 0.0), Vector3(0.25, 1.2, 0.0), Vector3(-0.05, 2.5, 0.0)
	]
	_trunk(stem, 0.42)
	_trunk(PackedVector3Array([Vector3(0.2, 1.4, 0.0), Vector3(1.1, 3.0, 0.4)]), 0.2)
	_trunk(PackedVector3Array([Vector3(0.1, 1.6, 0.0), Vector3(-1.1, 3.1, -0.3)]), 0.19)
	_crown(Vector3(0.0, 3.6, 0.0), Vector3(1.9, 0.85, 1.8), 34, 1.05)
	# Rings of hanging strands: how many, how wide, how long.
	var rings: PackedVector3Array = [
		Vector3(15.0, 2.25, 2.7), Vector3(12.0, 1.7, 2.4), Vector3(8.0, 1.0, 1.9)
	]
	for ring: int in rings.size():
		var count: int = roundi(rings[ring].x * (0.6 if _share < 1.0 else 1.0))
		var wide: float = rings[ring].y
		var long: float = rings[ring].z
		for strand: int in count:
			var turn: float = TAU * (float(strand) + 0.5 * float(ring)) / float(count)
			var way: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
			var size: float = long * _rng.randf_range(0.8, 1.15)
			var at: Vector3 = way * wide + Vector3(0.0, 3.75 - 0.12 * float(ring) - size * 0.5, 0.0)
			var basis: Basis = Basis(Vector3.UP, PI * 0.5 - turn) * Basis(Vector3.RIGHT, 0.1)
			_card(at, basis, size, Card.WILLOW, way + Vector3.UP * 0.5, 0.95 - 0.16 * float(ring))


func _dead() -> void:
	var stem: PackedVector3Array = [
		Vector3.ZERO, Vector3(0.18, 1.4, 0.0), Vector3(-0.05, 2.9, 0.1), Vector3(0.2, 4.2, 0.0)
	]
	_trunk(stem, 0.24, 0.35)
	for limb: int in 6:
		var turn: float = float(limb) * 2.2
		var way: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
		var from: Vector3 = Vector3(0.05, 1.5 + 0.42 * float(limb), 0.0)
		var long: float = 1.5 - 0.15 * float(limb)
		var knee: Vector3 = from + way * long * 0.6 + Vector3(0.0, 0.35, 0.0)
		var tip: Vector3 = from + way * long + Vector3(0.0, 0.95, 0.0)
		_trunk(PackedVector3Array([from, knee, tip]), 0.09, 0.35)


func _reed() -> void:
	_blades(5, 1.5, 0.7, 0.2)
	for stalk: int in 3:
		var turn: float = float(stalk) * 2.3
		var foot: Vector3 = Vector3(cos(turn), 0.0, sin(turn)) * 0.16
		var top: Vector3 = foot * 1.7 + Vector3(0.0, 1.5 + 0.2 * float(stalk), 0.0)
		_trunk(PackedVector3Array([foot, top]), 0.02, 0.2)
		_trunk(PackedVector3Array([top, top + Vector3(0.0, 0.3, 0.0)]), 0.065)


## Crossed cards of grass that stand on the ground.
func _blades(count: int, tall: float, wide: float, spread: float) -> void:
	count = maxi(roundi(float(count) * lerpf(0.5, 1.0, _share)), 2)
	for blade: int in count:
		var turn: float = PI * float(blade) / float(count) + _rng.randf() * 0.4
		var size: float = tall * _rng.randf_range(0.8, 1.15)
		var out: Vector3 = Vector3(cos(turn * 2.0), 0.0, sin(turn * 2.0)) * spread
		var basis: Basis = (
			Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, _rng.randf_range(-0.25, 0.25))
		)
		basis = basis * Basis.from_scale(Vector3(wide / tall * 1.35, 1.0, 1.0))
		_card(
			out + Vector3(0.0, size * 0.48, 0.0),
			basis,
			size,
			Card.GRASS,
			Vector3(0.0, 1.0, 0.25),
			1.0
		)


## Cards all over an ellipsoid, dark below and inside, around a core that closes the gaps.
func _crown(center: Vector3, radii: Vector3, cards: int, size: float) -> void:
	_core(center, radii * 0.74, 0.42, 9, 6)
	var count: int = roundi(float(cards) * _share)
	var grow: float = GROWTH[_detail]
	for index: int in count:
		# Even points on a ball (a golden spiral).
		var up: float = 1.0 - 2.0 * (float(index) + 0.5) / float(count)
		var turn: float = float(index) * 2.39996 + _rng.randf() * 0.5
		var flat: float = sqrt(maxf(1.0 - up * up, 0.0))
		var way: Vector3 = Vector3(cos(turn) * flat, up, sin(turn) * flat)
		var at: Vector3 = center + way * radii * _rng.randf_range(0.82, 1.02)
		var tilt: Vector3 = Vector3(
			_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.35, 0.5), _rng.randf_range(-0.5, 0.5)
		)
		var shade: float = lerpf(0.60, 1.12, clampf(up * 0.5 + 0.5, 0.0, 1.0))
		_card(
			at,
			_facing((way + tilt).normalized()) * Basis(Vector3.BACK, _rng.randf() * TAU),
			size * _rng.randf_range(0.8, 1.2) * grow,
			Card.LEAVES,
			way * Vector3(1.0, 1.15, 1.0) + Vector3.UP * 0.25,
			shade * _rng.randf_range(0.92, 1.08)
		)


## A branch of needles that leaves the trunk and hangs down at its end.
func _branch(
	from: Vector3, turn: float, long: float, drop: float, wide: float, shade: float
) -> void:
	var way: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
	var side: Vector3 = Vector3(-way.z, 0.0, way.x) * wide * 0.5
	var knee: Vector3 = from + way * long * 0.5 + Vector3(0.0, drop * 0.25, 0.0)
	var tip: Vector3 = from + way * long + Vector3(0.0, drop, 0.0)
	var rows: Array[Vector3] = [from, knee, tip]
	var normal: Vector3 = (way * 0.75 + Vector3.UP).normalized()
	for part: int in 2:
		var v0: float = float(part) * 0.5
		var v1: float = v0 + 0.5
		var tone: Array[float] = [shade * (0.55 + 0.5 * v0), shade * (0.55 + 0.5 * v1)]
		var sag: Vector3 = Vector3(0.0, -wide * 0.10, 0.0)
		for corner: Vector2i in [
			Vector2i(0, 0),
			Vector2i(1, 0),
			Vector2i(1, 1),
			Vector2i(0, 0),
			Vector2i(1, 1),
			Vector2i(0, 1)
		]:
			var edge: float = float(corner.x) * 2.0 - 1.0
			var row: Vector3 = rows[part + corner.y]
			_point(
				row + side * edge + sag,
				normal,
				Vector2((float(corner.x) + float(Card.NEEDLES)) / 4.0, v1 if corner.y == 1 else v0),
				LEAF,
				0.25 + 0.6 * (v1 if corner.y == 1 else v0),
				tone[corner.y]
			)


## A square card. basis: x across, y up the card, z out of it.
func _card(
	at: Vector3, basis: Basis, size: float, card: Card, normal: Vector3, shade: float
) -> void:
	var half: float = size * 0.5
	var out: Vector3 = normal.normalized()
	for corner: Vector2 in [
		Vector2(-1, 1),
		Vector2(1, 1),
		Vector2(1, -1),
		Vector2(-1, 1),
		Vector2(1, -1),
		Vector2(-1, -1)
	]:
		var uv: Vector2 = Vector2(corner.x * 0.49 + 0.5, 0.5 - corner.y * 0.49)
		var sway: float = 1.0
		if card == Card.GRASS:
			sway = 1.0 - uv.y
		elif card == Card.WILLOW:
			sway = uv.y * 1.8
		_point(
			at + basis * Vector3(corner.x * half, corner.y * half, 0.0),
			out,
			Vector2((uv.x + float(card)) / 4.0, uv.y),
			LEAF,
			sway,
			shade * (0.55 + 0.45 * sway if card == Card.GRASS else 1.0)
		)


## The dark inside of a crown.
func _core(center: Vector3, radii: Vector3, shade: float, sides: int, rings: int) -> void:
	sides = maxi(roundi(float(sides) * SIDES[_detail]), 4)
	rings = maxi(roundi(float(rings) * SIDES[_detail]), 3)
	for ring: int in rings:
		for side: int in sides:
			for corner: Vector2i in [
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(1, 0),
				Vector2i(0, 0),
				Vector2i(0, 1),
				Vector2i(1, 1)
			]:
				var around: float = TAU * float(side + corner.x) / float(sides)
				var down: float = PI * float(ring + corner.y) / float(rings)
				var way: Vector3 = Vector3(
					sin(down) * cos(around), cos(down), sin(down) * sin(around)
				)
				_point(
					center + way * radii,
					way,
					Vector2.ZERO,
					CORE,
					0.8,
					shade * (0.75 + 0.35 * way.y)
				)


func _cone(base: Vector3, radius: float, tall: float, shade: float, sides: int = 8) -> void:
	for side: int in sides:
		for corner: int in 3:
			var around: float = TAU * (float(side) + 0.5 * float(corner)) / float(sides)
			var way: Vector3 = Vector3(cos(around), 0.35, sin(around))
			var at: Vector3 = base + Vector3(way.x * radius, 0.0, way.z * radius)
			var tone: float = shade * 0.8
			if corner == 1:
				at = base + Vector3(0.0, tall, 0.0)
				tone = shade * 1.15
			_point(at, way.normalized(), Vector2.ZERO, CORE, 0.5, tone)


## A stem through points that gets thinner toward its end. pale: 1 for birch.
func _trunk(points: PackedVector3Array, radius: float, pale: float = 0.0) -> void:
	var sides: int = 7 if radius > 0.1 else 5
	sides = maxi(roundi(float(sides) * SIDES[_detail]), 3)
	var last: int = points.size() - 1
	var along: float = 0.0
	for part: int in last:
		var long: float = points[part].distance_to(points[part + 1])
		for side: int in sides:
			for corner: Vector2i in [
				Vector2i(0, 0),
				Vector2i(1, 0),
				Vector2i(1, 1),
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(0, 1)
			]:
				var row: int = part + corner.y
				var angle: float = TAU * float(side + corner.x) / float(sides)
				var way: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
				var thin: float = lerpf(1.0, 0.35, float(row) / float(last))
				# Roots: the foot of a tree is wider.
				if row == 0 and radius > 0.18:
					thin = 1.45
				_point(
					points[row] + way * radius * thin,
					way,
					Vector2(float(side + corner.x) / float(sides), along + long * float(corner.y)),
					BARK,
					pale,
					1.0
				)
		along += long


func _point(
	at: Vector3, normal: Vector3, uv: Vector2, kind: float, sway: float, shade: float
) -> void:
	_tool.set_color(Color(shade, shade, shade).clamp())
	_tool.set_normal(normal)
	_tool.set_uv(uv)
	_tool.set_uv2(Vector2(kind, sway))
	_tool.add_vertex(at)


static func _facing(way: Vector3) -> Basis:
	var up: Vector3 = Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT
	var side: Vector3 = up.cross(way).normalized()
	return Basis(side, way.cross(side), way)
