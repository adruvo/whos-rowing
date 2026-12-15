extends Node3D
## A plain stage for close-up pictures of the cosmetics: rowers with hats, boats with their
## paint and pennant. Used by `tools\autoplay.cmd WxH wardrobe` for before and after shots.

const HATS_PER_PAGE: int = 4
const BOATS_PER_PAGE: int = 3

var camera: Camera3D = Camera3D.new()
var _shown: Array[Node3D] = []
var _people: Array[CharacterModel] = []


func _ready() -> void:
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("9fc7d9")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dfe6f5")
	environment.ambient_light_energy = 0.4
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_color = Color("ffedc4")
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42.0, 30.0, 0.0)
	add_child(sun)
	var ground: SurfaceTool = MeshKit.begin()
	MeshKit.box(ground, Vector3(0.0, -0.05, 0.0), Vector3(60.0, 0.1, 60.0), Color("5d8f4a"))
	add_child(MeshKit.instance(ground, false))
	camera.fov = 40.0
	add_child(camera)
	camera.make_current()


## Takes every picture: wait(seconds) and shot(label) come from the playtest tool.
func walk(wait: Callable, shot: Callable) -> void:
	for page: int in hat_pages():
		show_hats(page)
		await wait.call(0.5)
		await shot.call("hats_%d" % page)
	for page: int in paint_pages():
		show_paints(page)
		await wait.call(0.3)
		await shot.call("paints_%d" % page)
	for index: int in range(1, CosmeticDefs.PENNANTS.size()):
		show_pennant(index)
		await wait.call(0.3)
		await shot.call("pennant_%s" % CosmeticDefs.PENNANTS[index])


func hat_pages() -> int:
	return ceili(float(HatDefs.count()) / float(HATS_PER_PAGE))


## Rowers in a row, each with one hat, seen from the front a little from the side.
func show_hats(page: int) -> void:
	_clear()
	for index: int in HATS_PER_PAGE:
		var hat: int = page * HATS_PER_PAGE + index
		if hat >= HatDefs.count():
			break
		var person: CharacterModel = CharacterModel.new()
		add_child(person)
		person.build(index, HatDefs.IDS[hat], false)
		person.position = Vector3((float(index) - 1.5) * 1.5, 0.0, 0.0)
		person.rotation.y = 0.35
		_shown.append(person)
		_people.append(person)
	camera.position = Vector3(0.0, 2.2, -6.4)
	camera.look_at(Vector3(0.0, 1.55, 0.0))


func paint_pages() -> int:
	return ceili(float(CosmeticDefs.PAINTS.size()) / float(BOATS_PER_PAGE))


## Boats side by side, each in one paint, every pennant along the pages.
func show_paints(page: int) -> void:
	_clear()
	for index: int in BOATS_PER_PAGE:
		var paint: int = page * BOATS_PER_PAGE + index
		if paint >= CosmeticDefs.PAINTS.size():
			break
		var pennant: String = CosmeticDefs.PENNANTS[paint % CosmeticDefs.PENNANTS.size()]
		var boat: BoatModel = BoatModel.new()
		add_child(boat)
		boat.build(2, {}, 0, paint % HullDefs.count(), CosmeticDefs.PAINTS[paint], pennant)
		boat.position = Vector3((float(index) - 1.0) * 4.6, 0.4, 0.0)
		boat.rotation.y = 0.5
		_shown.append(boat)
	camera.position = Vector3(2.0, 6.5, -13.0)
	camera.look_at(Vector3(0.0, 0.9, 0.0))


## The stern of one boat per pennant, near enough to see the flag.
func show_pennant(index: int) -> void:
	_clear()
	var boat: BoatModel = BoatModel.new()
	add_child(boat)
	boat.build(
		2,
		{},
		0,
		0,
		CosmeticDefs.PAINTS[index * 2 % CosmeticDefs.PAINTS.size()],
		CosmeticDefs.PENNANTS[index]
	)
	boat.position = Vector3(0.0, 0.4, 0.0)
	_shown.append(boat)
	camera.position = Vector3(-3.6, 2.9, 4.6)
	camera.look_at(Vector3(0.6, 2.3, 3.8))


## Lets the rowers breathe and blink like in the game.
func _process(delta: float) -> void:
	for person: CharacterModel in _people:
		person.pose(CrewMember.State.STANDING, 0.0, false, false, false, delta)


func _clear() -> void:
	for node: Node3D in _shown:
		node.queue_free()
	_shown.clear()
	_people.clear()
