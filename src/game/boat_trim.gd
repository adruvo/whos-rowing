class_name BoatTrim
extends RefCounted
## The small things that make a boat read up close: a rounded rubbing strake on the rail,
## cleats, a coil of rope with its line to the bow, scuffs of old knocks below the rail; the
## shell's splash board, slides and fin; the raft's rope lashings, knots and sawn log ends.
## Built in code into the boat's one mesh, model space as in BoatModel.

const ROPE: Color = Color("cdb07a")
const ROPE_DARK: Color = Color("a88a55")
const IRON: Color = Color("3d4148")
const LOG_ENDS: Color = Color("e2c08d")
const RINGS: Color = Color("b8874f")
## Scuffs per hull side as (section, start along it, length, height between chine and rail).
const SCUFFS: PackedVector4Array = [
	Vector4(1, 0.2, 0.35, 0.35),
	Vector4(2, 0.55, 0.25, 0.6),
	Vector4(3, 0.1, 0.3, 0.3),
	Vector4(4, 0.4, 0.4, 0.5),
]


## sections: the hull shape (BoatModel.SECTIONS and friends), kind: HullDefs index.
static func add(
	tool: SurfaceTool,
	kind: int,
	sections: Array[Vector4],
	paint: Color,
	trim: Color,
	seat_count: int
) -> void:
	if kind == 4:
		_raft(tool)
		return
	_strake(tool, sections, trim)
	_seams(tool, sections, paint)
	_scuffs(tool, sections, paint)
	_cleats(tool, sections)
	_coil(tool, sections)
	if kind == 3:
		_shell(tool, sections, seat_count)


## What kits bring that is no part of BoatModel: the hatch of the hold and the net at the bow.
static func add_kits(tool: SurfaceTool, upgrades: Dictionary) -> void:
	var deck: float = BoatModel.DECK_Y
	if KitDefs.step_of(upgrades, "smuggler") > 0:
		MeshKit.box(tool, Vector3(0.0, deck + 0.05, 0.0), Vector3(1.1, 0.05, 1.1), IRON)
		MeshKit.box(tool, Vector3(0.0, deck + 0.07, 0.0), Vector3(0.98, 0.05, 0.98), LOG_ENDS)
		for side: float in [-1.0, 1.0]:
			MeshKit.box(tool, Vector3(side * 0.3, deck + 0.1, 0.0), Vector3(0.08, 0.02, 1.0), IRON)
	if KitDefs.step_of(upgrades, "fisher") > 1:
		for knot: int in 5:
			var at: float = -0.6 + 0.3 * float(knot)
			var rope: Vector3 = Vector3(1.25, 0.3, -2.7 + at)
			MeshKit.box(tool, rope, Vector3(0.03, 0.7, 0.03), ROPE)
			MeshKit.box(
				tool, Vector3(1.25, 0.05 + 0.13 * float(knot), -2.7), Vector3(0.03, 0.03, 1.3), ROPE
			)


## A rounded cap along the top of each rail, a shade darker than the trim: the bevel the
## light catches.
static func _strake(tool: SurfaceTool, sections: Array[Vector4], trim: Color) -> void:
	for index: int in sections.size() - 1:
		var a: Vector4 = sections[index]
		var b: Vector4 = sections[index + 1]
		for side: float in [-1.0, 1.0]:
			var from: Vector3 = Vector3(side * (a.y - 0.04), a.w + 0.02, -a.x)
			var to: Vector3 = Vector3(side * (b.y - 0.04), b.w + 0.02, -b.x)
			_pole(tool, from, to, 0.055, trim.darkened(0.12))


## The hull is built of planks: a dark seam with a lit edge above it, twice on every side,
## so the light runs along the boat like on lapped boards.
static func _seams(tool: SurfaceTool, sections: Array[Vector4], paint: Color) -> void:
	for index: int in sections.size() - 1:
		var a: Vector4 = sections[index]
		var b: Vector4 = sections[index + 1]
		for side: float in [-1.0, 1.0]:
			var out: Vector3 = Vector3(side * 0.008, 0.0, 0.0)
			for v: float in [0.34, 0.67]:
				var bands: Array[Vector3] = [Vector3(v - 0.035, v, 0.0), Vector3(v, v + 0.03, 1.0)]
				for band: Vector3 in bands:
					var tint: Color = paint.darkened(0.25) if band.z < 0.5 else paint.lightened(0.1)
					MeshKit.quad(
						tool,
						side_point(a, b, side, 0.0, band.x) + out,
						side_point(a, b, side, 1.0, band.x) + out,
						side_point(a, b, side, 1.0, band.y) + out,
						side_point(a, b, side, 0.0, band.y) + out,
						tint,
						Vector3(side, 0.0, 0.0)
					)


## Old knocks: patches of scraped paint below the rail, each boat side a little different.
static func _scuffs(tool: SurfaceTool, sections: Array[Vector4], paint: Color) -> void:
	for scuff: Vector4 in SCUFFS:
		var index: int = int(scuff.x)
		if index + 1 >= sections.size():
			continue
		var a: Vector4 = sections[index]
		var b: Vector4 = sections[index + 1]
		for side: float in [-1.0, 1.0]:
			var lift: float = scuff.w if side > 0.0 else 1.0 - scuff.w * 0.8
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var u: float = scuff.y + scuff.z * corner.x
				var v: float = clampf(lift * 0.7 + 0.12 * corner.y, 0.05, 0.85)
				corners.append(side_point(a, b, side, u, v) + Vector3(side * 0.012, 0.0, 0.0))
			var tint: Color = paint.darkened(0.22).lerp(Color("8a7a66"), 0.25)
			MeshKit.quad(
				tool, corners[0], corners[1], corners[2], corners[3], tint, Vector3(side, -0.3, 0.0)
			)


## A point on the painted side of the hull between two sections: u along, v from chine (0)
## to the belt below the rail (1).
static func side_point(a: Vector4, b: Vector4, side: float, u: float, v: float) -> Vector3:
	var chine: Vector3 = Vector3(side * a.y * 0.78, a.z * 0.35, -a.x).lerp(
		Vector3(side * b.y * 0.78, b.z * 0.35, -b.x), u
	)
	var belt: Vector3 = Vector3(side * a.y * 0.97, a.w - 0.2, -a.x).lerp(
		Vector3(side * b.y * 0.97, b.w - 0.2, -b.x), u
	)
	return chine.lerp(belt, v)


## Iron cleats on the rail near both ends, where a rope would be tied.
static func _cleats(tool: SurfaceTool, sections: Array[Vector4]) -> void:
	for index: int in [1, sections.size() - 2]:
		var at: Vector4 = sections[index]
		for side: float in [-1.0, 1.0]:
			var top: Vector3 = Vector3(side * (at.y - 0.08), at.w + 0.09, -at.x)
			MeshKit.box(tool, top, Vector3(0.07, 0.05, 0.3), IRON)
			MeshKit.box(tool, top - Vector3(0.0, 0.04, 0.0), Vector3(0.06, 0.05, 0.1), IRON)


## A coil of rope on the deck near the bow and its line running to the bow cleat.
static func _coil(tool: SurfaceTool, sections: Array[Vector4]) -> void:
	var near_bow: Vector4 = sections[sections.size() - 2]
	var center: Vector3 = Vector3(
		-maxf(near_bow.y - 0.45, 0.12), BoatModel.DECK_Y + 0.05, -(near_bow.x - 0.55)
	)
	var radius: float = clampf(near_bow.y * 0.28, 0.12, 0.22)
	for turn: int in 3:
		var ring: float = radius - 0.035 * float(turn)
		var lift: Vector3 = Vector3(0.0, 0.055 * float(turn), 0.0)
		var color: Color = ROPE if turn % 2 == 0 else ROPE_DARK
		var steps: int = 12
		for step: int in steps:
			var angle_a: float = TAU * float(step) / float(steps)
			var angle_b: float = TAU * float(step + 1) / float(steps)
			_pole(
				tool,
				center + lift + Vector3(cos(angle_a), 0.0, sin(angle_a)) * ring,
				center + lift + Vector3(cos(angle_b), 0.0, sin(angle_b)) * ring,
				0.032,
				color
			)
	var cleat: Vector3 = Vector3(-(near_bow.y - 0.08), near_bow.w + 0.1, -near_bow.x)
	var start: Vector3 = center + Vector3(radius, 0.1, 0.0)
	var sag: Vector3 = start.lerp(cleat, 0.5) + Vector3(0.0, -0.05, 0.0)
	_pole(tool, start, sag, 0.028, ROPE)
	_pole(tool, sag, cleat, 0.028, ROPE)


## The racing shell: a V-shaped splash board ahead of the crew, seat slides, foot boards and
## a small fin under the stern.
static func _shell(tool: SurfaceTool, sections: Array[Vector4], seat_count: int) -> void:
	var front: float = -sections[sections.size() - 2].x + 0.4
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			tool,
			Vector3(side * 0.3, sections[3].w + 0.08, front + 0.3),
			Vector3(0.7, 0.16, 0.04),
			Color("f4f1e8"),
			Basis(Vector3.UP, -side * 0.55)
		)
	for seat: int in seat_count:
		var at: Vector2 = BoatSpec.seat_position(seat)
		for x: float in [-0.22, 0.22]:
			MeshKit.box(
				tool,
				Vector3(at.x + x, BoatModel.DECK_Y + 0.03, -at.y),
				Vector3(0.04, 0.04, 1.1),
				IRON
			)
		MeshKit.box(
			tool,
			Vector3(at.x, BoatModel.DECK_Y + 0.16, -at.y + 0.85),
			Vector3(0.55, 0.3, 0.05),
			BoatModel.WOOD_DARK,
			Basis(Vector3.RIGHT, -0.6)
		)
	var stern: float = -sections[1].x - 0.5
	MeshKit.box(tool, Vector3(0.0, -0.42, stern), Vector3(0.03, 0.22, 0.34), IRON)


## The raft: rope lashed round every log at the beams, knots in the logs, rings on the cut
## ends and a coil of spare rope.
static func _raft(tool: SurfaceTool) -> void:
	var along: Basis = Basis(Vector3.RIGHT, -PI * 0.5)
	for beam: int in 7:
		var x: float = -1.38 + 0.46 * float(beam)
		for z: float in [-2.6, 2.6]:
			for offset: float in [-0.22, 0.22]:
				MeshKit.prism_along(
					tool,
					Vector3(x, -0.08, z + offset + 0.04),
					along,
					Vector2(0.255, 0.255),
					0.08,
					ROPE if beam % 2 == 0 else ROPE_DARK
				)
		for end: float in [-3.65, 3.65]:
			MeshKit.blob(tool, Vector3(x, -0.08, end), Vector3(0.12, 0.12, 0.04), RINGS)
		# Knots where branches were: two per log, never in the same place.
		for knot: int in 2:
			var z_knot: float = -1.9 + 2.9 * float(knot) + 0.5 * float((beam * 3 + knot) % 4)
			MeshKit.blob(
				tool,
				Vector3(x + 0.05 * float(beam % 2), 0.15, z_knot),
				Vector3(0.07, 0.03, 0.09),
				Color("6b4b2a")
			)
	var corner: Array[Vector4] = [Vector4(-3.7, 1.6, -0.1, 0.3), Vector4(2.6, 1.6, -0.1, 0.1)]
	corner.append(Vector4(3.7, 1.6, -0.1, 0.3))
	_coil(tool, corner)


## A round rope or rod from one point to another.
static func _pole(
	tool: SurfaceTool, from: Vector3, to: Vector3, radius: float, color: Color
) -> void:
	var length: float = from.distance_to(to)
	if length < 0.001:
		return
	var up: Vector3 = (to - from) / length
	var side: Vector3 = up.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	var basis: Basis = Basis(side, up, side.cross(up).normalized())
	MeshKit.prism_along(tool, from, basis, Vector2(radius, radius), length, color)
