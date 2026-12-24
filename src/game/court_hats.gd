class_name CourtHats
extends RefCounted
## The two hats paid with tickets of the river court: the wig of a judge, and glasses with a nose
## for somebody who was never there.

const CURL: Color = Color("f1ece0")
const HORN: Color = Color("2b2426")
const NOSE: Color = Color("f0a184")
const BRISTLE: Color = Color("4a3024")


static func add(tool: SurfaceTool, hat: String, top: Vector3) -> void:
	if hat == "wig":
		_wig(tool, top)
	elif hat == "disguise":
		_disguise(tool, top)


## Rolls of horsehair in rows, longer at the sides, and a little tail with a bow.
static func _wig(tool: SurfaceTool, top: Vector3) -> void:
	var cap: Vector3 = top + Vector3(0.0, -0.12, 0.05)
	MeshKit.blob(tool, cap, Vector3(0.4, 0.24, 0.4), CURL, Basis(), 18, 10)
	# A parting in the middle.
	HatKit.stick(
		tool,
		top + Vector3(0.0, 0.11, -0.12),
		top + Vector3(0.0, 0.1, 0.22),
		0.012,
		CURL.darkened(0.25)
	)
	for side: float in [-1.0, 1.0]:
		for row: int in 5:
			var down: float = float(row) * 0.125
			var out: float = 0.43 + 0.035 * sin(float(row) * 0.9)
			for turn: int in 3:
				var back: float = -0.1 + 0.19 * float(turn)
				var at: Vector3 = top + Vector3(side * out, -0.12 - down, back)
				var tone: Color = CURL.darkened(0.05 * float((row + turn) % 3))
				_roll(tool, at, 0.072, tone)
	for row: int in 3:
		for turn: int in 4:
			var across: float = -0.24 + 0.16 * float(turn)
			var at: Vector3 = top + Vector3(across, -0.1 - 0.14 * float(row), 0.42)
			MeshKit.blob(
				tool,
				at,
				Vector3(0.085, 0.07, 0.07),
				CURL.darkened(0.04 * float(row)),
				Basis(),
				8,
				6
			)
	var tail: Vector3 = top + Vector3(0.0, -0.52, 0.46)
	MeshKit.blob(tool, tail, Vector3(0.07, 0.16, 0.06), CURL.darkened(0.06), Basis(), 10, 7)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			tail + Vector3(side * 0.08, 0.13, 0.03),
			Vector3(0.08, 0.05, 0.025),
			Color("22262b"),
			Basis(Vector3.BACK, side * 0.35),
			8,
			5
		)


## A curl lying on its side, with the dark hole one looks into.
static func _roll(tool: SurfaceTool, at: Vector3, radius: float, color: Color) -> void:
	MeshKit.blob(tool, at, Vector3(radius * 0.95, radius, radius * 1.35), color, Basis(), 10, 7)
	MeshKit.blob(
		tool,
		at + Vector3(0.0, 0.0, -radius * 1.12),
		Vector3(radius * 0.42, radius * 0.42, radius * 0.3),
		color.darkened(0.38),
		Basis(),
		8,
		5
	)


## Thick round frames, a nose that is far too big and a moustache under it.
static func _disguise(tool: SurfaceTool, top: Vector3) -> void:
	var middle: Vector3 = top + Vector3(0.0, -0.3, -0.42)
	for side: float in [-1.0, 1.0]:
		var eye: Vector3 = middle + Vector3(side * 0.17, 0.03, 0.02)
		var last: Vector3 = eye + Vector3(0.155, 0.0, 0.0)
		for step: int in range(1, 15):
			var angle: float = TAU * float(step) / 14.0
			var next: Vector3 = eye + Vector3(cos(angle), sin(angle), 0.0) * 0.155
			HatKit.stick(tool, last, next, 0.026, HORN)
			last = next
		var hinge: Vector3 = eye + Vector3(side * 0.16, 0.02, 0.0)
		HatKit.stick(tool, hinge, hinge + Vector3(side * 0.1, 0.0, 0.42), 0.02, HORN)
		# Bushy brows that belong to the glasses.
		MeshKit.blob(
			tool,
			eye + Vector3(side * 0.01, 0.2, -0.02),
			Vector3(0.14, 0.04, 0.045),
			BRISTLE,
			Basis(Vector3.BACK, side * -0.18),
			10,
			6
		)
		MeshKit.blob(
			tool,
			middle + Vector3(side * 0.1, -0.2, -0.05),
			Vector3(0.14, 0.055, 0.06),
			BRISTLE,
			Basis(Vector3.BACK, side * 0.32),
			12,
			7
		)
	HatKit.stick(
		tool, middle + Vector3(-0.03, 0.05, 0.0), middle + Vector3(0.03, 0.05, 0.0), 0.024, HORN
	)
	var skin: Color = MeshKit.glossy(NOSE, 0.4)
	MeshKit.blob(
		tool, middle + Vector3(0.0, -0.03, -0.07), Vector3(0.075, 0.12, 0.09), skin, Basis(), 12, 8
	)
	MeshKit.blob(
		tool, middle + Vector3(0.0, -0.1, -0.13), Vector3(0.11, 0.09, 0.1), skin, Basis(), 14, 9
	)
