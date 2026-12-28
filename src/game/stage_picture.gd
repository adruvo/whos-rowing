class_name StagePicture
extends SubViewportContainer
## A small stage inside a panel: a model in its own light, drawn once (a boat part in the
## boatyard) or every frame (the rower on the pay slip).

## Where the camera looks and from how far for each boat part.
const PARTS: Dictionary[String, Vector4] = {
	"repair": Vector4(0.0, 0.2, 0.0, 9.6),
	"hull_plates": Vector4(1.0, 0.1, 0.4, 5.4),
	"high_rails": Vector4(0.6, 0.6, 0.0, 5.8),
	"grippy_deck": Vector4(0.0, 0.1, 0.0, 4.6),
	"big_blades": Vector4(3.3, 0.5, 1.6, 3.4),
	"keel": Vector4(0.0, -0.45, -0.4, 5.6),
	"anchor": Vector4(-0.5, 0.45, -3.3, 2.7),
	"sail": Vector4(0.0, 1.9, -2.6, 6.4),
	"spare_oar": Vector4(2.4, 0.5, 1.6, 5.2),
	"horn": Vector4(0.45, 0.95, -3.1, 2.5),
	"pump": Vector4(0.0, 0.5, 1.62, 3.0),
	"net": Vector4(0.7, 0.5, -3.0, 3.0),
	"hatch": Vector4(0.0, 0.1, 0.0, 3.8),
	"perch": Vector4(-0.4, 1.1, -2.9, 3.9),
	"bumpers": Vector4(0.0, 0.3, -3.6, 3.4),
	"tiller": Vector4(0.0, 0.2, 3.5, 3.6),
	"boathook": Vector4(-1.0, 0.6, -1.2, 4.0),
	"drum": Vector4(-0.7, 0.35, 2.9, 2.5),
	"ladder": Vector4(1.5, 0.1, 1.9, 2.8),
	"icebreaker": Vector4(0.0, 0.2, -3.9, 3.6),
}
## What to show of each step of a kit: the part it is about, or for a step without one the place
## where it happens.
const STEPS: Dictionary[String, Array] = {
	"racer": ["drum", "big_blades", "spare_oar"],
	"tinker": ["pump", "hull_plates", "pump"],
	"fisher": ["boathook", "net", "ladder"],
	"icebreaker": ["icebreaker", "bumpers", "icebreaker"],
	"circus": ["grippy_deck", "horn", "grippy_deck"],
	"smuggler": ["hatch", "keel", "hatch"],
}

## The crates around the rower: types (CrateDefs) and places.
const LOAD: PackedInt32Array = [0, 4, 3]
const LOAD_AT: PackedVector3Array = [
	Vector3(-1.15, 0.0, -0.5), Vector3(1.15, 0.0, -0.6), Vector3(1.1, CrateModel.SIZE, -0.62)
]

var _view: SubViewport = SubViewport.new()
var _camera: Camera3D = Camera3D.new()
var _actor: CharacterModel
var _mood: FaceModel.Mood = FaceModel.Mood.HAPPY


func _init(extent: Vector2) -> void:
	custom_minimum_size = extent
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.size = Vector2i(extent)
	add_child(_view)
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("a9c9dc")
	environment.ambient_light_energy = 0.75
	_camera.environment = environment
	_camera.fov = 32.0
	_view.add_child(_camera)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 38.0, 0.0)
	sun.light_color = Color("fff0d2")
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 24.0
	_view.add_child(sun)


## The boat with a part, or with a kit up to a step, seen from close to what is new.
static func of_part(id: String, extent: Vector2, step: int = 1) -> StagePicture:
	var picture: StagePicture = StagePicture.new(extent)
	var boat: BoatModel = BoatModel.new()
	picture._view.add_child(boat)
	boat.build(2, {id: step}, 1)
	if STEPS.has(id):
		id = STEPS[id][clampi(step, 1, KitDefs.STEPS) - 1]
	boat.set_water(0.0, 0.0, Color.WHITE)
	var spot: Vector4 = PARTS.get(id, Vector4(0.0, 0.2, 0.0, 9.0))
	var from: Vector3 = Vector3(0.62, 0.52, 0.85)
	if spot.z < -1.0:
		from = Vector3(0.7, 0.5, -0.8)
	elif id == "keel":
		from = Vector3(1.0, -0.12, 0.5)
	elif id == "grippy_deck" or id == "hatch":
		from = Vector3(0.4, 0.95, 0.6)
	if spot.x < -0.6:
		from.x = -from.x
	picture._look(Vector3(spot.x, spot.y, spot.z), from, spot.w)
	picture._view.render_target_update_mode = SubViewport.UPDATE_ONCE
	return picture


## The rower of a slot on a crate, glad or sorry.
static func of_rower(slot: int, hat: String, glad: bool, extent: Vector2) -> StagePicture:
	var picture: StagePicture = StagePicture.new(extent)
	var floor_tool: SurfaceTool = MeshKit.begin()
	for plank: int in 7:
		MeshKit.box(
			floor_tool,
			Vector3(0.0, -0.08, -1.5 + 0.5 * float(plank)),
			Vector3(4.4, 0.16, 0.47),
			RiverProps.WOOD.darkened(0.18 * RiverScenery.hash_of(plank * 7))
		)
	picture._view.add_child(MeshKit.instance(floor_tool))
	picture._actor = CharacterModel.new()
	picture._actor.build(slot, hat, false)
	picture._actor.rotation.y = PI - 0.25
	picture._mood = FaceModel.Mood.CHEER if glad else FaceModel.Mood.OOPS
	picture._view.add_child(picture._actor)
	for crate: int in 3 if glad else 1:
		var box: CrateModel = CrateModel.new()
		picture._view.add_child(box)
		box.build(LOAD[crate])
		box.position = LOAD_AT[crate]
		box.rotation.y = 0.3 - 0.35 * float(crate)
	if glad:
		picture._actor.cheer(3600.0)
	picture._look(Vector3(0.0, 0.92, 0.0), Vector3(0.0, 0.22, 1.0), 4.9)
	return picture


## A river with the boat on it and the captain aboard. look: paint, pennant and hat.
static func of_voyage(
	river: int,
	hull: int,
	look: PackedStringArray,
	extent: Vector2,
	kits: PackedStringArray = PackedStringArray()
) -> StagePicture:
	var picture: StagePicture = StagePicture.new(extent)
	picture._stand_on(river)
	var boat: BoatModel = BoatModel.new()
	picture._view.add_child(boat)
	boat.build(2, {} if kits.is_empty() else KitDefs.pack(kits), 1, hull, look[0], look[1])
	boat.set_water(0.0, 0.0, Color.WHITE)
	boat.rotation.y = -0.5
	picture._actor = CharacterModel.new()
	picture._actor.build(0, look[2], false)
	boat.add_child(picture._actor)
	picture._actor.position = Vector3(0.0, BoatModel.DECK_Y, 0.2)
	picture._actor.rotation.y = PI + 0.3
	picture._look(Vector3(0.0, 1.7, 0.0), Vector3(0.3, 0.17, 1.0), 14.5)
	return picture


## The light, the water and the banks of a river.
func _stand_on(river: int) -> void:
	var colors: PackedColorArray = PackedColorArray()
	for hex: String in RiverScenery.PALETTES[river].split(" "):
		colors.append(Color(hex))
	var light: Dictionary = RiverAir.LIGHTS[river]
	var air: Environment = _camera.environment
	_view.transparent_bg = false
	var haze: String = light["haze"]
	air.background_color = Color(haze)
	air.fog_enabled = true
	air.fog_mode = Environment.FOG_MODE_DEPTH
	air.fog_light_color = Color(haze)
	air.fog_depth_begin = 14.0
	air.fog_depth_end = 75.0
	air.fog_density = 0.85
	_shore(river, colors)


## Water, a bank with trees and hills behind, in the colors of a river.
func _shore(river: int, colors: PackedColorArray) -> void:
	var snowy: bool = RiverDefs.IDS[river] == "floes"
	var tool: SurfaceTool = MeshKit.begin()
	var water: Color = colors[0].lerp(colors[1], 0.55)
	MeshKit.box(
		tool, Vector3(0.0, -0.55, 0.0), Vector3(90.0, 1.0, 30.0), MeshKit.glossy(water, 0.8)
	)
	for ripple: int in 26:
		var h1: float = RiverScenery.hash_of(ripple * 13 + river)
		var h2: float = RiverScenery.hash_of(ripple * 29 + river)
		MeshKit.blob(
			tool,
			Vector3(h1 * 22.0 - 11.0, -0.05, h2 * 15.0 - 9.5),
			Vector3(0.5 + h2 * 0.9, 0.02, 0.05),
			colors[1].lightened(0.35),
			Basis(),
			8,
			4
		)
	MeshKit.blob(
		tool, Vector3(0.0, -0.5, -16.0), Vector3(48.0, 1.1, 5.2), colors[2], Basis(), 28, 8
	)
	MeshKit.blob(
		tool, Vector3(0.0, -0.4, -22.0), Vector3(60.0, 2.0, 9.0), colors[3], Basis(), 28, 8
	)
	for hill: int in 5:
		var tall: float = 7.0 + 8.0 * RiverScenery.hash_of(hill * 7 + river * 3)
		MeshKit.blob(
			tool,
			Vector3(-32.0 + 16.0 * float(hill), -2.0, -46.0),
			Vector3(15.0, tall, 9.0),
			colors[4].lerp(colors[5], 0.35),
			Basis(),
			20,
			10
		)
	_view.add_child(MeshKit.instance(tool))
	var needles: bool = RiverDefs.IDS[river] in ["thunder", "floes"]
	var leaves: ShaderMaterial = LeafKit.material(0.9 if snowy else 0.0)
	var trees: MultiMesh = MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.use_colors = true
	trees.mesh = LeafKit.mesh(LeafKit.Plant.PINE if needles else LeafKit.Plant.OAK)
	trees.instance_count = 12
	for tree: int in trees.instance_count:
		var h: float = RiverScenery.hash_of(tree * 17 + river * 5)
		var at: Vector3 = Vector3(-21.0 + 3.8 * float(tree) + h, 1.0, -18.5 - 4.5 * h)
		trees.set_instance_transform(
			tree, Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3.ONE * (0.75 + 0.4 * h)), at)
		)
		trees.set_instance_color(tree, colors[6].lerp(colors[7], 1.0 if h > 0.6 else h * 0.4))
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = trees
	node.material_override = leaves
	_view.add_child(node)


func _look(at: Vector3, from: Vector3, away: float) -> void:
	_camera.look_at_from_position(at + from.normalized() * away, at)


func _process(delta: float) -> void:
	if _actor == null:
		return
	_actor.set_mood(_mood)
	_actor.pose(CrewMember.State.STANDING, 0.0, false, false, false, delta)
