class_name HatModel
extends RefCounted
## The hats of the crew and the headgear that tells the ducks apart. Every hat has the
## small things that make it read up close: bands, stitches, rims that catch the light,
## buckles, badges and the odd animal.

const GOLD: Color = Color("ffc93c")
const INK: Color = Color("22262b")


## Adds the hat to a mesh. top is the crown of the head, the front is -Z.
static func add(tool: SurfaceTool, hat: String, top: Vector3) -> void:
	match hat:
		"captain":
			_captain(tool, top)
		"bucket":
			_bucket(tool, top)
		"duck":
			_duck(tool, top)
		"cone":
			_cone(tool, top)
		"chef":
			_chef(tool, top)
		"crown":
			_crown(tool, top)
		"pirate":
			_pirate(tool, top)
		"snorkel":
			_snorkel(tool, top)
		"earmuffs":
			_earmuffs(tool, top)
		"laurel":
			_laurel(tool, top)
		"wig", "disguise":
			CourtHats.add(tool, hat, top)
		_:
			RiverHats.add(tool, hat, top)


static func _captain(tool: SurfaceTool, top: Vector3) -> void:
	var navy: Color = Color("22303f")
	MeshKit.prism(tool, top - Vector3(0.0, 0.04, 0.0), 0.33, 0.37, 0.2, 18, Color("f7f7f2"))
	MeshKit.blob(tool, top + Vector3(0.0, 0.16, 0.0), Vector3(0.37, 0.06, 0.37), Color.WHITE)
	HatKit.tube(tool, top - Vector3(0.0, 0.045, 0.0), Vector2(0.335, 0.345), 0.08, navy, 18)
	# Visor: a curved shell of three tilted pieces, lighter on top.
	for piece: int in 3:
		var angle: float = -PI * 0.5 + (float(piece) - 1.0) * 0.42
		var at: Vector3 = top + Vector3(cos(angle) * 0.36, -0.03, sin(angle) * 0.36)
		MeshKit.box(
			tool,
			at,
			Vector3(0.2, 0.03, 0.17),
			Color("141c26"),
			Basis(Vector3.UP, -angle - PI * 0.5) * Basis(Vector3.RIGHT, 0.32),
			Color("33465c")
		)
	# Gold cord above the visor and the anchor badge.
	HatKit.stick(
		tool, top + Vector3(-0.27, 0.0, -0.25), top + Vector3(0.27, 0.0, -0.25), 0.015, GOLD
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool, top + Vector3(side * 0.27, 0.0, -0.25), Vector3.ONE * 0.028, GOLD, Basis(), 6, 4
		)
	var badge: Vector3 = top + Vector3(0.0, 0.08, -0.36)
	MeshKit.blob(tool, badge, Vector3(0.075, 0.07, 0.02), navy.lightened(0.15), Basis(), 8, 5)
	MeshKit.box(tool, badge + Vector3(0.0, 0.005, -0.02), Vector3(0.014, 0.09, 0.01), GOLD)
	MeshKit.box(tool, badge + Vector3(0.0, 0.03, -0.02), Vector3(0.05, 0.012, 0.01), GOLD)
	MeshKit.box(
		tool,
		badge + Vector3(0.0, -0.035, -0.02),
		Vector3(0.07, 0.014, 0.01),
		GOLD,
		Basis(Vector3.FORWARD, 0.0)
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			badge + Vector3(side * 0.085, -0.005, 0.0),
			Vector3(0.035, 0.016, 0.012),
			Color("f2b134"),
			Basis(Vector3.FORWARD, side * 0.7),
			6,
			4
		)


static func _bucket(tool: SurfaceTool, top: Vector3) -> void:
	var tin: Color = Color("8d99a6")
	var base: Vector3 = top + Vector3(0.0, -0.1, 0.0)
	MeshKit.prism(tool, base, 0.37, 0.29, 0.42, 16, tin)
	# Rolled rim at the bottom (the bucket is upside down) and two pressed ridges.
	HatKit.tube(
		tool, base - Vector3(0.0, 0.01, 0.0), Vector2(0.385, 0.385), 0.045, tin.lightened(0.2)
	)
	for lift: float in [0.14, 0.28]:
		var radius: float = lerpf(0.37, 0.29, lift / 0.42) + 0.006
		HatKit.tube(
			tool, base + Vector3(0.0, lift, 0.0), Vector2(radius, radius), 0.025, tin.darkened(0.18)
		)
	# Handle hanging off the side, with the ears it hangs in.
	for side: float in [-1.0, 1.0]:
		var ear: Vector3 = base + Vector3(side * 0.355, 0.2, 0.0)
		MeshKit.blob(tool, ear, Vector3(0.035, 0.05, 0.05), tin.darkened(0.3), Basis(), 6, 4)
	var last: Vector3 = base + Vector3(-0.37, 0.2, 0.0)
	for step: int in range(1, 9):
		var angle: float = PI * float(step) / 8.0
		var next: Vector3 = (
			base + Vector3(-cos(angle) * 0.37, 0.2 - sin(angle) * 0.18, -sin(angle) * 0.16)
		)
		HatKit.stick(tool, last, next, 0.012, Color("5c6670"))
		last = next
	# A dent from an old fall and a patch of rust.
	MeshKit.blob(
		tool,
		base + Vector3(0.22, 0.3, -0.2),
		Vector3(0.08, 0.06, 0.02),
		tin.darkened(0.12),
		Basis(Vector3.UP, 0.8),
		6,
		4
	)
	MeshKit.blob(
		tool,
		base + Vector3(-0.2, 0.08, -0.3),
		Vector3(0.06, 0.04, 0.02),
		Color("a0603a"),
		Basis(Vector3.UP, -0.6),
		6,
		4
	)


static func _duck(tool: SurfaceTool, top: Vector3) -> void:
	var yellow: Color = Color("ffd23f")
	MeshKit.blob(tool, top + Vector3(0.0, 0.08, 0.04), Vector3(0.25, 0.15, 0.29), yellow)
	MeshKit.blob(tool, top + Vector3(0.0, 0.29, -0.1), Vector3(0.14, 0.14, 0.13), yellow)
	# Tail tip and wings.
	MeshKit.blob(
		tool,
		top + Vector3(0.0, 0.17, 0.3),
		Vector3(0.08, 0.05, 0.1),
		yellow,
		Basis(Vector3.RIGHT, 0.6),
		8,
		5
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			top + Vector3(side * 0.22, 0.12, 0.06),
			Vector3(0.05, 0.09, 0.17),
			yellow.darkened(0.08),
			Basis(Vector3.FORWARD, side * 0.3),
			8,
			5
		)
		var eye: Vector3 = top + Vector3(side * 0.07, 0.33, -0.2)
		MeshKit.blob(tool, eye, Vector3(0.035, 0.04, 0.02), Color.WHITE, Basis(), 6, 4)
		MeshKit.blob(tool, eye + Vector3(0.0, 0.0, -0.015), Vector3.ONE * 0.02, INK, Basis(), 6, 4)
	MeshKit.blob(
		tool,
		top + Vector3(0.0, 0.26, -0.25),
		Vector3(0.08, 0.03, 0.07),
		Color("ff8c42"),
		Basis(),
		8,
		4
	)


static func _cone(tool: SurfaceTool, top: Vector3) -> void:
	var orange: Color = Color("ff7a1a")
	MeshKit.box(
		tool,
		top + Vector3(0.0, 0.0, 0.0),
		Vector3(0.52, 0.05, 0.52),
		orange.darkened(0.15),
		Basis(),
		orange
	)
	MeshKit.box(
		tool, top + Vector3(0.0, 0.035, 0.0), Vector3(0.44, 0.025, 0.44), orange.lightened(0.05)
	)
	# Cone in bands: orange, white reflective, orange, white, a rounded tip.
	var bands: PackedFloat32Array = [0.0, 0.16, 0.26, 0.38, 0.46, 0.56]
	for band: int in bands.size() - 1:
		var from: float = bands[band]
		var to: float = bands[band + 1]
		var tint: Color = orange if band % 2 == 0 else Color("f4f4f0")
		MeshKit.prism(
			tool,
			top + Vector3(0.0, 0.045 + from, 0.0),
			lerpf(0.2, 0.05, from / 0.56),
			lerpf(0.2, 0.05, to / 0.56),
			to - from,
			14,
			tint
		)
	MeshKit.blob(tool, top + Vector3(0.0, 0.6, 0.0), Vector3.ONE * 0.05, orange, Basis(), 8, 5)
	# Scuffs of the road on the base.
	MeshKit.box(tool, top + Vector3(0.16, 0.05, -0.2), Vector3(0.1, 0.01, 0.04), Color("4a4a4a"))


static func _chef(tool: SurfaceTool, top: Vector3) -> void:
	var cloth: Color = Color("fbfbf8")
	MeshKit.prism(tool, top - Vector3(0.0, 0.05, 0.0), 0.33, 0.32, 0.22, 18, cloth)
	# Pleats around the band.
	for pleat: int in 18:
		var angle: float = TAU * float(pleat) / 18.0
		var at: Vector3 = top + Vector3(cos(angle) * 0.33, 0.06, sin(angle) * 0.33)
		MeshKit.box(
			tool, at, Vector3(0.025, 0.2, 0.02), cloth.darkened(0.08), Basis(Vector3.UP, -angle)
		)
	# The puffed top of many soft pieces.
	MeshKit.blob(tool, top + Vector3(0.0, 0.3, 0.0), Vector3(0.36, 0.15, 0.36), cloth)
	for puff: int in 6:
		var angle: float = TAU * float(puff) / 6.0 + 0.3
		MeshKit.blob(
			tool,
			top + Vector3(cos(angle) * 0.22, 0.34, sin(angle) * 0.22),
			Vector3(0.17, 0.13, 0.17),
			cloth.darkened(0.03 * float(puff % 2)),
			Basis(),
			10,
			6
		)
	MeshKit.blob(
		tool, top + Vector3(0.0, 0.42, 0.0), Vector3(0.18, 0.1, 0.18), cloth, Basis(), 10, 6
	)


static func _crown(tool: SurfaceTool, top: Vector3) -> void:
	var gold: Color = GOLD
	MeshKit.blob(tool, top + Vector3(0.0, 0.02, 0.0), Vector3(0.27, 0.12, 0.27), Color("b0263a"))
	HatKit.tube(tool, top - Vector3(0.0, 0.03, 0.0), Vector2(0.3, 0.31), 0.15, gold, 20)
	HatKit.tube(
		tool, top - Vector3(0.0, 0.035, 0.0), Vector2(0.312, 0.312), 0.03, gold.lightened(0.25), 20
	)
	HatKit.tube(
		tool, top + Vector3(0.0, 0.1, 0.0), Vector2(0.312, 0.312), 0.025, gold.darkened(0.15), 20
	)
	for spike: int in 8:
		var angle: float = -PI * 0.5 + TAU * float(spike) / 8.0
		var at: Vector3 = top + Vector3(cos(angle) * 0.3, 0.12, sin(angle) * 0.3)
		MeshKit.prism(tool, at, 0.055, 0.0, 0.17, 4, gold.lightened(0.15), angle)
		MeshKit.blob(
			tool, at + Vector3(0.0, 0.18, 0.0), Vector3.ONE * 0.032, Color("fff1c4"), Basis(), 6, 4
		)
	# Jewels on the band: a big red one in front, blue and green around.
	var jewels: PackedColorArray = [
		Color("e4372e"), Color("2f6fd6"), Color("2ec27e"), Color("2f6fd6")
	]
	for index: int in 8:
		var angle: float = -PI * 0.5 + TAU * float(index) / 8.0
		var at: Vector3 = top + Vector3(cos(angle) * 0.318, 0.04, sin(angle) * 0.318)
		var size: float = 0.05 if index == 0 else 0.033
		MeshKit.blob(
			tool,
			at,
			Vector3(size, size, size * 0.6),
			jewels[index % 4],
			Basis(Vector3.UP, -angle),
			8,
			5
		)


static func _pirate(tool: SurfaceTool, top: Vector3) -> void:
	var felt: Color = INK
	MeshKit.blob(tool, top + Vector3(0.0, 0.06, 0.0), Vector3(0.3, 0.18, 0.3), felt)
	# Three brims turned up, with gold braid along the edge.
	for flap: int in 3:
		var angle: float = -PI * 0.5 + TAU * float(flap) / 3.0
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var at: Vector3 = top + out * 0.3 + Vector3(0.0, 0.08, 0.0)
		var basis: Basis = Basis(Vector3.UP, -angle - PI * 0.5) * Basis(Vector3.RIGHT, -0.7)
		MeshKit.box(tool, at, Vector3(0.5, 0.24, 0.035), felt.lightened(0.05), basis)
		HatKit.stick(
			tool,
			at + basis * Vector3(-0.25, 0.12, 0.0),
			at + basis * Vector3(0.25, 0.12, 0.0),
			0.014,
			GOLD
		)
		if flap == 0:
			_skull(tool, at + basis * Vector3(0.0, 0.0, -0.025), basis)


static func _skull(tool: SurfaceTool, at: Vector3, basis: Basis) -> void:
	var bone: Color = Color("f4f1e6")
	MeshKit.blob(
		tool, at + basis * Vector3(0.0, 0.03, 0.0), Vector3(0.06, 0.055, 0.02), bone, basis, 8, 5
	)
	MeshKit.box(
		tool, at + basis * Vector3(0.0, -0.025, 0.0), Vector3(0.06, 0.03, 0.02), bone, basis
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			at + basis * Vector3(side * 0.022, 0.035, -0.016),
			Vector3(0.016, 0.018, 0.008),
			INK,
			basis,
			6,
			4
		)
		MeshKit.box(
			tool,
			at + basis * Vector3(0.0, -0.075, 0.004),
			Vector3(0.16, 0.02, 0.012),
			bone,
			basis * Basis(Vector3.FORWARD, side * 0.5)
		)


static func _snorkel(tool: SurfaceTool, top: Vector3) -> void:
	var strap: Color = Color("ffd23f")
	HatKit.tube(tool, top - Vector3(0.0, 0.34, 0.0), Vector2(0.41, 0.41), 0.07, strap, 20)
	HatKit.tube(
		tool, top - Vector3(0.0, 0.33, 0.0), Vector2(0.415, 0.415), 0.012, strap.darkened(0.2), 20
	)
	# The mask: a rubber frame, glass with a glint, a buckle at each side.
	var mask: Vector3 = top + Vector3(0.0, -0.3, -0.37)
	MeshKit.box(tool, mask, Vector3(0.46, 0.22, 0.07), Color("2b2f45"))
	MeshKit.box(tool, mask + Vector3(0.0, 0.0, -0.04), Vector3(0.4, 0.16, 0.02), Color("8fd6f5"))
	MeshKit.box(
		tool,
		mask + Vector3(-0.1, 0.04, -0.052),
		Vector3(0.12, 0.025, 0.005),
		Color("e8f7fd"),
		Basis(Vector3.FORWARD, 0.3)
	)
	MeshKit.blob(
		tool,
		mask + Vector3(0.0, -0.1, -0.03),
		Vector3(0.07, 0.06, 0.05),
		Color("2b2f45"),
		Basis(),
		8,
		5
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			tool,
			top + Vector3(side * 0.405, -0.3, -0.12),
			Vector3(0.03, 0.09, 0.07),
			Color("c9ced4")
		)
	# The tube: up the right side with a bend at the top and white bands.
	var points: Array[Vector3] = [
		top + Vector3(0.42, -0.42, -0.06),
		top + Vector3(0.44, -0.05, -0.02),
		top + Vector3(0.43, 0.22, 0.0),
		top + Vector3(0.38, 0.32, -0.04),
	]
	for piece: int in 3:
		HatKit.stick(tool, points[piece], points[piece + 1], 0.04, Color("ff7a1a"))
		MeshKit.blob(tool, points[piece + 1], Vector3.ONE * 0.04, Color("ff7a1a"), Basis(), 6, 4)
	for band: float in [0.25, 0.6]:
		var at: Vector3 = points[1].lerp(points[2], band)
		MeshKit.prism(tool, at - Vector3(0.0, 0.015, 0.0), 0.045, 0.045, 0.03, 8, Color.WHITE)
	HatKit.stick(tool, points[0], points[0] + Vector3(-0.08, -0.02, -0.12), 0.03, Color("2b2f45"))


static func _earmuffs(tool: SurfaceTool, top: Vector3) -> void:
	var band: Color = Color("4a4a4a")
	# The band arcs over the head in short pieces and slides into the muffs.
	var last: Vector3 = top + Vector3(-0.36, -0.22, 0.0)
	for step: int in range(1, 11):
		var angle: float = PI - PI * float(step) / 10.0
		var next: Vector3 = (
			top + Vector3(cos(angle) * 0.36, sin(angle) * 0.1 - 0.22 + sin(angle) * 0.17, 0.0)
		)
		HatKit.stick(tool, last, next, 0.03, band.lightened(0.1 * float(step % 2)))
		last = next
	for side: float in [-1.0, 1.0]:
		var muff: Vector3 = top + Vector3(side * 0.42, -0.32, 0.0)
		MeshKit.prism(tool, muff, 0.13, 0.12, 0.05, 14, Color("6b6b6b"))
		MeshKit.blob(
			tool,
			muff + Vector3(side * 0.04, 0.0, 0.0),
			Vector3(0.09, 0.16, 0.16),
			Color("ff8fb1"),
			Basis(),
			12,
			7
		)
		for tuft: int in 6:
			var angle: float = TAU * float(tuft) / 6.0
			MeshKit.blob(
				tool,
				muff + Vector3(side * 0.07, sin(angle) * 0.12, cos(angle) * 0.12),
				Vector3(0.05, 0.05, 0.05),
				Color("ffb3c9"),
				Basis(),
				6,
				4
			)


static func _laurel(tool: SurfaceTool, top: Vector3) -> void:
	var leaf: Color = Color("6aa84f")
	for side: float in [-1.0, 1.0]:
		# A thin branch from the back around to the front, leaves in pairs along it.
		var last: Vector3 = top + Vector3(0.0, -0.05, 0.31)
		for step: int in range(1, 11):
			var angle: float = PI * 0.5 - PI * 0.93 * float(step) / 10.0
			var next: Vector3 = top + Vector3(side * cos(angle) * 0.31, -0.04, sin(angle) * 0.31)
			HatKit.stick(tool, last, next, 0.012, Color("4f7a3a"))
			for lean: float in [-1.0, 1.0]:
				var out: Vector3 = Vector3(side * cos(angle), 0.0, sin(angle))
				var at: Vector3 = next + Vector3(0.0, 0.04 * lean, 0.0) + out * 0.02
				MeshKit.blob(
					tool,
					at,
					Vector3(0.075, 0.03, 0.035),
					leaf.darkened(0.12 * float((step + int(lean)) % 2)),
					(
						Basis(Vector3.UP, -side * angle + PI * 0.5)
						* Basis(Vector3.FORWARD, lean * 0.6)
					),
					6,
					4
				)
			last = next
		MeshKit.blob(
			tool,
			top + Vector3(side * 0.12, -0.01, -0.29),
			Vector3.ONE * 0.022,
			Color("b03a2e"),
			Basis(),
			6,
			4
		)
	# A ribbon tied at the back.
	for side: float in [-1.0, 1.0]:
		MeshKit.box(
			tool,
			top + Vector3(side * 0.05, -0.22, 0.36),
			Vector3(0.05, 0.18, 0.01),
			Color("e4c36a"),
			Basis(Vector3.FORWARD, side * 0.3)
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
