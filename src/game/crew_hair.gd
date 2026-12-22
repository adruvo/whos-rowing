class_name CrewHair
extends RefCounted
## The hair of the crew, a head of it per seat: mutton chops, a ponytail, two puffs, plaits. What
## sits low is seen under every hat, the crown only without one.

const HAIR: PackedColorArray = [Color("6b3f23"), Color("d9622b"), Color("2f2433"), Color("f2cf73")]


static func hair_of(slot: int) -> Color:
	return HAIR[posmod(slot, HAIR.size())]


static func add(tool: SurfaceTool, slot: int, radii: Vector3, bare: bool) -> void:
	var color: Color = MeshKit.glossy(hair_of(slot), 0.3)
	var dark: Color = MeshKit.glossy(hair_of(slot).darkened(0.18), 0.3)
	# The back of the head, under every hat.
	MeshKit.blob(
		tool,
		Vector3(0.0, -0.01, 0.11),
		Vector3(radii.x * 1.03, radii.y * 0.93, radii.z * 0.88),
		dark,
		Basis(Vector3.RIGHT, 0.12),
		20,
		12
	)
	match slot % 4:
		0:
			# Mutton chops and a proud moustache.
			for side: float in [-1.0, 1.0]:
				MeshKit.blob(
					tool,
					Vector3(side * radii.x * 0.86, -0.12, -0.13),
					Vector3(0.075, 0.16, 0.1),
					color,
					Basis(Vector3.BACK, side * -0.2)
				)
				MeshKit.blob(
					tool,
					Vector3(side * 0.085, -0.105, -radii.z * 0.98),
					Vector3(0.1, 0.034, 0.045),
					color,
					Basis(Vector3.BACK, side * -0.3) * Basis(Vector3.UP, side * -0.3)
				)
		1:
			# A long ponytail that swings behind.
			for part: int in 4:
				var down: float = float(part)
				MeshKit.blob(
					tool,
					Vector3(0.0, 0.1 - down * 0.13, radii.z + 0.1 + sin(down * 0.9) * 0.09),
					Vector3(0.115 - down * 0.016, 0.11, 0.11 - down * 0.015),
					color if part % 2 == 0 else dark
				)
			MeshKit.blob(
				tool, Vector3(0.0, 0.14, radii.z + 0.02), Vector3(0.08, 0.07, 0.06), Color("2fa8e0")
			)
			for side: float in [-1.0, 1.0]:
				MeshKit.blob(
					tool,
					Vector3(side * radii.x * 0.88, 0.02, -0.16),
					Vector3(0.05, 0.17, 0.08),
					color
				)
		2:
			# Two big round puffs.
			for side: float in [-1.0, 1.0]:
				var puff: Vector3 = Vector3(side * (radii.x + 0.08), 0.12, 0.14)
				MeshKit.blob(tool, puff, Vector3.ONE * 0.19, color)
				for lump: int in 6:
					var angle: float = TAU * float(lump) / 6.0
					MeshKit.blob(
						tool,
						puff + Vector3(side * 0.06, cos(angle) * 0.12, sin(angle) * 0.12),
						Vector3.ONE * 0.095,
						color if lump % 2 == 0 else dark,
						Basis(),
						8,
						6
					)
		_:
			# Plaits down to the shoulders.
			for side: float in [-1.0, 1.0]:
				for part: int in 4:
					MeshKit.blob(
						tool,
						Vector3(
							side * (radii.x + 0.03 - 0.015 * float(part)),
							-0.14 - 0.115 * float(part),
							0.0
						),
						Vector3(0.075, 0.08, 0.075) * (1.0 - 0.08 * float(part)),
						color if part % 2 == 0 else dark,
						Basis(),
						10,
						7
					)
				MeshKit.blob(
					tool,
					Vector3(side * (radii.x - 0.02), -0.53, 0.0),
					Vector3(0.05, 0.03, 0.05),
					Color("e4572e")
				)
	if bare:
		_crown(tool, slot, radii, color, dark)


## Hair on top, for rowers without a hat.
static func _crown(tool: SurfaceTool, slot: int, radii: Vector3, color: Color, dark: Color) -> void:
	MeshKit.blob(
		tool,
		Vector3(0.0, 0.1, 0.03),
		Vector3(radii.x * 1.04, radii.y * 0.86, radii.z * 1.02),
		color,
		Basis(Vector3.RIGHT, -0.18),
		20,
		12
	)
	for tuft: int in 5:
		var x: float = (float(tuft) - 2.0) * 0.12
		MeshKit.blob(
			tool,
			Vector3(x, radii.y * (0.8 - absf(x) * 0.6), -radii.z * 0.72),
			Vector3(0.1, 0.075, 0.1),
			color if (tuft + slot) % 2 == 0 else dark,
			Basis(Vector3.BACK, -x * 1.6 + 0.3),
			10,
			7
		)
