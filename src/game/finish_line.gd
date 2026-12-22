class_name FinishLine
extends RefCounted
## The end of a leg: buoys across the river, striped posts with a line of pennants, and the
## delivery dock on the left bank further down.

## The delivery dock stands this far past the finish line (m).
const DELIVERY_AHEAD: float = 50.0
## Posts: height above the water and number of painted bands.
const POST: float = 5.2
const BANDS: int = 5
## The pennants are gone nearer than x and whole beyond y (m from the camera).
const FADE: Vector2 = Vector2(6.0, 12.0)


## Puts the buoys and the delivery dock into tool and returns the posts and pennants.
static func build(river: River, tool: SurfaceTool, snowy: bool = false) -> MeshInstance3D:
	var y: float = river.finish_y()
	var center: float = river.center_at(y)
	var half: float = river.half_width_at(y)
	var water: float = RiverScenery.surface_height(river, y)
	# Buoys across the line and a delivery dock on the left bank, far enough down the river
	# that the camera over the finished boat does not have it in the picture.
	for buoy: int in 7:
		var x: float = lerpf(center - half + 1.0, center + half - 1.0, float(buoy) / 6.0)
		var tint: Color = Color("ff5d5d") if buoy % 2 == 0 else Color.WHITE
		MeshKit.prism(tool, Vector3(x, water - 0.1, -y), 0.35, 0.2, 0.55, 6, tint)
	var at: float = y + DELIVERY_AHEAD
	var bank: float = river.center_at(at) - river.half_width_at(at)
	var deck_water: float = RiverScenery.surface_height(river, at)
	MeshKit.box(
		tool, Vector3(bank - 1.0, deck_water + 0.35, -at), Vector3(7.0, 0.2, 8.0), RiverProps.WOOD
	)
	for post: Vector2 in [Vector2(2.2, -3.6), Vector2(2.2, 3.6), Vector2(-1.5, 3.6)]:
		MeshKit.prism(
			tool,
			Vector3(bank - 1.0 + post.x, deck_water - 3.0, -at + post.y),
			0.2,
			0.18,
			4.1,
			10,
			RiverProps.WOOD_DARK
		)
	RiverProps.house(
		tool,
		Vector3(bank - 6.4, deck_water + 1.0, -at),
		0.0,
		RiverProps.WALLS[0],
		RiverProps.ROOFS[3],
		snowy,
		1.1
	)
	return _line(center, half, water, -y)


## Striped posts on both banks and a line of pennants between them, low enough to stay a
## line across the river from the camera. It dissolves when the camera comes close, so it
## never fills the picture.
static func _line(center: float, half: float, water: float, z: float) -> MeshInstance3D:
	var tool: SurfaceTool = MeshKit.begin()
	for side: float in [-1.0, 1.0]:
		var x: float = center + side * (half + 0.8)
		for band: int in BANDS:
			var tint: Color = Color("ff5d5d") if band % 2 == 0 else Color.WHITE
			var bottom: float = water - 0.5 + POST * float(band) / float(BANDS)
			MeshKit.prism(tool, Vector3(x, bottom, z), 0.2, 0.18, POST / float(BANDS), 6, tint)
	var flags: int = 14
	var top: float = water - 0.5 + POST - 0.3
	for flag: int in flags:
		var t: float = (float(flag) + 0.5) / float(flags)
		var x: float = lerpf(center - half - 0.8, center + half + 0.8, t)
		var sag: float = sin(t * PI) * 0.8
		var tint: Color = [Color("ff5d5d"), Color("ffc93c"), Color("4cc9f0"), Color("8fd14f")][
			flag % 4
		]
		MeshKit.tri(
			tool,
			Vector3(x - 0.42, top - sag, z),
			Vector3(x + 0.42, top - sag, z),
			Vector3(x, top - 0.8 - sag, z),
			tint,
			Vector3.BACK
		)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "FinishLine"
	node.mesh = tool.commit()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.95
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	material.distance_fade_min_distance = FADE.x
	material.distance_fade_max_distance = FADE.y
	node.material_override = material
	return node
