class_name WeddingKit
extends RefCounted
## What a troll wedding needs (WeddingActor): the cake on its board, fresh and burnt, a flame, the
## bride's veil and a paper lantern.

const CREAM: Color = Color("fff1dc")
const PINK: Color = Color("f48fa8")
const TROLL: float = 1.5
const BURNT: Color = Color("4b3a33")
const TIERS: PackedVector3Array = [
	Vector3(0.62, 0.0, 0.42), Vector3(0.44, 0.42, 0.36), Vector3(0.27, 0.78, 0.32)
]


static func cake(tool: SurfaceTool, is_burnt: bool) -> void:
	MeshKit.prism(tool, Vector3(0.0, -0.08, 0.0), 0.78, 0.78, 0.08, 20, Color("a9713f"))
	for index: int in TIERS.size():
		var tier: Vector3 = TIERS[index]
		var dough: Color = CREAM if index % 2 == 0 else PINK.lightened(0.35)
		if is_burnt:
			dough = BURNT.lightened(0.05 * float(index))
		MeshKit.prism(tool, Vector3(0.0, tier.y, 0.0), tier.x, tier.x * 0.97, tier.z, 22, dough)
		var drops: int = 9 - index * 2
		for drop: int in drops:
			var turn: float = TAU * float(drop) / float(drops)
			var at: Vector3 = Vector3(cos(turn) * tier.x, tier.y + tier.z, sin(turn) * tier.x)
			var icing: Color = BURNT.darkened(0.3) if is_burnt else PINK
			MeshKit.blob(tool, at, Vector3(0.11, 0.09, 0.11), icing, Basis.IDENTITY, 8, 5)
	var tops: Array[Color] = [Color("7f9a6b"), Color("93b07c")]
	for side: int in 2:
		var foot: Vector3 = Vector3(0.1 * float(side * 2 - 1), 1.1, 0.0)
		MeshKit.blob(tool, foot + Vector3(0.0, 0.12, 0.0), Vector3(0.09, 0.13, 0.08), tops[side])
		MeshKit.blob(tool, foot + Vector3(0.0, 0.3, 0.0), Vector3(0.075, 0.075, 0.07), tops[side])
	MeshKit.prism(tool, Vector3(0.1, 1.42, 0.0), 0.09, 0.0, 0.14, 8, Color("ffffff"))


## One leg with a cloth over the top. It stands below the board of the cake.
static func table(tool: SurfaceTool, high: float) -> void:
	MeshKit.prism(tool, Vector3(0.0, -high, 0.0), 0.3, 0.16, 0.12, 14, Color("7a4f2c"))
	MeshKit.prism(tool, Vector3(0.0, 0.1 - high, 0.0), 0.09, 0.07, high - 0.2, 10, Color("a9713f"))
	MeshKit.prism(tool, Vector3(0.0, -0.4, 0.0), 0.84, 0.74, 0.32, 9, Color("fffaf2"))
	MeshKit.prism(tool, Vector3(0.0, -0.44, 0.0), 0.86, 0.85, 0.05, 9, PINK)


static func flame(tool: SurfaceTool) -> void:
	WeddingKit._tongue(tool, Vector3.ZERO, 1.0, 0.0)
	WeddingKit._tongue(tool, Vector3(0.11, 0.0, 0.04), 0.62, -0.32)
	WeddingKit._tongue(tool, Vector3(-0.1, 0.0, -0.03), 0.7, 0.28)


## A drop with its tip up, dark at the foot and light at the tip.
static func _tongue(tool: SurfaceTool, at: Vector3, size: float, lean: float) -> void:
	CrewBody.lathe(
		tool,
		at,
		[
			Vector2(0.0, 0.05) * size,
			Vector2(0.08, 0.13) * size,
			Vector2(0.19, 0.15) * size,
			Vector2(0.33, 0.1) * size,
			Vector2(0.46, 0.045) * size,
			Vector2(0.58, 0.0) * size
		],
		[Color("ff3d12"), Color("ff6a1c"), Color("ff9a2a"), Color("ffd057")],
		1.0,
		Basis(Vector3.BACK, lean),
		12
	)


static func drop(tool: SurfaceTool) -> void:
	var water: Color = Color("9fe3ff")
	MeshKit.blob(tool, Vector3.ZERO, Vector3(0.13, 0.13, 0.13), water, Basis.IDENTITY, 8, 6)


static func veil(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3(0.0, 0.2, 0.05), 0.5, 0.1, 0.5, 14, Color("fffaf2"))
	MeshKit.box(tool, Vector3(0.0, -0.35, 0.5), Vector3(0.85, 1.2, 0.05), Color("fffaf2"))


static func lantern(tool: SurfaceTool, color: Color) -> void:
	MeshKit.blob(tool, Vector3.ZERO, Vector3(0.2, 0.24, 0.2), color, Basis.IDENTITY, 10, 7)


## The groom or his bride, facing up the river.
static func troll(parent: Node3D, is_bride: bool) -> Puppet:
	var made: Puppet = Puppet.new()
	parent.add_child(made)
	made.setup(
		"troll",
		TrollKit.trunk,
		TrollKit.skull,
		Vector3(0.0, 1.32, -0.12),
		TrollKit.RADII,
		TrollKit.SKIN,
		TrollKit.MOSS
	)
	for one: float in [-1.0, 1.0]:
		made.add_arm(
			one,
			Vector3(0.5, 0.95, -0.08),
			Vector2(0.42, 0.42),
			0.13,
			[TrollKit.SKIN, TrollKit.SKIN.darkened(0.12)]
		)
	made.scale = Vector3.ONE * (TROLL * (0.92 if is_bride else 1.0))
	made.rotation.y = PI
	if is_bride:
		made.wear(made.head, "troll veil", veil)
	else:
		made.wear(made.body, "troll bow", TrollKit.bow_tie)
		made.wear(made.arms[1].tip, "baton", TrollKit.baton).rotation.x = -1.2
	return made
