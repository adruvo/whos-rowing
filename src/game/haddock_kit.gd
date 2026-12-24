class_name HaddockKit
extends RefCounted
## The Haddock brothers and what they own: Finn, long and thin with the hook, Cod, short and round
## at the oars, and Gill, the little one with the popcorn. All in yellow oilskins, all with the
## ginger beard of their mother.

const OIL: Color = Color("f2b91f")
const GINGER: Color = Color("c9592a")
const SKIN: Color = Color("f0b394")
const RADII: Vector3 = Vector3(0.36, 0.35, 0.34)
const TUB: Color = Color("4f7f86")
const HEAD_Y: Array[float] = [1.12, 0.82, 0.8]
const WIDE: Array[float] = [0.78, 1.18, 0.9]


static func brother(index: int) -> Puppet:
	var one: Puppet = Puppet.new()
	var tall: float = HEAD_Y[index]
	one.setup(
		"haddock%d" % index,
		_trunk.bind(tall, WIDE[index]),
		_skull.bind(index),
		Vector3(0.0, tall, -0.03),
		RADII,
		SKIN,
		GINGER
	)
	var sleeve: Color = MeshKit.glossy(OIL.darkened(0.06), 0.45)
	for side: float in [-1.0, 1.0]:
		var shoulder: Vector3 = Vector3(0.3 * WIDE[index], tall - 0.42, -0.02)
		one.add_arm(side, shoulder, Vector2(0.27, 0.27), 0.085, [sleeve, SKIN])
	return one


static func _trunk(tool: SurfaceTool, tall: float, wide: float) -> void:
	var coat: Color = MeshKit.glossy(OIL, 0.45)
	var top: float = tall - 0.24
	(
		CrewBody
		. lathe(
			tool,
			Vector3.ZERO,
			[
				Vector2(0.0, 0.3 * wide),
				Vector2(0.04, 0.35 * wide),
				Vector2(top * 0.45, 0.33 * wide),
				Vector2(top * 0.85, 0.25 * wide),
				Vector2(top, 0.13),
			],
			[coat],
			0.86,
			Basis.IDENTITY,
			18
		)
	)
	for button: int in 3:
		var y: float = top * (0.25 + 0.22 * float(button))
		MeshKit.blob(
			tool, Vector3(0.0, y, -0.29 * wide), Vector3.ONE * 0.036, Color("3b4250"), Basis(), 8, 6
		)
	MeshKit.blob(tool, Vector3(0.0, top - 0.02, 0.0), Vector3(0.2, 0.09, 0.19), Color("c8372d"))


static func _skull(tool: SurfaceTool, index: int) -> void:
	MeshKit.blob(tool, Vector3.ZERO, RADII, SKIN, Basis(), 22, 15)
	MeshKit.blob(tool, Vector3(0.0, -0.01, -0.36), Vector3(0.075, 0.07, 0.09), Color("e07f63"))
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(side * 0.36, -0.02, 0.0), Vector3(0.05, 0.08, 0.06), SKIN)
	# The beard goes around the mouth, so the grin stays in sight. Gill has three hairs.
	var tufts: int = 9 if index < 2 else 3
	for tuft: int in tufts:
		var turn: float = PI + PI * (float(tuft) + 0.5) / float(tufts)
		var big: float = 0.105 if index < 2 else 0.045
		MeshKit.blob(
			tool,
			Vector3(cos(turn) * 0.27, -0.13 + sin(turn) * 0.22, -0.2 + 0.05 * absf(cos(turn))),
			Vector3(big, big * 1.25, big),
			GINGER.lightened(0.08 * float(tuft % 2)),
			Basis(),
			9,
			7
		)
	# A sou'wester, far back on the head: the river is seen from above, and so are they.
	var hat: Color = MeshKit.glossy(OIL, 0.5)
	(
		CrewBody
		. lathe(
			tool,
			Vector3(0.0, 0.12, 0.09),
			[
				Vector2(-0.03, 0.44),
				Vector2(0.0, 0.45),
				Vector2(0.03, 0.36),
				Vector2(0.14, 0.33),
				Vector2(0.24, 0.2),
				Vector2(0.27, 0.02),
			],
			[hat],
			1.08,
			Basis(Vector3.RIGHT, 0.55),
			20
		)
	)
	MeshKit.blob(tool, Vector3(0.0, 0.36, -0.2), Vector3(0.09, 0.07, 0.03), Color("2fa8e0"))


## A washtub with opinions: staves, two hoops, a patch, a flag with a fish bone.
static func tub(tool: SurfaceTool) -> void:
	(
		CrewBody
		. lathe(
			tool,
			Vector3(0.0, -0.42, 0.0),
			[
				Vector2(0.0, 0.62),
				Vector2(0.12, 0.88),
				Vector2(0.55, 1.05),
				Vector2(0.92, 1.12),
				Vector2(0.98, 1.1),
				Vector2(0.92, 0.98),
				Vector2(0.4, 0.86),
				Vector2(0.36, 0.02),
			],
			[TUB, TUB, TUB, TUB.lightened(0.25), TUB.lightened(0.25), TUB.darkened(0.25)],
			1.3,
			Basis.IDENTITY,
			24
		)
	)
	for hoop: float in [0.24, 0.72]:
		var out: float = 0.96 if hoop < 0.5 else 1.1
		CrewBody.lathe(
			tool,
			Vector3(0.0, -0.42 + hoop, 0.0),
			[
				Vector2(0.0, out),
				Vector2(0.0, out + 0.03),
				Vector2(0.07, out + 0.045),
				Vector2(0.07, out)
			],
			[MeshKit.glossy(Color("8a93a0"), 0.8)],
			1.3,
			Basis.IDENTITY,
			24
		)
	MeshKit.box(
		tool,
		Vector3(0.98, 0.1, 0.5),
		Vector3(0.1, 0.34, 0.4),
		Color("d9b27c"),
		Basis(Vector3.UP, -0.35)
	)
	MeshKit.prism(tool, Vector3(0.0, 0.1, 1.15), 0.035, 0.025, 1.9, 7, Color("7a5233"))
	var cloth: Array[Vector3] = [
		Vector3(0.0, 1.95, 1.15),
		Vector3(0.0, 1.45, 1.15),
		Vector3(0.0, 1.6, 2.0),
		Vector3(0.0, 1.85, 1.95)
	]
	MeshKit.quad(tool, cloth[0], cloth[1], cloth[2], cloth[3], Color("2b3140"), Vector3.RIGHT)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(tool, Vector3(side * 0.02, 1.72, 1.55), Vector3(0.02, 0.05, 0.42), Color.WHITE)
		for bone: int in 3:
			MeshKit.box(
				tool,
				Vector3(side * 0.02, 1.72, 1.42 + 0.12 * float(bone)),
				Vector3(0.02, 0.2, 0.035),
				Color.WHITE
			)


static func hook(tool: SurfaceTool) -> void:
	# Along -Z, one meter long: the actor stretches it to the crate.
	MeshKit.prism_along(
		tool,
		Vector3.ZERO,
		Basis(Vector3.RIGHT, -PI * 0.5),
		Vector2(0.06, 0.055),
		1.0,
		Color("e5383f")
	)


## What bites into the crate, too big for any fish.
static func claw(tool: SurfaceTool) -> void:
	var iron: Color = MeshKit.glossy(Color("dfe6ec"), 0.85)
	for step: int in 13:
		var turn: float = -0.6 + 4.1 * float(step) / 12.0
		MeshKit.blob(
			tool,
			Vector3(0.0, 0.3 * cos(turn) - 0.1, -0.3 * sin(turn)),
			Vector3.ONE * lerpf(0.085, 0.045, float(step) / 12.0),
			iron,
			Basis(),
			9,
			7
		)


static func paddle(tool: SurfaceTool) -> void:
	var wood: Color = Color("c08a50")
	MeshKit.prism(tool, Vector3(0.0, -1.0, 0.0), 0.035, 0.035, 1.35, 7, wood)
	MeshKit.blob(tool, Vector3(0.0, -1.15, 0.0), Vector3(0.15, 0.3, 0.035), wood.lightened(0.1))


static func popcorn(tool: SurfaceTool) -> void:
	CrewBody.lathe(
		tool,
		Vector3.ZERO,
		[Vector2(0.0, 0.0), Vector2(0.0, 0.1), Vector2(0.28, 0.15), Vector2(0.28, 0.0)],
		[Color("fff4e4")],
		1.0,
		Basis.IDENTITY,
		14
	)
	for stripe: int in 7:
		var turn: float = TAU * float(stripe) / 7.0
		MeshKit.box(
			tool,
			Vector3(cos(turn) * 0.13, 0.14, sin(turn) * 0.13),
			Vector3(0.02, 0.27, 0.05),
			Color("e5383f"),
			Basis(Vector3.UP, -turn)
		)
	for corn: int in 9:
		var turn: float = TAU * float(corn) / 7.0
		var out: float = 0.09 if corn < 7 else 0.02
		MeshKit.blob(
			tool,
			Vector3(cos(turn) * out, 0.3 + 0.03 * float(corn % 3), sin(turn) * out),
			Vector3.ONE * 0.055,
			Color("ffe9a6"),
			Basis(),
			7,
			5
		)


## A swimming ring with the head of a duck. Of all things.
static func ring(tool: SurfaceTool) -> void:
	var pink: Color = MeshKit.glossy(Color("ff8fb0"), 0.8)
	for step: int in 18:
		var turn: float = TAU * float(step) / 18.0
		var tint: Color = pink if step % 6 < 3 else MeshKit.glossy(Color("fff4e4"), 0.8)
		MeshKit.blob(
			tool,
			Vector3(cos(turn) * 0.62, 0.0, sin(turn) * 0.62),
			Vector3(0.22, 0.2, 0.17),
			tint,
			Basis(Vector3.UP, -turn),
			10,
			8
		)
	var at: Vector3 = Vector3(0.0, 0.42, -0.72)
	MeshKit.prism(tool, Vector3(0.0, 0.05, -0.7), 0.13, 0.1, 0.35, 10, pink)
	MeshKit.blob(tool, at, Vector3(0.18, 0.17, 0.18), pink, Basis(), 12, 9)
	MeshKit.blob(tool, at + Vector3(0.0, -0.03, -0.19), Vector3(0.09, 0.035, 0.09), Color("ff8a2b"))
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool, at + Vector3(side * 0.09, 0.06, -0.13), Vector3.ONE * 0.032, Color("2a2233")
		)


## A float of the net with a knot on it.
static func float_of(tool: SurfaceTool, color: Color) -> void:
	var paint: Color = MeshKit.glossy(color, 0.7)
	MeshKit.blob(tool, Vector3.ZERO, Vector3(0.34, 0.3, 0.34), paint, Basis(), 14, 9)
	MeshKit.prism(tool, Vector3(0.0, -0.03, 0.0), 0.35, 0.35, 0.09, 14, Color("fff4e4"))
	MeshKit.prism(tool, Vector3(0.0, 0.18, 0.0), 0.05, 0.04, 0.12, 7, Color("3b4250"))


## The post at each side of the gap, with an arrow that points into it.
static func gate(tool: SurfaceTool, side: float) -> void:
	MeshKit.prism(tool, Vector3(0.0, -0.6, 0.0), 0.08, 0.06, 2.3, 8, Color("7a5233"))
	var green: Color = Color("6cc234")
	MeshKit.box(tool, Vector3(-side * 0.1, 1.45, 0.02), Vector3(0.6, 0.26, 0.06), green)
	MeshKit.tri(
		tool,
		Vector3(-side * 0.38, 1.72, 0.05),
		Vector3(-side * 0.38, 1.18, 0.05),
		Vector3(-side * 0.8, 1.45, 0.05),
		green,
		Vector3.BACK
	)


## One field of net, 1 m wide, that hangs from the line into the water.
static func mesh_of_net(tool: SurfaceTool) -> void:
	var cord: Color = Color("d8c9a4")
	for line: int in 5:
		var x: float = -0.5 + 0.25 * float(line)
		for way: float in [-1.0, 1.0]:
			MeshKit.prism_along(
				tool,
				Vector3(x, 0.02, 0.0),
				Basis(Vector3.BACK, PI - way * 0.55),
				Vector2(0.014, 0.014),
				0.95,
				cord
			)
	MeshKit.prism_along(
		tool,
		Vector3(-0.5, 0.02, 0.0),
		Basis(Vector3.BACK, -PI * 0.5),
		Vector2(0.028, 0.028),
		1.0,
		cord
	)
