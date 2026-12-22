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
	"pump": Vector4(1.0, 0.45, 0.6, 2.6),
	"perch": Vector4(-0.4, 1.1, -2.9, 3.9),
	"bumpers": Vector4(0.0, 0.3, -3.6, 3.4),
	"tiller": Vector4(0.0, 0.2, 3.5, 3.6),
	"boathook": Vector4(-1.0, 0.6, -1.2, 4.0),
	"drum": Vector4(-0.7, 0.35, 2.9, 2.5),
	"ladder": Vector4(1.5, 0.1, 1.9, 2.8),
	"icebreaker": Vector4(0.0, 0.2, -3.9, 3.6),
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


## The boat with one part on it, seen from close to the part.
static func of_part(id: String, extent: Vector2) -> StagePicture:
	var picture: StagePicture = StagePicture.new(extent)
	var boat: BoatModel = BoatModel.new()
	picture._view.add_child(boat)
	boat.build(2, {id: 1}, 1)
	boat.set_water(0.0, 0.0, Color.WHITE)
	var spot: Vector4 = PARTS.get(id, Vector4(0.0, 0.2, 0.0, 9.0))
	var from: Vector3 = Vector3(0.62, 0.52, 0.85)
	if spot.z < -1.0:
		from = Vector3(0.7, 0.5, -0.8)
	elif id == "keel":
		from = Vector3(1.0, -0.12, 0.5)
	elif id == "grippy_deck":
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


func _look(at: Vector3, from: Vector3, away: float) -> void:
	_camera.look_at_from_position(at + from.normalized() * away, at)


func _process(delta: float) -> void:
	if _actor == null:
		return
	_actor.set_mood(_mood)
	_actor.pose(CrewMember.State.STANDING, 0.0, false, false, false, delta)
