class_name BoatModel
extends Node3D
## The chunky rowing boat, built in code: lofted hull, deck, seats, oars that sweep and
## dip, and the add-ons bought in the shop. Model space: +X is the right side, -Z the bow.

const DECK_Y: float = 0.12
const OAR_PIVOT_Y: float = 0.66
const SWEEP: float = 0.62
## Rowers sit this far toward the bow of their seat's middle, facing the stern.
const SEAT_BACK: float = 0.3
const BLADE_AT: float = 2.55
const HANDLE_AT: float = -0.72
const DIP_IN: float = 0.3
const DIP_OUT: float = -0.2
## Hull sections from stern to bow: position along the boat, half width, keel and rail height.
const SECTIONS: Array[Vector4] = [
	Vector4(-3.7, 0.85, -0.2, 0.62),
	Vector4(-3.3, 1.25, -0.42, 0.52),
	Vector4(-1.5, 1.45, -0.5, 0.48),
	Vector4(0.6, 1.45, -0.5, 0.48),
	Vector4(2.3, 1.22, -0.42, 0.54),
	Vector4(3.4, 0.7, -0.25, 0.68),
	Vector4(4.0, 0.1, 0.05, 0.86),
]
## The washtub: an oval of staves, deep, widest in the middle, round at both ends.
const TUB_SECTIONS: Array[Vector4] = [
	Vector4(-3.55, 0.55, -0.12, 0.92),
	Vector4(-3.35, 0.61, -0.36, 0.90),
	Vector4(-2.90, 1.07, -0.54, 0.87),
	Vector4(-2.20, 1.45, -0.69, 0.84),
	Vector4(-1.20, 1.74, -0.80, 0.82),
	Vector4(0.00, 1.85, -0.84, 0.82),
	Vector4(1.20, 1.74, -0.80, 0.82),
	Vector4(2.20, 1.45, -0.69, 0.84),
	Vector4(2.90, 1.07, -0.54, 0.87),
	Vector4(3.35, 0.61, -0.36, 0.90),
	Vector4(3.55, 0.55, -0.12, 0.92),
]
## The barge: long and flat, square ends, low sides.
const BARGE_SECTIONS: Array[Vector4] = [
	Vector4(-3.95, 1.3, -0.22, 0.5),
	Vector4(-3.7, 1.45, -0.4, 0.44),
	Vector4(-1.5, 1.5, -0.42, 0.42),
	Vector4(1.5, 1.5, -0.42, 0.42),
	Vector4(3.5, 1.45, -0.4, 0.44),
	Vector4(4.05, 1.25, -0.12, 0.58),
]
const HULL_COLOR: Color = Color("e4572e")
const TRIM_COLOR: Color = Color("fff1d0")
## Paint and trim per HullDefs index, as one flat list: paint, trim, paint, trim...
const HULL_PAINTS: PackedColorArray = [
	Color("e4572e"),
	Color("fff1d0"),
	Color("b8743c"),
	Color("4a5560"),
	Color("2f7d5b"),
	Color("f2c14e")
]
const WOOD: Color = Color("d9a066")
const WOOD_DARK: Color = Color("9c6b3c")
const DUCK_BLADE: Color = Color("e8c98a")

## Water in the boat: the level when dry and when it is full.
const WATER_LOW: float = 0.1
const WATER_HIGH: float = 0.46

var _oars: Array[Node3D] = []
var _sections: Array[Vector4] = SECTIONS
var _paint: Color = HULL_COLOR
var _trim: Color = TRIM_COLOR
var _kind: int = 0
var _water: MeshInstance3D
var _water_paint: StandardMaterial3D


## levels: ShopCatalog id to level, so bought parts show on the boat. players: that many
## blades wear the shirt colors of the crew, the ducks row with plain ones.
## hull: HullDefs index, each boat has its own shape and paint.
func build(seat_count: int, levels: Dictionary, players: int = 1, hull: int = 0) -> void:
	_kind = clampi(hull, 0, HullDefs.count() - 1)
	_sections = [SECTIONS, TUB_SECTIONS, BARGE_SECTIONS][_kind]
	_paint = HULL_PAINTS[_kind * 2]
	_trim = HULL_PAINTS[_kind * 2 + 1]
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_oars.clear()
	var tool: SurfaceTool = MeshKit.begin()
	_hull(tool, Loose.number(levels, "hull_plates"))
	_deck(tool, seat_count)
	_addons(tool, levels)
	add_child(MeshKit.instance(tool))
	for seat: int in seat_count:
		var oar: Node3D = _make_oar(
			BoatSpec.seat_side(seat),
			Loose.number(levels, "big_blades"),
			CharacterModel.SHIRTS[seat] if seat < players else DUCK_BLADE
		)
		var at: Vector2 = BoatSpec.seat_position(seat)
		oar.position = Vector3(float(BoatSpec.seat_side(seat)) * 1.42, OAR_PIVOT_Y, -at.y)
		add_child(oar)
		_oars.append(oar)

	_water = _bilge()
	add_child(_water)


## level 0..1 of the water in the boat, slosh tilts it against the roll of the hull.
func set_water(level: float, slosh: float, color: Color) -> void:
	_water.visible = level > 0.01
	_water.position.y = lerpf(WATER_LOW, WATER_HIGH, pow(level, 0.8))
	_water.rotation.z = slosh
	_water_paint.albedo_color = Color(color, 0.78)


func _bilge() -> MeshInstance3D:
	var tool: SurfaceTool = MeshKit.begin()
	for index: int in _sections.size() - 1:
		var a: Vector4 = _sections[index]
		var b: Vector4 = _sections[index + 1]
		var wide_a: float = maxf(a.y - 0.15, 0.0)
		var wide_b: float = maxf(b.y - 0.15, 0.0)
		MeshKit.quad(
			tool,
			Vector3(-wide_a, 0.0, -a.x),
			Vector3(wide_a, 0.0, -a.x),
			Vector3(wide_b, 0.0, -b.x),
			Vector3(-wide_b, 0.0, -b.x),
			Color.WHITE,
			Vector3.UP
		)
	_water_paint = StandardMaterial3D.new()
	_water_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_paint.roughness = 0.25
	_water_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = _water_paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Poses one oar from the sim's phase (OarSim.Phase), progress 0..1 and stroke direction.
func pose_oar(seat: int, phase: int, progress: float, direction: int, wobble: float) -> void:
	if seat >= _oars.size():
		return
	var side: float = float(BoatSpec.seat_side(seat))
	var sweep: float = SWEEP
	var dip: float = DIP_OUT
	match phase:
		OarSim.Phase.PULL:
			sweep = lerpf(SWEEP, -SWEEP, progress)
			dip = DIP_IN * minf(minf(progress * 7.0, (1.0 - progress) * 9.0), 1.0)
		OarSim.Phase.BRACE:
			sweep = -SWEEP * 0.4
			dip = DIP_IN * 1.15
		OarSim.Phase.RECOVER:
			sweep = lerpf(-SWEEP, SWEEP, smoothstep(0.0, 1.0, progress))
			dip = DIP_OUT - sin(progress * PI) * 0.12
	sweep *= float(direction)
	_oars[seat].rotation = Vector3(0.0, sweep * side, (-dip + wobble) * side)


## World position of the blade of an oar, for splashes.
func blade_position(seat: int) -> Vector3:
	if seat >= _oars.size():
		return global_position
	var side: float = float(BoatSpec.seat_side(seat))
	return _oars[seat].to_global(Vector3(side * BLADE_AT, 0.0, 0.0))


## World position of the grip, where the rower's hands go.
func handle_position(seat: int) -> Vector3:
	if seat >= _oars.size():
		return global_position
	var side: float = float(BoatSpec.seat_side(seat))
	return _oars[seat].to_global(Vector3(side * HANDLE_AT, 0.0, 0.0))


func _hull(tool: SurfaceTool, plates: int) -> void:
	for index: int in _sections.size() - 1:
		var a: Vector4 = _sections[index]
		var b: Vector4 = _sections[index + 1]
		for side: float in [-1.0, 1.0]:
			var out: Vector3 = Vector3(side, -0.3, 0.0)
			var keel_a: Vector3 = Vector3(0.0, a.z, -a.x)
			var keel_b: Vector3 = Vector3(0.0, b.z, -b.x)
			var chine_a: Vector3 = Vector3(side * a.y * 0.78, a.z * 0.35, -a.x)
			var chine_b: Vector3 = Vector3(side * b.y * 0.78, b.z * 0.35, -b.x)
			var belt_a: Vector3 = Vector3(side * a.y * 0.97, a.w - 0.2, -a.x)
			var belt_b: Vector3 = Vector3(side * b.y * 0.97, b.w - 0.2, -b.x)
			var rail_a: Vector3 = Vector3(side * a.y, a.w, -a.x)
			var rail_b: Vector3 = Vector3(side * b.y, b.w, -b.x)
			var in_a: Vector3 = Vector3(side * (a.y - 0.14), a.w, -a.x)
			var in_b: Vector3 = Vector3(side * (b.y - 0.14), b.w, -b.x)
			var deck_a: Vector3 = Vector3(side * (a.y - 0.16), DECK_Y, -a.x)
			var deck_b: Vector3 = Vector3(side * (b.y - 0.16), DECK_Y, -b.x)
			var plate: Color = Color("9aa5b1") if plates > 0 and index % 2 == 1 else _paint
			var bottom: Color = _paint.darkened(0.25)
			if _kind == 1:
				# Staves of the tub, every other one a shade darker, and an iron hoop below.
				plate = _paint.darkened(0.14 * float(index % 2)) if plates == 0 else plate
				bottom = _trim
			MeshKit.quad(tool, keel_a, keel_b, chine_b, chine_a, bottom, out)
			MeshKit.quad(tool, chine_a, chine_b, belt_b, belt_a, plate, out)
			MeshKit.quad(tool, belt_a, belt_b, rail_b, rail_a, _trim, out)
			MeshKit.quad(tool, rail_a, rail_b, in_b, in_a, _trim.darkened(0.08), Vector3.UP)
			MeshKit.quad(tool, in_a, in_b, deck_b, deck_a, WOOD_DARK, -out)
			var mid_a: Vector3 = Vector3(0.0, DECK_Y, -a.x)
			var mid_b: Vector3 = Vector3(0.0, DECK_Y, -b.x)
			var plank: Color = WOOD.darkened(0.07 * float(index % 2))
			MeshKit.quad(tool, mid_a, mid_b, deck_b, deck_a, plank, Vector3.UP)
	var stern: Vector4 = _sections[0]
	MeshKit.quad(
		tool,
		Vector3(-stern.y, stern.w, -stern.x),
		Vector3(stern.y, stern.w, -stern.x),
		Vector3(stern.y * 0.78, stern.z * 0.35, -stern.x),
		Vector3(-stern.y * 0.78, stern.z * 0.35, -stern.x),
		_paint.darkened(0.1),
		Vector3.BACK
	)
	var bow: Vector4 = _sections[_sections.size() - 1]
	if bow.y > 0.3:
		# A blunt bow needs its own wall.
		MeshKit.quad(
			tool,
			Vector3(bow.y, bow.w, -bow.x),
			Vector3(-bow.y, bow.w, -bow.x),
			Vector3(-bow.y * 0.78, bow.z * 0.35, -bow.x),
			Vector3(bow.y * 0.78, bow.z * 0.35, -bow.x),
			_paint.darkened(0.1),
			Vector3.FORWARD
		)
	if _kind == 2:
		# Bumpers of old tyres along the sides of the barge.
		for z: float in [-2.4, 0.0, 2.4]:
			for side: float in [-1.0, 1.0]:
				MeshKit.blob(
					tool, Vector3(side * 1.52, 0.2, z), Vector3(0.14, 0.26, 0.26), Color("2b2b2b")
				)


func _deck(tool: SurfaceTool, seat_count: int) -> void:
	for seat: int in seat_count:
		var at: Vector2 = BoatSpec.seat_position(seat)
		MeshKit.box(
			tool,
			Vector3(at.x, DECK_Y + 0.17, -at.y),
			Vector3(0.7, 0.34, 0.6),
			WOOD_DARK,
			Basis.IDENTITY,
			WOOD
		)
		var side: float = float(BoatSpec.seat_side(seat))
		MeshKit.box(
			tool, Vector3(side * 1.4, 0.56, -at.y), Vector3(0.16, 0.22, 0.2), Color("4a4a4a")
		)
	# Cargo mat so players see where crates ride.
	MeshKit.box(tool, Vector3(0.0, DECK_Y + 0.015, 0.0), Vector3(2.0, 0.03, 3.7), Color("f2c14e"))
	MeshKit.box(
		tool, Vector3(0.0, DECK_Y + 0.02, 0.0), Vector3(1.8, 0.035, 3.5), WOOD.lightened(0.12)
	)


func _addons(tool: SurfaceTool, levels: Dictionary) -> void:
	for level: int in Loose.number(levels, "high_rails"):
		var y: float = 0.72 + 0.2 * float(level)
		for side: float in [-1.0, 1.0]:
			MeshKit.box(tool, Vector3(side * 1.36, y, 0.0), Vector3(0.1, 0.1, 4.2), Color("4cc9f0"))
			for post: int in 4:
				var z: float = -1.8 + 1.2 * float(post)
				MeshKit.box(
					tool, Vector3(side * 1.36, y - 0.12, z), Vector3(0.08, 0.26, 0.08), TRIM_COLOR
				)
	if Loose.number(levels, "grippy_deck") > 0:
		for stripe: int in 6:
			var z: float = -1.5 + 0.6 * float(stripe)
			MeshKit.box(
				tool, Vector3(0.0, DECK_Y + 0.045, z), Vector3(1.8, 0.02, 0.12), Color("3a3a3a")
			)
	if Loose.number(levels, "sail") > 0:
		MeshKit.prism(tool, Vector3(0.0, DECK_Y, -3.0), 0.09, 0.07, 3.6, 6, WOOD_DARK)
		MeshKit.tri(
			tool,
			Vector3(0.0, 3.6, -3.0),
			Vector3(0.0, 1.0, -3.0),
			Vector3(0.0, 1.2, -1.3),
			Color("ff7eb6"),
			Vector3.RIGHT
		)
	if Loose.number(levels, "horn") > 0:
		MeshKit.prism(tool, Vector3(0.5, 0.9, -3.3), 0.08, 0.3, 0.5, 8, Color("ffc93c"))
	if Loose.number(levels, "anchor") > 0:
		MeshKit.box(tool, Vector3(-0.6, 0.5, -3.45), Vector3(0.12, 0.6, 0.12), Color("3c4650"))
		MeshKit.box(tool, Vector3(-0.6, 0.25, -3.45), Vector3(0.5, 0.12, 0.12), Color("3c4650"))
	if Loose.number(levels, "keel") > 0:
		MeshKit.box(tool, Vector3(0.0, -0.7, 0.5), Vector3(0.1, 0.5, 3.0), Color("3d8fd1"))


func _make_oar(side: int, blades: int, paint: Color) -> Node3D:
	var pivot: Node3D = Node3D.new()
	var tool: SurfaceTool = MeshKit.begin()
	# Everything runs along X, away from the boat on the oar's side.
	var out: float = float(side)
	var along: Basis = Basis(Vector3.FORWARD, PI * 0.5 * out)
	var start: Vector3 = Vector3(HANDLE_AT * out, 0.0, 0.0)
	var grip: Vector3 = start - Vector3(0.2 * out, 0.0, 0.0)
	MeshKit.prism_along(tool, start, along, Vector2(0.085, 0.075), BLADE_AT - HANDLE_AT, WOOD)
	MeshKit.prism_along(tool, grip, along, Vector2(0.1, 0.1), 0.42, WOOD_DARK)
	var collar: Vector3 = Vector3(-0.1 * out, 0.0, 0.0)
	MeshKit.prism_along(tool, collar, along, Vector2(0.12, 0.12), 0.2, Color("4a4a4a"))
	var width: float = 0.3 + 0.06 * float(blades)
	var blade: Vector3 = Vector3(BLADE_AT * out, 0.0, 0.0)
	MeshKit.blob(tool, blade, Vector3(0.62, 0.07, width), paint)
	MeshKit.blob(
		tool,
		blade + Vector3(0.3 * out, 0.0, 0.0),
		Vector3(0.3, 0.075, width * 0.8),
		Color("fff6e0")
	)
	pivot.add_child(MeshKit.instance(tool))
	return pivot
