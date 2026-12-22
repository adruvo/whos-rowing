class_name GorgeWalls
extends Node3D
## The rock of a gorge: a cliff of broken stone before the slope of RiverGround. Beds of
## uneven thickness run up and down along the river and jump at faults; each is split into
## pieces of its own size that stand out, lean and crack. Gullies cut in from the rim, fallen
## blocks lie below them, plants and nests sit on the ledges. On a river of soft banks
## (RiverScenery.softness) only a few outcrops stand in the grass. Only for the eye: at boat
## height nothing comes closer to the water than FOOT.

const SHAFT: Shader = preload("res://src/game/shaft.gdshader")
## Meters of river per building step.
const PART: float = 16.0
## Walls lower than this (m) are left to the slope behind.
const LEAST: float = 1.3
const FOOT: float = 0.14
## Lowest point of the rock under the water (m).
const DEEP: float = -0.95
## Meters between two columns of points and rows of points from the foot to the rim.
const STEP: float = 0.36
const ROWS: int = 24
const LOW_STEP: float = 0.7
const LOW_ROWS: int = 13
## Thickness of thick and thin beds, least and most (m).
const HARD: Vector2 = Vector2(1.1, 2.9)
const SOFT: Vector2 = Vector2(0.3, 0.75)
const TOP: float = 12.5
const SHAFT_STEP: float = 9.0

static var _noise: FastNoiseLite
static var _nest_mesh: ArrayMesh
static var _stone_meshes: Array[ArrayMesh] = []

var _scenery: RiverScenery
var _river: River
var _paint: ShaderMaterial
var _cliff: Color
var _soft: float = 0.0
## Per bed: bottom, thickness, length of its pieces, 1 for hard stone.
var _beds: Array[Vector4] = []
## Pieces of the beds near the part that is built. Per bed: along, height, how far it stands
## out, how it leans along and up, tone.
var _pieces: Array[PackedFloat32Array] = []
var _first_piece: PackedInt32Array = PackedInt32Array()
var _tufts: Array[Transform3D] = []
var _bushes: Array[Transform3D] = []
var _nests: Array[Transform3D] = []
var _stones: Array[Transform3D] = []


func steps(scenery: RiverScenery, river: River) -> Array[Callable]:
	_scenery = scenery
	_river = river
	_soft = RiverScenery.softness(river)
	_cliff = scenery.palette[5]
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0
		_noise.fractal_octaves = 2
	_paint = MeshKit.solid().duplicate()
	_paint.set_shader_parameter("grain", 1.0)
	var bare: Color = Color(scenery.palette[2].lightened(0.05), 0.55)
	_paint.set_shader_parameter("cover", RiverScenery.STONE_COVER.get(scenery.river_id(), bare))
	_lay_beds()
	var list: Array[Callable] = []
	var y: float = -RiverScenery.LEAD_IN
	while y < river.length + RiverScenery.LEAD_OUT:
		for side: float in [-1.0, 1.0]:
			if _is_walled(side, y):
				list.append(_build.bind(side, y))
		y += PART
	if not list.is_empty():
		list.append(_dress)
		if not Look.is_low():
			list.append(_light)
	return list


func _lay_beds() -> void:
	_beds.clear()
	var low: float = -3.5
	var salt: int = _river.river_index * 71 + _river.leg_index * 13
	var index: int = 0
	var was_hard: bool = false
	while low < TOP:
		var dice: float = RiverScenery.hash_of(index * 17 + salt)
		# Two hard beds may follow each other, two soft ones never do.
		var hard: bool = not was_hard or RiverScenery.hash_of(index * 23 + salt + 5) < 0.4
		var span: Vector2 = HARD if hard else SOFT
		var tall: float = lerpf(span.x, span.y, dice * dice)
		var long: float = lerpf(2.3, 5.6, RiverScenery.hash_of(index * 29 + salt + 9))
		_beds.append(Vector4(low, tall, long, 1.0 if hard else 0.0))
		low += tall
		was_hard = hard
		index += 1


func _is_walled(side: float, from: float) -> bool:
	for step: int in 9:
		var y: float = from + PART * float(step) / 8.0
		if _rim(side, y) > LEAST:
			return true
	return false


## Height of the rock over the water, 0 or less where there is none.
func _rim(side: float, y: float) -> float:
	var walls: float = RiverScenery.gorge(_river, y)
	if walls < 0.08:
		return 0.0
	var ragged: float = _noise.get_noise_2d(y * 0.11, side * 9.0)
	if _soft > 0.5:
		var out: float = RiverScenery.outcrop(_river, side, y)
		return out * (4.3 + ragged * 2.6) - 0.6
	var rim: float = RiverScenery.bank_profile(7.5, walls)
	return rim + walls * (minf(ragged * 3.4, 0.6) + 0.5 * _noise.get_noise_2d(y * 0.6, side * 3.0))


## Distance from the water where the slope behind reaches a height.
static func reach(height: float, walls: float, soft: float = 0.0) -> float:
	for index: int in range(1, RiverScenery.BANK_OFFSETS.size()):
		var to: float = RiverScenery.BANK_OFFSETS[index]
		var top: float = RiverScenery.bank_profile(to, walls, soft)
		if height <= top:
			var from: float = RiverScenery.BANK_OFFSETS[index - 1]
			var low: float = RiverScenery.bank_profile(from, walls, soft)
			return lerpf(from, to, clampf(inverse_lerp(low, top, height), 0.0, 1.0))
	return RiverScenery.BANK_OFFSETS[RiverScenery.BANK_OFFSETS.size() - 1]


## Closest a wall may come at a height: the boat below and the camera above need room.
static func clearance(height: float) -> float:
	return lerpf(FOOT, 1.25, smoothstep(2.4, 4.6, height))


## How far the beds are lifted at a place: they bend, and jump at a fault.
func _dip(side: float, y: float) -> float:
	var bend: float = 1.1 * sin(y * 0.052 + side) + 0.35 * sin(y * 0.17 + side * 2.0)
	var fault: int = floori((y + 4.0 * _noise.get_noise_1d(y * 0.02)) / 23.0)
	return bend + 1.7 * (RiverScenery.hash_of(fault * 37 + (3 if side < 0.0 else 91)) - 0.5)


## Breaks the beds into pieces along a stretch of river.
func _split(side: float, from: float, to: float) -> void:
	_pieces.clear()
	_first_piece.resize(_beds.size())
	for bed: int in _beds.size():
		var shape: Vector4 = _beds[bed]
		var first: int = floori(from / shape.z) - 2
		var last: int = ceili(to / shape.z) + 2
		var list: PackedFloat32Array = PackedFloat32Array()
		_first_piece[bed] = first
		for index: int in range(first, last + 1):
			var dice: int = index * 131 + bed * 7919 + (0 if side < 0.0 else 50021)
			var hard: bool = shape.w > 0.5
			var h: float = RiverScenery.hash_of(dice)
			# A bed stands out as a whole, its pieces a little more or less.
			var stands: float = -0.4 - 0.35 * h
			if hard:
				stands = 0.75 * RiverScenery.hash_of(bed * 67 + 11) + lerpf(-0.5, 0.5, h)
			list.append_array(
				[
					(float(index) + 0.5 + 0.8 * (RiverScenery.hash_of(dice + 1) - 0.5)) * shape.z,
					shape.x + shape.y * (0.5 + 0.5 * (RiverScenery.hash_of(dice + 2) - 0.5)),
					stands,
					(RiverScenery.hash_of(dice + 3) - 0.5) * 0.5,
					lerpf(-0.12, 0.34, RiverScenery.hash_of(dice + 4)),
					RiverScenery.hash_of(dice + 5)
				]
			)
		_pieces.append(list)


## The rock at a point of the wall. x: distance from the water, y: 0 in a crack to 1, z: bed,
## w: tone of the piece.
func _rock(side: float, y: float, height: float, walls: float, dip: float) -> Vector4:
	var along: float = y + 0.45 * _noise.get_noise_2d(y * 0.45, height * 0.6 + side * 7.0)
	var up: float = height - dip + 0.55 * _noise.get_noise_2d(y * 0.2 + 40.0, height * 0.35)
	var bed: int = 0
	while bed < _beds.size() - 2 and _beds[bed + 1].x < up:
		bed += 1
	var best: float = INF
	var next: float = INF
	var at: int = 0
	var own: int = bed
	for near: int in range(maxi(bed - 1, 0), mini(bed + 2, _beds.size())):
		var shape: Vector4 = _beds[near]
		var middle: int = floori(along / shape.z) - _first_piece[near]
		var list: PackedFloat32Array = _pieces[near]
		for index: int in range(middle - 1, middle + 2):
			var place: int = index * 6
			var dx: float = (along - list[place]) / shape.z
			var dy: float = (up - list[place + 1]) / shape.y
			var far: float = dx * dx + dy * dy
			if far < best:
				next = best
				best = far
				at = place
				own = near
			elif far < next:
				next = far
	var piece: PackedFloat32Array = _pieces[own]
	var crack: float = clampf((sqrt(next) - sqrt(best)) * 4.0, 0.0, 1.0)
	var middle_height: float = maxf(piece[at + 1] + dip, 0.0)
	var base: float = 0.35 + 0.3 * middle_height
	if _soft < 0.5:
		base = 0.12 + 0.74 * reach(middle_height, walls)
	var gully: float = smoothstep(0.12, 0.5, _noise.get_noise_2d(y * 0.085, side * 21.0 + 5.0))
	var out: float = base - piece[at + 2] * smoothstep(-0.2, 1.4, height)
	out += piece[at + 3] * (along - piece[at]) + piece[at + 4] * (up - piece[at + 1])
	out += (1.0 - crack) * 0.22 + gully * clampf(height * 0.28, 0.0, 1.5)
	return Vector4(maxf(out, clearance(height)), crack, float(own), piece[at + 5])


func _build(side: float, from: float) -> void:
	var step: float = LOW_STEP if Look.is_low() else STEP
	var rows: int = LOW_ROWS if Look.is_low() else ROWS
	var columns: int = roundi(PART / step) + 1
	var wide: float = PART / float(columns - 1)
	_split(side, from - 1.0, from + PART + 1.0)
	var full: int = rows + 2
	var points: PackedVector3Array = PackedVector3Array()
	var tones: PackedColorArray = PackedColorArray()
	var outs: PackedFloat32Array = PackedFloat32Array()
	var rims: PackedFloat32Array = PackedFloat32Array()
	for column: int in columns:
		var ends: bool = column == 0 or column == columns - 1
		var line: float = from + wide * float(column)
		var dip: float = _dip(side, line)
		var walls: float = RiverScenery.gorge(_river, line)
		var rim: float = _rim(side, line)
		rims.append(rim)
		var top: float = maxf(rim, -0.5)
		var last: float = 0.0
		var water: float = RiverScenery.surface_height(_river, line)
		var edge: float = _river.center_at(line) + side * _river.half_width_at(line)
		for row: int in rows:
			var dice: int = roundi(line * 50.0) * 7 + row * 4099 + (0 if side < 0.0 else 11)
			var height: float = lerpf(DEEP, top, float(row) / float(rows - 1))
			if row > 0 and row < rows - 1:
				height += (RiverScenery.hash_of(dice) - 0.5) * (top - DEEP) / float(rows) * 0.8
			var y: float = line
			if not ends:
				y += (RiverScenery.hash_of(dice + 3) - 0.5) * wide * 0.7
			var rock: Vector4 = _rock(side, y, height, walls, dip)
			last = rock.x
			outs.append(rock.x)
			points.append(Vector3(edge + side * rock.x, water + height, -y))
			tones.append(_tone(rock, y, height, rim))
		# The top runs back into the hill.
		var back: float = maxf(reach(top, walls, _soft) + 1.2, last + 0.7)
		for away: float in [lerpf(last, back, 0.35), back]:
			var sink: float = 0.0 if away < back else 0.35
			outs.append(away)
			points.append(Vector3(edge + side * away, water + top + 0.06 - sink, -line))
			tones.append(tones[tones.size() - 1])
	var tool: SurfaceTool = MeshKit.begin()
	for column: int in columns - 1:
		if maxf(rims[column], rims[column + 1]) < LEAST * 0.4:
			continue
		for row: int in full - 1:
			_face(tool, points, tones, outs, column * full + row, full, side)
	var mesh: ArrayMesh = MeshKit.commit(tool)
	if mesh.get_surface_count() > 0:
		var node: MeshInstance3D = MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = _paint
		add_child(node)
	_settle(side, points, outs, rims, full)
	_drop_stones(side, from)


## Two flat triangles. The edge between them runs along the break, not across it.
func _face(
	tool: SurfaceTool,
	points: PackedVector3Array,
	tones: PackedColorArray,
	outs: PackedFloat32Array,
	at: int,
	full: int,
	side: float
) -> void:
	var a: int = at
	var b: int = at + full
	var c: int = at + full + 1
	var d: int = at + 1
	var order: PackedInt32Array = [a, b, c, a, c, d]
	if absf(outs[a] - outs[c]) > absf(outs[b] - outs[d]):
		order = [a, b, d, b, c, d]
	for first: int in [0, 3]:
		var one: Vector3 = points[order[first]]
		var two: Vector3 = points[order[first + 1]]
		var three: Vector3 = points[order[first + 2]]
		var normal: Vector3 = (two - one).cross(three - one).normalized() * side
		for corner: int in 3:
			var index: int = order[first + (corner if side < 0.0 else 2 - corner)]
			var shade: float = _depth(outs, index, full)
			tool.set_color(Color(tones[index] * shade, 1.0))
			tool.set_normal(normal)
			tool.add_vertex(points[index])


## Darker where the rock around a point stands out more than the point.
static func _depth(outs: PackedFloat32Array, index: int, full: int) -> float:
	var row: int = index % full
	var low: int = index - mini(row, 2)
	var high: int = index + mini(full - 1 - row, 2)
	var left: int = index - full * 2
	var right: int = index + full * 2
	var around: float = outs[low] + outs[high]
	around += outs[left] if left >= 0 else outs[index]
	around += outs[right] if right < outs.size() else outs[index]
	return clampf(1.0 - (outs[index] - around * 0.25) * 0.75, 0.5, 1.12)


func _tone(rock: Vector4, y: float, height: float, rim: float) -> Color:
	var bed: int = int(rock.z)
	var tone: Color = _cliff
	if _beds[bed].w > 0.5:
		# Pale, plain and rusty beds, never in a fixed order.
		var kind: float = RiverScenery.hash_of(bed * 41 + _river.leg_index)
		if kind < 0.36:
			tone = tone.lerp(Color("ecd2ac"), 0.44)
		elif kind > 0.68:
			tone = tone.lerp(Color("8c4a34"), 0.4 if _scenery.river_id() != "thunder" else 0.08)
	else:
		tone = tone.darkened(0.32).lerp(Color("6b3a34"), 0.2)
	tone = tone.darkened(0.15 * rock.w)
	# Rain runs down from the rim in dark streaks.
	var streak: float = smoothstep(0.15, 0.55, _noise.get_noise_2d(y * 0.9, height * 0.07 + 3.0))
	tone = tone.darkened(streak * 0.24 * smoothstep(0.0, 2.5, height))
	tone = tone.darkened((1.0 - rock.y) * 0.22)
	if height < 0.5:
		# Weed and wet stone at the water.
		var wet: float = 1.0 - smoothstep(0.05, 0.5, height)
		tone = tone.darkened(0.42 * wet).lerp(Color("3f5236"), 0.3 * wet)
	return tone.lightened(0.07 * smoothstep(rim - 1.6, rim, height))


## What stands on the ledges.
func _settle(
	side: float,
	points: PackedVector3Array,
	outs: PackedFloat32Array,
	rims: PackedFloat32Array,
	full: int
) -> void:
	var snowy: bool = _scenery.river_id() == "floes"
	for column: int in range(1, rims.size() - 1):
		if rims[column] < LEAST:
			continue
		for row: int in range(3, full - 1):
			var at: int = column * full + row
			var deep: float = outs[at + 1] - outs[at]
			if deep < 0.24:
				continue
			var point: Vector3 = points[at].lerp(points[at + 1], 0.55)
			var dice: int = roundi(point.z * 77.0) * 3 + row * 911 + (0 if side < 0.0 else 5)
			var roll: float = RiverScenery.hash_of(dice)
			var pick: float = RiverScenery.hash_of(dice + 1)
			var turn: Basis = Basis(Vector3.UP, pick * TAU)
			point.y -= 0.05
			if roll < (0.05 if snowy else 0.22):
				_tufts.append(Transform3D(turn.scaled(Vector3.ONE * (0.6 + pick * 0.8)), point))
			elif roll < 0.265 and deep > 0.4 and not snowy:
				# Small ones low down, where the boat passes close by.
				var size: float = 0.34 + pick * (0.6 if row > full / 2 else 0.25)
				_bushes.append(Transform3D(turn.scaled(Vector3(size, size * 0.85, size)), point))
			elif roll > 0.988 and deep > 0.5 and row > full / 2:
				_nests.append(Transform3D(turn, point))


## Heaps of blocks that broke off, biggest in the middle, below every other gully.
func _drop_stones(side: float, from: float) -> void:
	for heap: int in 3:
		var dice: int = roundi(from) * 53 + heap * 1009 + (0 if side < 0.0 else 77)
		var y: float = from + PART * (float(heap) + RiverScenery.hash_of(dice)) / 3.0
		var rim: float = _rim(side, y)
		if rim < LEAST or RiverScenery.hash_of(dice + 1) > 0.62:
			continue
		var big: float = lerpf(0.35, 1.0, pow(RiverScenery.hash_of(dice + 2), 1.4))
		big *= clampf(rim / 4.0, 0.5, 1.0)
		for stone: int in 3 + int(RiverScenery.hash_of(dice + 3) * 5.0):
			var h1: float = RiverScenery.hash_of(dice + 11 + stone * 5)
			var h2: float = RiverScenery.hash_of(dice + 13 + stone * 7)
			var size: float = big * (1.0 if stone == 0 else 0.2 + 0.45 * h1 * h1)
			var along: float = y + (h2 - 0.5) * (1.2 + float(stone) * 0.9)
			var away: float = size * 0.62 - 0.12 + (0.0 if stone == 0 else 0.9 * h1)
			var tilt: Vector3 = Vector3(h1 - 0.5, h2 * 6.0, h2 - 0.5)
			var foot: float = _scenery.ground(side, away, along) + size * 0.28
			var x: float = _river.center_at(along) + side * (_river.half_width_at(along) + away)
			_stones.append(
				Transform3D(
					Basis.from_euler(tilt).scaled(Vector3.ONE * size), Vector3(x, foot, -along)
				)
			)


func _dress() -> void:
	var colors: PackedColorArray = _scenery.palette
	var leaves: ShaderMaterial = LeafKit.material(0.35 if _scenery.river_id() == "floes" else 0.0)
	_crowd(LeafKit.mesh(LeafKit.Plant.GRASS), _tufts, leaves, colors[3].lerp(colors[4], 0.3))
	_crowd(LeafKit.mesh(LeafKit.Plant.BUSH), _bushes, leaves, colors[6].lerp(colors[4], 0.3))
	if _nest_mesh == null:
		_nest_mesh = _nest()
		for shape: int in 3:
			var tool: SurfaceTool = MeshKit.begin()
			MeshKit.shard(tool, 61 + shape * 7, Color.WHITE)
			_stone_meshes.append(MeshKit.commit(tool))
	_crowd(_nest_mesh, _nests, MeshKit.solid(), Color.WHITE)
	for shape: int in _stone_meshes.size():
		var own: Array[Transform3D] = []
		for index: int in range(shape, _stones.size(), _stone_meshes.size()):
			own.append(_stones[index])
		_crowd(_stone_meshes[shape], own, _paint, _cliff.lightened(0.06), true)


func _crowd(
	mesh: Mesh, places: Array[Transform3D], paint: Material, tint: Color, shadow: bool = false
) -> void:
	if places.is_empty():
		return
	var crowd: MultiMesh = MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.mesh = mesh
	crowd.instance_count = places.size()
	for index: int in places.size():
		crowd.set_instance_transform(index, places[index])
		crowd.set_instance_color(
			index, tint.darkened(0.25 * RiverScenery.hash_of(index * 7 + places.size()))
		)
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = crowd
	node.material_override = paint
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Two gulls who live on a ledge.
static func _nest() -> ArrayMesh:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.prism(tool, Vector3(0.0, -0.05, 0.0), 0.3, 0.38, 0.2, 9, Color("7a5a3c"))
	for bird: float in [-1.0, 1.0]:
		var at: Vector3 = Vector3(bird * 0.14, 0.24, bird * 0.06)
		var white: Color = Color("f4f2ea")
		MeshKit.blob(tool, at, Vector3(0.13, 0.13, 0.2), white, Basis(), 8, 6)
		MeshKit.blob(
			tool, at + Vector3(0.0, 0.17, -0.13), Vector3(0.09, 0.09, 0.09), white, Basis(), 8, 6
		)
		MeshKit.blob(
			tool,
			at + Vector3(0.0, 0.15, -0.24),
			Vector3(0.03, 0.03, 0.07),
			Color("f0a030"),
			Basis(),
			6,
			4
		)
		MeshKit.blob(
			tool,
			at + Vector3(0.0, 0.06, 0.1),
			Vector3(0.12, 0.08, 0.17),
			Color("9aa6b2"),
			Basis(),
			7,
			5
		)
	return MeshKit.commit(tool)


## Beams that come in over the rim on the side of the sun and end on the water.
func _light() -> void:
	var light: Dictionary = RiverAir.LIGHTS[_river.river_index]
	var yaw: float = light["yaw"]
	var sun: float = signf(yaw)
	var power: float = light["power"]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any: bool = false
	var y: float = 0.0
	var index: int = 0
	while y < _river.length:
		index += 1
		y += SHAFT_STEP * (0.6 + 0.8 * RiverScenery.hash_of(index * 3))
		if RiverScenery.gorge(_river, y) < 0.75:
			continue
		any = true
		var half: float = _river.half_width_at(y)
		var wide: float = 1.6 + 2.6 * RiverScenery.hash_of(index * 5)
		var foot: float = (
			_river.center_at(y) - sun * half * (RiverScenery.hash_of(index * 7) - 0.35)
		)
		var water: float = RiverScenery.surface_height(_river, y)
		var top: Vector3 = Vector3(foot + sun * 7.5, water + 12.0, -y + 1.5)
		var low: Vector3 = Vector3(foot, water - 0.2, -y)
		var corners: PackedVector3Array = [
			top, top + Vector3(sun * wide, 0.0, 0.0), low + Vector3(sun * wide * 1.3, 0.0, 0.0), low
		]
		var marks: PackedVector2Array = [
			Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
		]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			tool.set_uv(marks[corner])
			tool.set_uv2(Vector2(RiverScenery.hash_of(index * 11), 0.0))
			tool.add_vertex(corners[corner])
	if not any:
		return
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = SHAFT
	paint.render_priority = 6
	paint.set_shader_parameter("foam_map", Look.FOAM)
	paint.set_shader_parameter("strength", 0.16 * power)
	paint.set_shader_parameter("motion", 0.0 if Juice.reduced_motion else 1.0)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Shafts"
	node.mesh = tool.commit()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
