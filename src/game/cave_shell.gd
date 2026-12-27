class_name CaveShell
extends RefCounted
## The rock around the water of a cave (RiverFork.Arm.CAVE): two walls of flat faces in layers that
## lean in over the boat, arches of broken blocks between them, and crystals in the cracks. The
## middle stays open for the camera, the dark is the roof (RiverAir).

## From the water's edge up and over the crest: how far behind the edge, how high (m).
const SHAPE: PackedVector2Array = [
	Vector2(-0.35, -1.7),
	Vector2(0.1, -0.15),
	Vector2(0.55, 0.75),
	Vector2(0.05, 1.45),
	Vector2(0.95, 1.7),
	Vector2(0.85, 2.7),
	Vector2(0.3, 3.35),
	Vector2(1.1, 3.6),
	Vector2(0.8, 4.7),
	Vector2(0.0, 5.5),
	Vector2(0.8, 5.8),
	Vector2(0.3, 6.9),
	Vector2(-0.8, 8.0),
	Vector2(0.5, 9.0),
	Vector2(3.0, 8.4),
	Vector2(5.6, 5.4),
	Vector2(8.2, -0.6),
]
## The last point of the shape that is seen from the water.
const CREST: int = 13
## Meters between two rows, and rows that break off together.
const STEP: float = 1.35
const BLOCK: int = 3
## Where the first and the last row lie behind the ends of the island.
const FROM: float = 7.0
const TO: float = 3.0
## An island narrower than twice this (m) carries a lower wall.
const FOOTING: float = 4.5
const ARCH_STEP: float = 13.0
const ARCH_STONES: int = 9
const CRYSTAL_STEP: float = 6.0
const CRYSTALS: PackedColorArray = [Color("6fe6e0"), Color("9a8cff")]
const CRYSTAL_LIGHT: float = 3.4
const WET: Color = Color("1c2a42")
## Cold stone, whatever the hills outside are made of.
const SLATE: Color = Color("59627a")
## How light the layers are, from the water up.
const BANDS: PackedFloat32Array = [
	0.0, 0.0, 0.05, 0.42, 0.06, 0.14, 0.5, 0.02, 0.12, 0.46, 0.08, 0.16, 0.3, 0.1, 0.05, 0.0
]


## river, fork, side: the arm. edges: left and right shore of the island at a place.
static func walls(
	tool: SurfaceTool, river: River, fork: RiverFork, side: int, edges: Callable, stone: Color
) -> void:
	var gems: PackedVector4Array = spots(river, fork, side, edges)
	for way: int in [side, -side]:
		var rows: int = ceili((fork.end - TO - fork.start - FROM) / STEP)
		var before: PackedVector3Array = PackedVector3Array()
		for row: int in rows + 1:
			var now: PackedVector3Array = _row(river, fork, side, way, edges, row, rows)
			if row > 0:
				_lay(tool, before, now, float(way), row, stone, gems)
			before = now


## One slice of a wall.
static func _row(
	river: River, fork: RiverFork, side: int, way: int, edges: Callable, row: int, rows: int
) -> PackedVector3Array:
	var y: float = lerpf(fork.start + FROM, fork.end - TO, float(row) / float(rows))
	var land: Vector2 = edges.call(fork, y)
	var edge: float = river.center_at(y) + float(side) * river.half_width_at(y)
	var high: float = 1.0
	var room: float = SHAPE[SHAPE.size() - 1].x
	if way != side:
		edge = land.y if side > 0 else land.x
		room = maxf((land.y - land.x) * 0.55, 0.4)
		high = clampf(room / FOOTING, 0.3, 1.0)
	# The mouths are ragged and lower, like something that broke off.
	high *= smoothstep(-1.5, 2.5, float(mini(row, rows - row)))
	var water: float = RiverScenery.surface_height(river, y)
	var list: PackedVector3Array = PackedVector3Array()
	for column: int in SHAPE.size():
		var block: float = _dice(row / BLOCK, column, way) - 0.5
		var small: float = _dice(row + 500, column, way) - 0.5
		var out: float = SHAPE[column].x
		if column > CREST:
			out = minf(out, room)
		elif column > 1:
			out += block * 1.3 + small * 0.45
		var up: float = SHAPE[column].y
		if up > 0.0:
			up = up * high + (block * 0.7 + small * 0.3) * high
		var along: float = small * 0.9 if row > 0 and row < rows else 0.0
		list.append(Vector3(edge + float(way) * out, water + up, -y + along))
	return list


static func _lay(
	tool: SurfaceTool,
	before: PackedVector3Array,
	now: PackedVector3Array,
	way: float,
	row: int,
	stone: Color,
	gems: PackedVector4Array
) -> void:
	for column: int in SHAPE.size() - 1:
		var hint: Vector3 = Vector3(-way, 0.35, 0.0)
		if column >= CREST:
			hint = Vector3(way, 1.0, 0.0)
		var color: Color = _tone(column, row, int(way), stone)
		var a: Vector3 = before[column]
		var b: Vector3 = before[column + 1]
		var c: Vector3 = now[column + 1]
		var d: Vector3 = now[column]
		color = _lit(color, (a + b + c + d) * 0.25, gems)
		if (row + column) % 2 == 0:
			MeshKit.tri(tool, a, b, c, color, hint)
			MeshKit.tri(tool, a, c, d, color.darkened(0.07), hint)
		else:
			MeshKit.tri(tool, a, b, d, color.darkened(0.07), hint)
			MeshKit.tri(tool, b, c, d, color, hint)


## Bands of light and dark stone, wet at the foot and where water runs down.
static func _tone(column: int, row: int, way: int, stone: Color) -> Color:
	var dice: float = _dice(row / BLOCK, column + 40, way)
	var color: Color = stone.lerp(SLATE, 0.7).lightened(BANDS[column] * 0.7).darkened(0.16 * dice)
	if column < 3:
		return MeshKit.glossy(color.lerp(WET, 0.45), 0.85)
	var runs: bool = _dice(row / 2, 90, way) > 0.72
	return MeshKit.glossy(color.lerp(WET, 0.3), 0.85) if runs else MeshKit.glossy(color, 0.3)


## The stone around a crystal takes its colour.
static func _lit(color: Color, at: Vector3, gems: PackedVector4Array) -> Color:
	var made: Color = color
	for gem: Vector4 in gems:
		var near: float = 1.0 - at.distance_to(Vector3(gem.x, gem.y, gem.z)) / CRYSTAL_LIGHT
		if near > 0.0:
			var tint: Color = CRYSTALS[absi(roundi(gem.w)) / 2 % CRYSTALS.size()]
			made = made.lerp(tint, 0.75 * near)
	made.a = color.a
	return made


## An arch of broken blocks, the origin at the water in the middle of the arm. It stays open at the
## top, so the crew is never behind it.
static func arch(tool: SurfaceTool, half: float, seed_value: int, stone: Color) -> void:
	for way: float in [-1.0, 1.0]:
		for step: int in ARCH_STONES:
			var part: float = float(step) / float(ARCH_STONES - 1)
			var dice: float = RiverScenery.hash_of(seed_value * 31 + step * 7 + int(way) * 3)
			var piece: SurfaceTool = MeshKit.begin()
			MeshKit.shard(
				piece, seed_value * 13 + step + (40 if way > 0.0 else 0), stone.lerp(SLATE, 0.6)
			)
			var at: Vector3 = Vector3(
				way * (half + 1.2 - 4.6 * pow(part, 2.4)), -0.7 + part * 10.6, (dice - 0.5) * 1.1
			)
			var turn: Basis = Basis(Vector3.BACK, way * (part * 0.8 + (dice - 0.5) * 0.5))
			turn *= Basis(Vector3.UP, dice * 1.2)
			var size: Vector3 = Vector3(1.5, 1.75, 1.7) * lerpf(1.1, 0.9, part)
			tool.append_from(piece.commit(), 0, Transform3D(turn.scaled_local(size), at))


## Where the crystals are: the place, and a number that is negative on the left (looking down).
static func spots(river: River, fork: RiverFork, side: int, edges: Callable) -> PackedVector4Array:
	var list: PackedVector4Array = PackedVector4Array()
	var y: float = fork.start + FROM + 5.0
	var number: int = roundi(fork.start)
	while y < fork.end - TO - 5.0:
		number += 1
		var land: Vector2 = edges.call(fork, y)
		var is_outer: bool = number % 2 == 0
		var way: float = float(side) if is_outer else -float(side)
		var edge: float = river.center_at(y) + float(side) * river.half_width_at(y)
		if not is_outer:
			edge = land.y if side > 0 else land.x
		if is_outer or land.y - land.x > FOOTING * 2.0:
			var lift: float = 1.6 if number % 3 != 0 else 4.0
			var water: float = RiverScenery.surface_height(river, y)
			list.append(Vector4(edge + way * 0.75, water + lift, -y, way * float(number)))
		y += CRYSTAL_STEP * lerpf(0.7, 1.4, RiverScenery.hash_of(number * 19))
	return list


## Crystals that shine by themselves.
static func crystals(tool: SurfaceTool, places: PackedVector4Array) -> void:
	for place: Vector4 in places:
		_bunch(tool, Vector3(place.x, place.y, place.z), signf(place.w), absi(roundi(place.w)))


static func _bunch(tool: SurfaceTool, foot: Vector3, way: float, number: int) -> void:
	var color: Color = CRYSTALS[number / 2 % CRYSTALS.size()]
	for spike: int in 7:
		var dice: float = RiverScenery.hash_of(number * 41 + spike)
		var lean: Basis = Basis(Vector3.BACK, way * lerpf(0.15, 1.25, dice))
		lean *= Basis(Vector3.RIGHT, (float(spike) - 3.0) * 0.33)
		var tall: float = lerpf(0.6, 1.9, RiverScenery.hash_of(number * 43 + spike))
		var wide: float = 0.07 + tall * 0.11
		var tone: Color = color.darkened(0.35 * dice)
		var ring: PackedVector3Array = PackedVector3Array()
		for corner: int in 5:
			var around: float = TAU * float(corner) / 5.0
			ring.append(Vector3(cos(around) * wide, 0.0, sin(around) * wide))
		for corner: int in 5:
			var one: Vector3 = ring[corner]
			var two: Vector3 = ring[(corner + 1) % 5]
			var up: Vector3 = Vector3(0.0, tall * 0.72, 0.0)
			var shade: Color = tone.darkened(0.12 * float(corner % 3))
			var hint: Vector3 = lean * (one + two)
			var low: Array[Vector3] = [
				foot + lean * one,
				foot + lean * two,
				foot + lean * (two + up),
				foot + lean * (one + up)
			]
			MeshKit.tri(tool, low[0], low[1], low[2], shade, hint)
			MeshKit.tri(tool, low[0], low[2], low[3], shade, hint)
			var tip: Vector3 = foot + lean * Vector3(0.0, tall, 0.0)
			MeshKit.tri(tool, low[3], low[2], tip, shade.lightened(0.35), hint)


## Stone with more grain than wood or paint has.
static func rock() -> ShaderMaterial:
	var paint: ShaderMaterial = MeshKit.solid().duplicate()
	paint.set_shader_parameter("grain", 0.95)
	return paint


## Brighter than paint, so it shines in the dark.
static func shine() -> StandardMaterial3D:
	var paint: StandardMaterial3D = MeshKit.material().duplicate()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(1.9, 1.9, 1.9)
	return paint


static func _dice(row: int, column: int, way: int) -> float:
	return RiverScenery.hash_of(row * 131 + column * 17 + way * 7 + 900)
