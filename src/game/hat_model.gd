class_name HatModel
extends RefCounted
## The hats of the crew and the headgear that tells the ducks apart.


## Adds the hat to a mesh. top is the crown of the head, the front is -Z.
static func add(tool: SurfaceTool, hat: String, top: Vector3) -> void:
	match hat:
		"captain":
			MeshKit.prism(tool, top, 0.3, 0.36, 0.2, 8, Color.WHITE)
			MeshKit.box(
				tool, top + Vector3(0.0, 0.02, -0.3), Vector3(0.42, 0.05, 0.24), Color("22303f")
			)
			MeshKit.box(
				tool, top + Vector3(0.0, 0.1, -0.33), Vector3(0.12, 0.1, 0.04), Color("ffc93c")
			)
		"bucket":
			MeshKit.prism(tool, top + Vector3(0.0, -0.08, 0.0), 0.36, 0.28, 0.4, 8, Color("8d99a6"))
		"duck":
			MeshKit.prism(tool, top, 0.2, 0.16, 0.16, 6, Color("ffd23f"))
			MeshKit.prism(
				tool, top + Vector3(0.0, 0.14, -0.08), 0.12, 0.1, 0.14, 6, Color("ffd23f")
			)
			MeshKit.box(
				tool, top + Vector3(0.0, 0.2, -0.22), Vector3(0.1, 0.04, 0.1), Color("ff8c42")
			)
		"cone":
			MeshKit.box(
				tool, top + Vector3(0.0, 0.02, 0.0), Vector3(0.5, 0.05, 0.5), Color("ff7a1a")
			)
			MeshKit.prism(tool, top, 0.2, 0.05, 0.55, 8, Color("ff7a1a"))
			MeshKit.prism(tool, top + Vector3(0.0, 0.2, 0.0), 0.15, 0.11, 0.12, 8, Color.WHITE)
		"chef":
			MeshKit.prism(tool, top, 0.24, 0.24, 0.22, 8, Color.WHITE)
			MeshKit.prism(tool, top + Vector3(0.0, 0.22, 0.0), 0.36, 0.3, 0.24, 8, Color.WHITE)
		"crown":
			MeshKit.prism(tool, top, 0.28, 0.3, 0.14, 8, Color("ffc93c"))
			for spike: int in 5:
				var angle: float = TAU * float(spike) / 5.0
				var at: Vector3 = top + Vector3(cos(angle) * 0.24, 0.14, sin(angle) * 0.24)
				MeshKit.prism(tool, at, 0.07, 0.0, 0.18, 4, Color("ffdc7a"))
		"pirate":
			MeshKit.prism(tool, top, 0.44, 0.24, 0.12, 3, Color("22262b"), PI * 0.5)
			MeshKit.prism(tool, top + Vector3(0.0, 0.1, 0.0), 0.24, 0.2, 0.16, 8, Color("22262b"))
			MeshKit.box(tool, top + Vector3(0.0, 0.16, -0.24), Vector3(0.1, 0.1, 0.03), Color.WHITE)


## An eager duck wears a headband, a late one its nightcap, a dreamy one a flower.
static func add_mood(tool: SurfaceTool, mood: RowBot.Mood, top: Vector3) -> void:
	match mood:
		RowBot.Mood.EAGER:
			var band: Color = Color("f0413f")
			MeshKit.prism(tool, top + Vector3(0.0, -0.24, 0.0), 0.4, 0.37, 0.12, 12, band)
			MeshKit.box(
				tool,
				top + Vector3(0.14, -0.2, 0.42),
				Vector3(0.1, 0.07, 0.3),
				band.darkened(0.1),
				Basis(Vector3.UP, 0.5)
			)
			MeshKit.box(
				tool,
				top + Vector3(-0.02, -0.26, 0.44),
				Vector3(0.1, 0.07, 0.3),
				band.darkened(0.16),
				Basis(Vector3.UP, -0.3)
			)
		RowBot.Mood.LATE:
			var cap: Color = Color("5b7fe0")
			MeshKit.prism(tool, top + Vector3(0.0, -0.12, 0.0), 0.35, 0.33, 0.1, 12, Color.WHITE)
			MeshKit.prism(tool, top + Vector3(0.0, -0.04, 0.0), 0.31, 0.16, 0.26, 12, cap)
			MeshKit.blob(tool, top + Vector3(0.13, 0.2, 0.06), Vector3(0.2, 0.1, 0.1), cap)
			MeshKit.blob(tool, top + Vector3(0.34, 0.12, 0.08), Vector3.ONE * 0.1, Color.WHITE)
		RowBot.Mood.DREAMY:
			var stem: Vector3 = top + Vector3(0.1, -0.02, 0.0)
			MeshKit.prism(tool, stem, 0.025, 0.02, 0.26, 5, Color("3f9b46"))
			for petal: int in 5:
				var angle: float = TAU * float(petal) / 5.0
				var at: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * 0.12
				MeshKit.blob(
					tool,
					stem + Vector3(0.0, 0.28, 0.0) + at,
					Vector3(0.09, 0.05, 0.09),
					Color("ff8ac2")
				)
			MeshKit.blob(tool, stem + Vector3(0.0, 0.3, 0.0), Vector3.ONE * 0.08, Color("ffd23f"))
