class_name CrewBody
extends RefCounted
## The shapes of a rower, turned like on a lathe: chest, hips, arms with rolled sleeves, hands
## that can grip, boots, and hair. Every seat has its own build, clothes and hair, so the crew is
## told apart from behind and in the dark. Ducks get their own parts.

## Hips and shoulders above the feet, in the space of the body.
const WAIST: float = 0.36
const SHOULDER: Vector3 = Vector3(0.31, 0.37, 0.0)
const HIP: Vector3 = Vector3(0.15, 0.27, -0.04)
const ARM: Vector2 = Vector2(0.29, 0.27)
const LEG: Vector2 = Vector2(0.18, 0.18)
const PANTS: Color = Color("33415f")
const CREAM: Color = Color("fff6e0")
const ROPE: Color = Color("e3b76a")
const LEATHER: Color = Color("5a3a22")
const DUCK_COLOR: Color = Color("ffc91f")
const DUCK_FOOT: Color = Color("ff8a2b")
## Width, height and head of a build, one per seat: broad, tall, round, small.
const BUILDS: PackedVector3Array = [
	Vector3(1.06, 1.0, 1.0),
	Vector3(0.9, 1.13, 0.95),
	Vector3(1.16, 0.95, 1.03),
	Vector3(0.94, 0.9, 1.04),
]


static func build_of(slot: int) -> Vector3:
	return BUILDS[posmod(slot, BUILDS.size())]


## A round shape turned around the Y axis of a basis. rows: height and radius, bottom to top.
## colors: one per ring between two rows. deep: how thick it is from front to back.
static func lathe(
	tool: SurfaceTool,
	at: Vector3,
	rows: PackedVector2Array,
	colors: PackedColorArray,
	deep: float = 1.0,
	basis: Basis = Basis.IDENTITY,
	sides: int = 16
) -> void:
	for ring: int in rows.size() - 1:
		var low: Vector2 = rows[ring]
		var high: Vector2 = rows[ring + 1]
		var color: Color = colors[mini(ring, colors.size() - 1)]
		var normals: PackedVector2Array = [_slope(rows, ring), _slope(rows, ring + 1)]
		for side: int in sides:
			for corner: Vector2i in [
				Vector2i(0, 0),
				Vector2i(1, 0),
				Vector2i(1, 1),
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(0, 1),
			]:
				var angle: float = TAU * float(side + corner.x) / float(sides)
				var row: Vector2 = low if corner.y == 0 else high
				var lean: Vector2 = normals[corner.y]
				var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
				var normal: Vector3 = Vector3(out.x * lean.x, lean.y, out.z * lean.x / deep)
				normal = (basis * normal).normalized()
				tool.set_color(Color(color.darkened(0.12 * clampf(-normal.y, 0.0, 1.0)), color.a))
				tool.set_normal(normal)
				tool.add_vertex(at + basis * Vector3(out.x * row.y, row.x, out.z * row.y * deep))


## The normal of a turned shape at a row: how much it looks outward (x) and up (y).
static func _slope(rows: PackedVector2Array, index: int) -> Vector2:
	var before: Vector2 = rows[maxi(index - 1, 0)]
	var after: Vector2 = rows[mini(index + 1, rows.size() - 1)]
	return Vector2(after.x - before.x, before.y - after.y).normalized()


## Everything that stays on the seat: trousers and belt.
static func hips(tool: SurfaceTool, slot: int, shirt: Color) -> void:
	var cloth: Color = PANTS if slot % 4 != 1 else Color("c9b48a")
	if slot % 4 == 3:
		cloth = Color("6d4c5e")
	lathe(
		tool,
		Vector3.ZERO,
		[
			Vector2(0.12, 0.05),
			Vector2(0.15, 0.2),
			Vector2(0.22, 0.29),
			Vector2(0.31, 0.32),
			Vector2(0.4, 0.31),
			Vector2(0.43, 0.2),
		],
		[cloth],
		0.9
	)
	if slot % 4 != 2:
		lathe(
			tool,
			Vector3.ZERO,
			[
				Vector2(0.335, 0.32),
				Vector2(0.34, 0.335),
				Vector2(0.39, 0.335),
				Vector2(0.395, 0.31)
			],
			[LEATHER],
			0.9
		)
		var brass: Color = MeshKit.glossy(Color("e8b84a"), 0.7)
		MeshKit.box(tool, Vector3(0.0, 0.365, -0.305), Vector3(0.11, 0.08, 0.03), brass)
	else:
		lathe(tool, Vector3.ZERO, [Vector2(0.38, 0.3), Vector2(0.44, 0.31)], [shirt], 0.9)


## Chest and clothes, from the waist (the origin) up to the neck.
static func chest(tool: SurfaceTool, slot: int, shirt: Color, skin: Color) -> void:
	var rows: PackedVector2Array = [
		Vector2(-0.05, 0.28),
		Vector2(0.03, 0.325),
		Vector2(0.1, 0.335),
		Vector2(0.17, 0.335),
		Vector2(0.24, 0.325),
		Vector2(0.31, 0.3),
		Vector2(0.37, 0.26),
		Vector2(0.42, 0.19),
		Vector2(0.46, 0.12),
	]
	var plain: PackedColorArray = [shirt]
	match slot % 4:
		0:
			# A striped sailor shirt with a neckerchief and the square collar on the back.
			var stripes: PackedColorArray = []
			for row: int in rows.size() - 1:
				stripes.append(shirt if row % 2 == 0 else CREAM)
			lathe(tool, Vector3.ZERO, rows, stripes, 0.86)
			_neckerchief(tool, shirt.darkened(0.28))
			MeshKit.box(
				tool,
				Vector3(0.0, 0.31, 0.262),
				Vector3(0.36, 0.24, 0.03),
				PANTS,
				Basis(Vector3.RIGHT, -0.32),
				PANTS.lightened(0.12)
			)
		1:
			# A swimming vest: fat rolls of cork with straps and a rope.
			lathe(tool, Vector3.ZERO, rows, [CREAM], 0.84)
			for roll: int in 3:
				var y: float = 0.05 + 0.115 * float(roll)
				lathe(
					tool,
					Vector3(0.0, y, 0.0),
					[
						Vector2(-0.055, 0.33),
						Vector2(-0.035, 0.375),
						Vector2(0.0, 0.39),
						Vector2(0.035, 0.375),
						Vector2(0.055, 0.33),
					],
					[MeshKit.glossy(shirt, 0.25)],
					0.86
				)
			for side: float in [-1.0, 1.0]:
				MeshKit.blob(
					tool, Vector3(side * 0.19, 0.39, 0.0), Vector3(0.07, 0.05, 0.24), shirt
				)
			MeshKit.box(tool, Vector3(0.0, 0.16, -0.34), Vector3(0.05, 0.3, 0.02), CREAM)
			MeshKit.blob(tool, Vector3(0.0, 0.16, -0.355), Vector3(0.05, 0.035, 0.03), ROPE)
		2:
			# Dungarees over a shirt.
			lathe(tool, Vector3.ZERO, rows, plain, 0.92)
			var denim: Color = Color("3b5a8c")
			lathe(
				tool,
				Vector3.ZERO,
				[
					Vector2(-0.06, 0.31),
					Vector2(0.0, 0.345),
					Vector2(0.09, 0.352),
					Vector2(0.1, 0.33)
				],
				[denim],
				0.92
			)
			MeshKit.blob(tool, Vector3(0.0, 0.16, -0.24), Vector3(0.2, 0.15, 0.09), denim)
			MeshKit.box(
				tool, Vector3(0.0, 0.15, -0.325), Vector3(0.15, 0.1, 0.02), denim.lightened(0.14)
			)
			for side: float in [-1.0, 1.0]:
				_strap(tool, side, denim)
				MeshKit.blob(
					tool,
					Vector3(side * 0.15, 0.26, -0.285),
					Vector3.ONE * 0.032,
					MeshKit.glossy(Color("e8b84a"), 0.7),
					Basis(),
					8,
					6
				)
		_:
			# A thick jumper with a pattern band and a rolled neck.
			var knit: PackedColorArray = [
				shirt.darkened(0.2), shirt, shirt, CREAM, shirt.darkened(0.25), CREAM, shirt, shirt
			]
			lathe(tool, Vector3.ZERO, rows, knit, 0.88)
			lathe(
				tool,
				Vector3(0.0, 0.41, 0.0),
				[
					Vector2(-0.03, 0.17),
					Vector2(0.0, 0.215),
					Vector2(0.045, 0.21),
					Vector2(0.065, 0.15),
				],
				[shirt.lightened(0.1)]
			)
	lathe(tool, Vector3(0.0, 0.4, 0.0), [Vector2(0.0, 0.13), Vector2(0.14, 0.12)], [skin])


static func _neckerchief(tool: SurfaceTool, color: Color) -> void:
	lathe(
		tool,
		Vector3(0.0, 0.4, 0.0),
		[Vector2(-0.05, 0.2), Vector2(-0.01, 0.225), Vector2(0.03, 0.19), Vector2(0.05, 0.13)],
		[color],
		0.9
	)
	MeshKit.blob(tool, Vector3(0.0, 0.36, -0.235), Vector3(0.055, 0.05, 0.045), color)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.055, 0.265, -0.29),
			Vector3(0.04, 0.095, 0.022),
			color,
			Basis(Vector3.BACK, side * 0.35)
		)


## A strap over the shoulder, from the bib to the back.
static func _strap(tool: SurfaceTool, side: float, color: Color) -> void:
	var last: Vector3 = Vector3(side * 0.15, 0.22, -0.3)
	for step: int in range(1, 7):
		var part: float = float(step) / 6.0
		var angle: float = part * PI
		var next: Vector3 = Vector3(
			side * lerpf(0.15, 0.1, part), 0.22 + sin(angle) * 0.2, -cos(angle) * 0.3
		)
		HatKit.stick(tool, last, next, 0.034, color)
		last = next


## Upper arm with a rolled sleeve, forearm and hand, as the meshes of a LimbRig.
static func arm(slot: int, side: float, shirt: Color, skin: Color) -> Array[MeshInstance3D]:
	var long_sleeve: bool = slot % 4 == 3
	var sleeve: Color = shirt if slot % 4 != 1 else CREAM
	var upper: SurfaceTool = MeshKit.begin()
	# The shoulder is a ball that fills the joint in every pose.
	MeshKit.blob(
		upper, Vector3(0.0, -0.01, 0.0), Vector3(0.135, 0.13, 0.13), sleeve, Basis(), 14, 9
	)
	lathe(
		upper,
		Vector3.ZERO,
		[
			Vector2(-0.3, 0.05),
			Vector2(-0.285, 0.088),
			Vector2(-0.2, 0.094),
			Vector2(-0.17, 0.1),
			Vector2(-0.02, 0.128),
		],
		[skin, skin, sleeve, sleeve] if not long_sleeve else [sleeve],
		1.0,
		Basis.IDENTITY,
		12
	)
	if not long_sleeve:
		lathe(
			upper,
			Vector3(0.0, -0.19, 0.0),
			[Vector2(-0.025, 0.1), Vector2(-0.02, 0.122), Vector2(0.03, 0.122), Vector2(0.04, 0.1)],
			[CREAM if slot % 4 == 0 else sleeve.darkened(0.16)],
			1.0,
			Basis.IDENTITY,
			12
		)
	var lower: SurfaceTool = MeshKit.begin()
	var cloth: Color = sleeve if long_sleeve else skin
	MeshKit.blob(lower, Vector3.ZERO, Vector3.ONE * 0.09, cloth, Basis(), 12, 8)
	lathe(
		lower,
		Vector3.ZERO,
		[
			Vector2(-0.28, 0.045),
			Vector2(-0.26, 0.07),
			Vector2(-0.12, 0.096),
			Vector2(-0.04, 0.094),
			Vector2(0.0, 0.088),
		],
		[skin, cloth, cloth, cloth],
		1.0,
		Basis.IDENTITY,
		12
	)
	if long_sleeve:
		lathe(
			lower,
			Vector3(0.0, -0.21, 0.0),
			[
				Vector2(-0.03, 0.07),
				Vector2(-0.025, 0.105),
				Vector2(0.03, 0.105),
				Vector2(0.04, 0.08)
			],
			[CREAM],
			1.0,
			Basis.IDENTITY,
			12
		)
	return [MeshKit.instance(upper), MeshKit.instance(lower), MeshKit.instance(_hand(side, skin))]


## A mitten of a hand: palm, four fingers curled around the X axis, a thumb across them.
static func _hand(side: float, skin: Color) -> SurfaceTool:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.blob(tool, Vector3(0.0, -0.02, 0.02), Vector3(0.115, 0.1, 0.085), skin, Basis(), 12, 8)
	for finger: int in 4:
		var x: float = (float(finger) - 1.5) * 0.054
		var long: float = 0.052 if finger == 1 or finger == 2 else 0.046
		MeshKit.blob(
			tool,
			Vector3(x, -0.085, -0.02),
			Vector3(0.031, long, 0.062),
			skin.darkened(0.04 * float(finger % 2)),
			Basis(Vector3.RIGHT, 0.35),
			8,
			6
		)
		MeshKit.blob(
			tool, Vector3(x, -0.045, -0.08), Vector3(0.03, 0.05, 0.034), skin, Basis(), 8, 6
		)
	MeshKit.blob(
		tool,
		Vector3(-side * 0.1, 0.0, -0.06),
		Vector3(0.036, 0.034, 0.075),
		skin.lightened(0.05),
		Basis(Vector3.UP, side * 0.5),
		8,
		6
	)
	return tool


## Thigh, shin and boot, as the meshes of a LimbRig.
static func leg(slot: int) -> Array[MeshInstance3D]:
	var cloth: Color = PANTS
	if slot % 4 == 1:
		cloth = Color("c9b48a")
	elif slot % 4 == 2:
		cloth = Color("3b5a8c")
	elif slot % 4 == 3:
		cloth = Color("6d4c5e")
	var boots: PackedColorArray = [LEATHER, Color("f4f1e8"), Color("e6a52e"), Color("3a5a4a")]
	var boot: Color = MeshKit.glossy(boots[slot % 4], 0.5)
	var upper: SurfaceTool = MeshKit.begin()
	MeshKit.blob(upper, Vector3.ZERO, Vector3(0.135, 0.13, 0.135), cloth, Basis(), 12, 8)
	lathe(
		upper,
		Vector3.ZERO,
		[Vector2(-0.21, 0.05), Vector2(-0.18, 0.11), Vector2(-0.09, 0.13), Vector2(0.0, 0.135)],
		[cloth],
		1.0,
		Basis.IDENTITY,
		12
	)
	var lower: SurfaceTool = MeshKit.begin()
	MeshKit.blob(lower, Vector3.ZERO, Vector3.ONE * 0.11, cloth, Basis(), 12, 8)
	lathe(
		lower,
		Vector3.ZERO,
		[
			Vector2(-0.2, 0.08),
			Vector2(-0.19, 0.115),
			Vector2(-0.1, 0.12),
			Vector2(-0.09, 0.1),
			Vector2(0.0, 0.11),
		],
		[boot, boot, boot, cloth],
		1.0,
		Basis.IDENTITY,
		12
	)
	return [MeshKit.instance(upper), MeshKit.instance(lower), MeshKit.instance(_boot(boot))]


static func _boot(color: Color) -> SurfaceTool:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.blob(
		tool, Vector3(0.0, 0.02, -0.05), Vector3(0.115, 0.095, 0.18), color, Basis(), 12, 8
	)
	MeshKit.blob(
		tool,
		Vector3(0.0, -0.045, -0.05),
		Vector3(0.12, 0.03, 0.19),
		color.darkened(0.45),
		Basis(),
		12,
		6
	)
	return tool


## Skull, ears, nose and hair around the origin. Hair on the crown only without a hat.
static func head(tool: SurfaceTool, slot: int, skin: Color, radii: Vector3, hat: String) -> void:
	MeshKit.blob(tool, Vector3.ZERO, radii, MeshKit.glossy(skin, 0.18), Basis(), 24, 16)
	# A chin and jaw, so the head is more than a ball.
	MeshKit.blob(
		tool,
		Vector3(0.0, -radii.y * 0.42, -0.02),
		Vector3(radii.x * 0.82, radii.y * 0.62, radii.z * 0.84),
		MeshKit.glossy(skin, 0.18),
		Basis(),
		20,
		12
	)
	for side: float in [-1.0, 1.0]:
		var ear: Vector3 = Vector3(side * radii.x * 0.98, -0.03, 0.04)
		MeshKit.blob(tool, ear, Vector3(0.075, 0.115, 0.07), skin.darkened(0.05), Basis(), 12, 8)
		MeshKit.blob(
			tool,
			ear + Vector3(side * 0.045, 0.0, -0.03),
			Vector3(0.035, 0.065, 0.04),
			skin.darkened(0.25).lerp(Color("c9524a"), 0.3),
			Basis(),
			8,
			6
		)
	var noses: PackedVector3Array = [
		Vector3(0.1, 0.085, 0.1),
		Vector3(0.055, 0.06, 0.12),
		Vector3(0.085, 0.06, 0.075),
		Vector3(0.06, 0.055, 0.06),
	]
	MeshKit.blob(
		tool,
		Vector3(0.0, -0.045, -radii.z * 0.99),
		noses[slot % 4],
		MeshKit.glossy(skin.lerp(Color("ff6b5a"), 0.24), 0.3),
		Basis(),
		12,
		8
	)
	CrewHair.add(tool, slot, radii, hat.is_empty() or hat == "none")


static func duck_chest(tool: SurfaceTool) -> void:
	var gloss: Color = MeshKit.glossy(DUCK_COLOR, 0.55)
	MeshKit.blob(tool, Vector3(0.0, 0.04, 0.08), Vector3(0.46, 0.36, 0.5), gloss, Basis(), 24, 16)
	MeshKit.blob(tool, Vector3(0.0, 0.33, -0.02), Vector3(0.27, 0.22, 0.27), gloss, Basis(), 18, 12)
	MeshKit.blob(
		tool,
		Vector3(0.0, 0.02, -0.21),
		Vector3(0.33, 0.29, 0.26),
		MeshKit.glossy(Color("ffe17a"), 0.4)
	)
	for feather: int in 3:
		var side: float = float(feather - 1)
		MeshKit.blob(
			tool,
			Vector3(side * 0.11, 0.24 - absf(side) * 0.05, 0.58),
			Vector3(0.085, 0.07, 0.22),
			DUCK_COLOR.darkened(0.05 + 0.05 * absf(side)),
			Basis(Vector3.UP, side * -0.35) * Basis(Vector3.RIGHT, -0.75)
		)


## A wing that can row: shoulder, long feathers and three feather fingers.
static func duck_arm(side: float) -> Array[MeshInstance3D]:
	var shade: Color = DUCK_COLOR.darkened(0.1)
	var upper: SurfaceTool = MeshKit.begin()
	MeshKit.blob(upper, Vector3(0.0, -0.1, 0.02), Vector3(0.11, 0.2, 0.17), shade)
	var lower: SurfaceTool = MeshKit.begin()
	MeshKit.blob(lower, Vector3(0.0, -0.1, 0.02), Vector3(0.09, 0.18, 0.14), shade)
	MeshKit.blob(
		lower, Vector3(side * 0.03, -0.1, 0.1), Vector3(0.05, 0.15, 0.1), DUCK_COLOR.darkened(0.2)
	)
	var hand: SurfaceTool = MeshKit.begin()
	MeshKit.blob(hand, Vector3(0.0, -0.01, 0.0), Vector3(0.1, 0.08, 0.09), shade)
	for feather: int in 3:
		MeshKit.blob(
			hand,
			Vector3((float(feather) - 1.0) * 0.07, -0.07, -0.05),
			Vector3(0.042, 0.055, 0.1),
			shade.darkened(0.06 * float(feather % 2)),
			Basis(Vector3.RIGHT, 0.5),
			8,
			6
		)
	return [MeshKit.instance(upper), MeshKit.instance(lower), MeshKit.instance(hand)]


static func duck_leg() -> Array[MeshInstance3D]:
	var upper: SurfaceTool = MeshKit.begin()
	MeshKit.blob(upper, Vector3(0.0, -0.04, 0.0), Vector3(0.11, 0.12, 0.11), DUCK_COLOR)
	var lower: SurfaceTool = MeshKit.begin()
	lathe(
		lower,
		Vector3.ZERO,
		[Vector2(-0.22, 0.05), Vector2(0.02, 0.05)],
		[DUCK_FOOT],
		1.0,
		Basis(),
		10
	)
	var foot: SurfaceTool = MeshKit.begin()
	for toe: int in 3:
		MeshKit.blob(
			foot,
			Vector3((float(toe) - 1.0) * 0.07, 0.0, -0.1),
			Vector3(0.05, 0.035, 0.15),
			DUCK_FOOT,
			Basis(Vector3.UP, (float(toe) - 1.0) * -0.4),
			8,
			6
		)
	return [MeshKit.instance(upper), MeshKit.instance(lower), MeshKit.instance(foot)]
