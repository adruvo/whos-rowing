class_name MarkKit
extends RefCounted
## The marks of the parcels: a colour and a shape, the same on a crate and on the sign of its
## client, so nobody has to read and nobody has to tell colours apart.

const PAPER: Color = Color("fff4dc")
const FRAME: Color = Color("5a3a22")
## By mark, 1 to 3: a red ring, a blue star, a green leaf.
const COLORS: PackedColorArray = [
	Color("fff4dc"), Color("e0432f"), Color("2f72d8"), Color("3f9e3c")
]
const NAMES: PackedStringArray = ["", "MARK_RING", "MARK_STAR", "MARK_LEAF"]


static func key_of(mark: int) -> String:
	return NAMES[clampi(mark, 0, NAMES.size() - 1)]


static func color_of(mark: int) -> Color:
	return COLORS[clampi(mark, 0, COLORS.size() - 1)]


## A board with the mark on both sides, as wide as size, that looks toward +Z.
static func board(tool: SurfaceTool, at: Vector3, mark: int, size: float) -> void:
	MeshKit.box(tool, at, Vector3(size, size, 0.1), FRAME)
	for way: float in [1.0, -1.0]:
		MeshKit.box(
			tool, at + Vector3(0.0, 0.0, 0.04 * way), Vector3(size * 0.88, size * 0.88, 0.07), PAPER
		)
		shape(tool, at + Vector3(0.0, 0.0, 0.09 * way), mark, size * 0.36)


## Only the shape, flat, with this radius.
static func shape(tool: SurfaceTool, at: Vector3, mark: int, radius: float) -> void:
	var color: Color = MeshKit.glossy(color_of(mark), 0.3)
	match mark:
		1:
			for step: int in 14:
				var turn: Basis = Basis(Vector3.BACK, TAU * float(step) / 14.0)
				MeshKit.box(
					tool,
					at + turn * Vector3(0.0, radius * 0.78, 0.0),
					Vector3(radius * 0.46, radius * 0.42, 0.05),
					color,
					turn
				)
		2:
			for step: int in 5:
				var tip: Basis = Basis(Vector3.BACK, TAU * float(step) / 5.0)
				for way: float in [1.0, -1.0]:
					var side: Basis = Basis(Vector3.BACK, TAU * (float(step) + 0.5 * way) / 5.0)
					for face: float in [0.03, -0.03]:
						MeshKit.tri(
							tool,
							at + Vector3(0.0, 0.0, face),
							at + tip * Vector3(0.0, radius * 1.1, 0.0) + Vector3(0.0, 0.0, face),
							at + side * Vector3(0.0, radius * 0.5, 0.0) + Vector3(0.0, 0.0, face),
							color,
							Vector3(0.0, 0.0, face)
						)
		3:
			var lean: Basis = Basis(Vector3.BACK, -0.6)
			MeshKit.blob(tool, at, Vector3(radius * 0.58, radius * 1.05, 0.05), color, lean, 14, 8)
			MeshKit.box(
				tool,
				at + lean * Vector3(0.0, -radius * 0.25, 0.0),
				Vector3(radius * 0.09, radius * 1.9, 0.12),
				color.darkened(0.45),
				lean
			)


## The little flag on a crate: a stick with a board that everybody on the deck can see.
static func flag(mark: int) -> MeshInstance3D:
	return MeshKit.kept(["parcel flag", mark], _flag.bind(mark), false)


static func _flag(tool: SurfaceTool, mark: int) -> void:
	MeshKit.prism(tool, Vector3(0.26, 0.5, -0.26), 0.03, 0.03, 0.95, 6, FRAME)
	board(tool, Vector3(0.26, 1.42, -0.26), mark, 0.62)
