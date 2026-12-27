class_name HarbourCrowd
extends Node3D
## The harbour behind the dock (Harbour, docs/season.md): everybody who was served has a stall on
## the bank and waves when the boat casts off. It is the own harbour of whoever looks at it.

## The first stall is so far down the river from the dock, the next one so much further (m).
const FIRST: float = 8.5
const STEP: float = 4.3
const FROM_WATER: float = 2.3
## Nobody moves any more when the boat is so far away.
const FAR: float = 45.0
const TINTS: PackedColorArray = [
	Color("33557a"),
	Color("b58ac2"),
	Color("7f9a6b"),
	Color("e9b13c"),
	Color("f4f4ee"),
	Color("e3c53a"),
	Color("dfe8ee"),
	Color("c8433a"),
	Color("7cc0dc"),
	Color("9fd3c0"),
	Color("a5673d"),
	Color("d96b86"),
]
## Who helps at the stall (ActFigures), "" for nobody.
const HELP: PackedStringArray = ["", "goose", "", "", "cow", "", "penguin", "", "", "frog", "", ""]

var _river: River
var _puppets: Array[Puppet] = []
var _arms: Array[Node3D] = []
var _time: float = 0.0


## residents: stages of StageDefs whose clients live here.
func build(river: River, scenery: RiverScenery, residents: PackedInt32Array) -> void:
	_river = river
	for old: Node in get_children():
		old.queue_free()
	_puppets.clear()
	_arms.clear()
	for index: int in residents.size():
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var y: float = River.DOCK_Y + FIRST + STEP * float(index / 2) + (1.0 - side)
		_settle(residents[index], side, y, scenery.ground(side, FROM_WATER, y))


func count() -> int:
	return get_child_count()


func update(boat_y: float, delta: float) -> void:
	visible = boat_y < River.DOCK_Y + FAR
	if not visible or get_child_count() == 0:
		return
	_time += delta
	var is_calm: bool = Juice.reduced_motion
	for index: int in _arms.size():
		var wave: float = 0.0 if is_calm else 0.5 * sin(_time * 5.0 + float(index))
		_arms[index].rotation.z = signf(_arms[index].position.x) * -0.5 + wave
	for index: int in _puppets.size():
		var puppet: Puppet = _puppets[index]
		var lift: float = 0.0 if is_calm else 0.12 * sin(_time * 4.0 + float(index) * 1.7)
		puppet.mood = FaceModel.Mood.CHEER
		puppet.hands[0] = Vector3(-0.6, 1.25 + lift, -0.2)
		puppet.hands[1] = Vector3(0.6, 0.8, -0.3)
		puppet.animate(delta)


func _settle(stage: int, side: float, y: float, height: float) -> void:
	var stall: Node3D = Node3D.new()
	stall.name = "Stall%d" % (stage + 1)
	add_child(stall)
	var out: float = _river.half_width_at(y) + FROM_WATER
	stall.position = Vector3(_river.center_at(y) + side * out, height - 0.05, -y)
	# They look at the river, and a bit up it to the dock.
	stall.rotation.y = side * PI * 0.5 - side * 0.35
	var tint: Color = TINTS[stage % TINTS.size()]
	stall.add_child(MeshKit.kept(["harbour stall", tint.to_html()], HarbourCrowd.stall.bind(tint)))
	match StageDefs.rule(stage):
		StageDefs.Rule.WEDDING:
			for bride: int in 2:
				var troll: Puppet = WeddingKit.troll(stall, bride == 1)
				troll.scale *= 0.72
				_stand(troll, Vector3(-0.55 + 1.1 * float(bride), 0.0, 0.55))
		StageDefs.Rule.REGATTA:
			for one: int in 2:
				var brother: Puppet = HaddockKit.brother(one)
				stall.add_child(brother)
				_stand(brother, Vector3(-0.5 + float(one), 0.0, 0.5))
		StageDefs.Rule.PAIRS:
			for one: int in 2:
				var beaver: Puppet = BeaverActor.figure(stall, one == 0)
				_stand(beaver, Vector3(-0.5 + float(one), 0.35, 0.5))
		StageDefs.Rule.LUNCH:
			var hat: Node3D = MeshKit.kept(["auntie hat"], KrakenKit.hat)
			stall.add_child(hat)
			hat.position = Vector3(0.0, 1.05, 0.0)
			for index: int in 7:
				var piece: Node3D = MeshKit.kept(["auntie arm"], KrakenKit.piece)
				stall.add_child(piece)
				piece.scale = Vector3.ONE * (0.9 - 0.08 * float(index))
				var bend: float = 0.32 * float(index)
				piece.position = Vector3(1.5, 0.3 * float(index), 0.4 * cos(bend))
				piece.rotation = Vector3(PI * 0.5 - 0.2 * bend, 0.0, 0.0)
		_:
			_villager(stall, tint)
	if not HELP[stage].is_empty():
		var help: Node3D = ActFigures.part(HELP[stage])
		stall.add_child(help)
		help.position = Vector3(1.7, 0.0, 0.1)
	if StageDefs.rule(stage) == StageDefs.Rule.BELL:
		var bell: Node3D = MeshKit.kept(["bell"], BellActor.bell)
		stall.add_child(bell)
		bell.scale = Vector3.ONE * 0.5
		bell.position = Vector3(0.0, 1.95, -0.5)


func _stand(puppet: Puppet, at: Vector3) -> void:
	puppet.position = at
	puppet.rotation.y = 0.0
	_puppets.append(puppet)


func _villager(stall: Node3D, tint: Color) -> void:
	var body: Node3D = ActFigures.part("villager", tint)
	stall.add_child(body)
	body.position = Vector3(0.0, 0.42, 0.55)
	for side: float in [-1.0, 1.0]:
		var arm: Node3D = ActFigures.part("arm")
		body.add_child(arm)
		arm.position = Vector3(side * 0.27, 0.62, 0.0)
		_arms.append(arm)


## A counter with a striped roof, open to -Z.
static func stall(tool: SurfaceTool, tint: Color) -> void:
	var wood: Color = Color("9a6b3f")
	MeshKit.box(tool, Vector3(0.0, 0.45, -0.25), Vector3(2.2, 0.9, 0.5), wood)
	MeshKit.box(tool, Vector3(0.0, 0.93, -0.25), Vector3(2.4, 0.08, 0.66), wood.lightened(0.2))
	for side: float in [-1.0, 1.0]:
		MeshKit.box(tool, Vector3(side * 1.12, 1.15, -0.45), Vector3(0.1, 2.3, 0.1), wood)
		MeshKit.box(tool, Vector3(side * 1.12, 1.3, 0.95), Vector3(0.1, 2.6, 0.1), wood)
	var tilt: Basis = Basis(Vector3.RIGHT, 0.2)
	for stripe: int in 6:
		var ink: Color = tint if stripe % 2 == 0 else Color("fff7e6")
		var x: float = -1.1 + 0.44 * float(stripe)
		MeshKit.box(tool, Vector3(x, 2.48, 0.2), Vector3(0.44, 0.07, 1.8), ink, tilt)
		MeshKit.box(tool, Vector3(x, 2.18, -0.68), Vector3(0.44, 0.26, 0.05), ink)
