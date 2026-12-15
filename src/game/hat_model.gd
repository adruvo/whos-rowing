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
		_:
			_add_more(tool, hat, top)


## The hats that came with the fifth and sixth river.
static func _add_more(tool: SurfaceTool, hat: String, top: Vector3) -> void:
	match hat:
		"beanie":
			var wool: Color = Color("3d8fd1")
			MeshKit.blob(tool, top + Vector3(0.0, 0.0, 0.0), Vector3(0.36, 0.24, 0.36), wool)
			MeshKit.prism(tool, top + Vector3(0.0, -0.12, 0.0), 0.37, 0.37, 0.1, 12, Color.WHITE)
			MeshKit.blob(tool, top + Vector3(0.0, 0.26, 0.0), Vector3.ONE * 0.1, Color.WHITE)
		"fez":
			MeshKit.prism(tool, top, 0.24, 0.19, 0.3, 10, Color("c0392b"))
			MeshKit.prism_along(
				tool,
				top + Vector3(0.0, 0.3, 0.0),
				Basis(Vector3.BACK, 1.9),
				Vector2(0.015, 0.015),
				0.28,
				Color("ffc93c")
			)
		"viking":
			MeshKit.blob(tool, top, Vector3(0.36, 0.22, 0.36), Color("9aa5b1"))
			for side: float in [-1.0, 1.0]:
				MeshKit.prism_along(
					tool,
					top + Vector3(side * 0.28, 0.02, 0.0),
					Basis(Vector3.BACK, -side * 0.9),
					Vector2(0.08, 0.0),
					0.34,
					Color("fff1d0")
				)
		"propeller":
			MeshKit.blob(tool, top, Vector3(0.34, 0.18, 0.34), Color("ff5d5d"))
			MeshKit.prism(tool, top + Vector3(0.0, 0.14, 0.0), 0.02, 0.02, 0.14, 6, Color("4a4a4a"))
			for blade: float in [-1.0, 1.0]:
				MeshKit.box(
					tool,
					top + Vector3(blade * 0.16, 0.29, 0.0),
					Vector3(0.3, 0.02, 0.08),
					Color("ffd23f") if blade > 0.0 else Color("4cc9f0")
				)
		"sombrero":
			MeshKit.prism(tool, top, 0.62, 0.62, 0.04, 16, Color("e9c46a"))
			MeshKit.prism(
				tool, top + Vector3(0.0, 0.04, 0.0), 0.24, 0.12, 0.32, 12, Color("e9c46a")
			)
			MeshKit.prism(
				tool, top + Vector3(0.0, 0.05, 0.0), 0.25, 0.23, 0.06, 12, Color("e4572e")
			)
		"tophat":
			MeshKit.prism(tool, top, 0.4, 0.4, 0.03, 14, Color("22262b"))
			MeshKit.prism(tool, top, 0.24, 0.26, 0.42, 14, Color("22262b"))
			MeshKit.prism(
				tool, top + Vector3(0.0, 0.04, 0.0), 0.25, 0.25, 0.07, 14, Color("c0392b")
			)
		"beret":
			MeshKit.blob(
				tool, top + Vector3(0.06, 0.02, 0.0), Vector3(0.4, 0.1, 0.36), Color("2b2f45")
			)
			MeshKit.prism(tool, top + Vector3(0.06, 0.1, 0.0), 0.02, 0.01, 0.06, 5, Color("2b2f45"))
		"lampshade":
			MeshKit.prism(tool, top, 0.4, 0.2, 0.36, 10, Color("f6e7b4"))
			MeshKit.prism(
				tool, top + Vector3(0.0, 0.02, 0.0), 0.41, 0.41, 0.05, 10, Color("b58bc4")
			)
		"beekeeper":
			MeshKit.prism(tool, top, 0.5, 0.5, 0.03, 14, Color("f4f1de"))
			MeshKit.prism(tool, top, 0.24, 0.22, 0.24, 12, Color("f4f1de"))
			MeshKit.prism(
				tool, top + Vector3(0.0, -0.36, 0.0), 0.46, 0.46, 0.36, 14, Color("3a3a3a")
			)
		"nest":
			for twig: int in 9:
				var angle: float = TAU * float(twig) / 9.0
				MeshKit.blob(
					tool,
					top + Vector3(cos(angle) * 0.22, 0.02, sin(angle) * 0.22),
					Vector3(0.13, 0.06, 0.08),
					Color("8a5a2b").lightened(0.1 * float(twig % 3)),
					Basis(Vector3.UP, angle),
					6,
					4
				)
			MeshKit.blob(
				tool, top + Vector3(0.0, 0.1, 0.0), Vector3(0.1, 0.13, 0.1), Color("cfe8f5")
			)
		"parrot":
			var green: Color = Color("2ec27e")
			MeshKit.blob(tool, top + Vector3(0.0, 0.16, 0.0), Vector3(0.13, 0.18, 0.12), green)
			MeshKit.blob(tool, top + Vector3(0.0, 0.36, -0.04), Vector3.ONE * 0.1, Color("ffd23f"))
			MeshKit.prism(
				tool, top + Vector3(0.0, 0.33, -0.13), 0.04, 0.0, 0.08, 4, Color("2b2f45")
			)
			MeshKit.tri(
				tool,
				top + Vector3(-0.06, 0.06, 0.1),
				top + Vector3(0.06, 0.06, 0.1),
				top + Vector3(0.0, -0.1, 0.36),
				Color("e4572e"),
				Vector3.BACK
			)
		"snorkel":
			MeshKit.prism(
				tool, top + Vector3(0.0, -0.3, 0.0), 0.36, 0.36, 0.06, 14, Color("ffd23f")
			)
			MeshKit.box(
				tool, top + Vector3(0.0, -0.3, -0.33), Vector3(0.42, 0.2, 0.06), Color("8fd6f5")
			)
			MeshKit.prism(tool, top + Vector3(0.28, -0.3, 0.0), 0.04, 0.04, 0.6, 6, Color("ff7a1a"))
		"earmuffs":
			MeshKit.prism_along(
				tool,
				top + Vector3(-0.3, -0.2, 0.0),
				Basis(Vector3.BACK, -PI * 0.5),
				Vector2(0.03, 0.03),
				0.6,
				Color("4a4a4a")
			)
			for side: float in [-1.0, 1.0]:
				MeshKit.blob(
					tool,
					top + Vector3(side * 0.34, -0.3, 0.0),
					Vector3(0.1, 0.15, 0.15),
					Color("ff8fb1")
				)
		"laurel":
			for leaf: int in 10:
				var angle: float = PI * 0.15 + PI * 0.7 * float(leaf) / 9.0
				for side: float in [-1.0, 1.0]:
					MeshKit.blob(
						tool,
						top + Vector3(side * cos(angle) * 0.32, -0.08, sin(angle) * 0.3),
						Vector3(0.08, 0.035, 0.05),
						Color("6aa84f").darkened(0.1 * float(leaf % 2)),
						Basis(Vector3.UP, side * angle),
						6,
						4
					)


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
