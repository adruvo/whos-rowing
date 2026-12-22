class_name BankActs
extends Node3D
## Small scenes on the banks, one every few boat lengths of quiet river, each with something to
## laugh at when the boat comes by: an angler who lands a boot, a goose after a villager, a kid
## who jumps in, a cow that stares, a bear with an itch, penguins, frogs. Only for the eye: they
## follow from the river (ActPlan), so everybody sees the same, and nothing hits the boat.

## Something fell into the water: where, and how big the splash is.
signal splashed(at: Vector2, size: float)
## The moment to look at has come.
signal noticed(at: Vector3)
## A sound of a scene, with how much its pitch may differ.
signal sounded(sound: StringName, spread: float)

## Everything is drawn a little larger than life: it is seen from ten meters or more.
const SIZE: float = 1.45
## A scene begins when the boat is this many seconds, and at least so far (m), before it.
const LEAD_SECONDS: float = 2.6
const LEAD: float = 7.0
const SEEN_FROM: float = 60.0
const SEEN_BEHIND: float = -14.0
const PENGUIN_COUNT: int = 5
const FROG_COUNT: int = 4

var _scenery: RiverScenery
var _river: River
var _acts: Array[Act] = []
var _time: float = 0.0


## One scene: its place and how far it has come.
class Act:
	var kind: int = 0
	var y: float = 0.0
	var side: float = 1.0
	var root: Node3D
	## The parts that move, in the order the scene puts them in.
	var parts: Array[Node3D] = []
	## Seconds since it began, negative before.
	var age: float = -1.0
	## Cues that are over, one bit each.
	var done: int = 0


func steps(scenery: RiverScenery, river: River) -> Array[Callable]:
	_scenery = scenery
	_river = river
	_acts.clear()
	var list: Array[Callable] = []
	for spot: Vector3 in ActPlan.of(river):
		list.append(_build.bind(spot))
	return list


func _build(spot: Vector3) -> void:
	var act: Act = Act.new()
	act.kind = int(spot.x)
	act.y = spot.y
	act.side = spot.z
	act.root = Node3D.new()
	var offset: float = ActPlan.OUT[act.kind]
	var x: float = _river.center_at(act.y) + act.side * (_river.half_width_at(act.y) + offset)
	var height: float = _scenery.ground(act.side, offset, act.y) - 0.04
	var water: float = RiverScenery.surface_height(_river, act.y)
	if act.kind == ActPlan.Kind.FROGS:
		height = water
	# Its +X looks at the river, its +Z is up or down the river by the side.
	act.root.transform = Transform3D(
		Basis(Vector3.UP, PI if act.side > 0.0 else 0.0).scaled(Vector3.ONE * SIZE),
		Vector3(x, height, -act.y)
	)
	add_child(act.root)
	_acts.append(act)
	match act.kind:
		ActPlan.Kind.ANGLER:
			_add(act, "stump")
			_add_villager(act, 0)
			_add(act, "rod", act.parts[1])
			_add(act, "boot")
		ActPlan.Kind.GOOSE:
			_add_villager(act, 2)
			var goose: Node3D = _add(act, "goose")
			_add(act, "wing", goose).position = Vector3(0.12, 0.66, 0.05)
			_add(act, "wing", goose).position = Vector3(-0.12, 0.66, 0.05)
		ActPlan.Kind.DIVER:
			var plank: Node3D = _add(act, "plank")
			plank.position = Vector3(0.6, 0.35, 0.0)
			plank.rotation.y = -PI * 0.5
			_add_villager(act, 4)
		ActPlan.Kind.COW:
			_add(act, "cow").rotation.y = _toward(act, 0.75)
			_add(act, "cow_head", act.parts[0]).position = Vector3(0.0, 1.35, -0.75)
		ActPlan.Kind.BEAR:
			var tree: Node3D = _pine()
			tree.position = Vector3(-0.95, -0.2, 0.0)
			act.root.add_child(tree)
			act.parts.append(tree)
			_add(act, "bear").rotation.y = _toward(act, 0.45)
			for side: float in [-1.0, 1.0]:
				_add(act, "paw", act.parts[1]).position = Vector3(side * 0.48, 1.3, -0.05)
		ActPlan.Kind.PENGUINS:
			_add(act, "drift").rotation.y = -PI * 0.5
			for bird: int in PENGUIN_COUNT:
				_add(act, "penguin")
		ActPlan.Kind.FROGS:
			for frog: int in FROG_COUNT:
				_add(act, "lily")
				_add(act, "frog")
	_pose(act, Vector3.ZERO)


## The turn of a figure that looks at the river, and part of the way up it to the boat.
func _toward(act: Act, up_river: float) -> float:
	return -PI * 0.5 + act.side * up_river


func _add(act: Act, id: String, parent: Node3D = null, tint: Color = Color.WHITE) -> Node3D:
	var node: Node3D = ActFigures.part(id, tint)
	(parent if parent != null else act.root).add_child(node)
	act.parts.append(node)
	return node


## The tree the bear rubs its back on, of the same leaves as the wood behind it.
func _pine() -> Node3D:
	var one: MultiMesh = MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.use_colors = true
	one.mesh = LeafKit.mesh(LeafKit.Plant.PINE)
	one.instance_count = 1
	one.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * 0.8), Vector3.ZERO))
	one.set_instance_color(0, _scenery.palette[6])
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = one
	node.material_override = LeafKit.material(1.0 if _scenery.river_id() == "floes" else 0.0)
	return node


## Body, then legs and two arms as its children.
func _add_villager(act: Act, shirt: int) -> void:
	var tint: Color = CharacterModel.SHIRTS[(shirt + int(act.y)) % CharacterModel.SHIRTS.size()]
	var body: Node3D = _add(act, "villager", null, tint)
	body.add_child(ActFigures.part("legs"))
	for side: float in [-1.0, 1.0]:
		var arm: Node3D = ActFigures.part("arm")
		arm.position = Vector3(side * 0.27, 0.5, 0.0)
		body.add_child(arm)


## Both arms of a villager: how far up they are (radians from hanging) and out to the side.
func _arms(body: Node3D, lift: float, out: float) -> void:
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var arm: Node3D = body.get_child(1 + index)
		arm.basis = Basis.from_euler(Vector3(PI - lift, 0.0, side * out))


## boat: where it is in the world. rowing: false at the dock and after the finish.
func update(snapshot: LegSnapshot, boat: Vector3, delta: float) -> void:
	if _river == null:
		return
	_time += delta
	var lead: float = maxf(snapshot.boat_velocity.y * LEAD_SECONDS, LEAD)
	for act: Act in _acts:
		var ahead: float = act.y - snapshot.boat_position.y
		act.root.visible = ahead < SEEN_FROM and ahead > SEEN_BEHIND
		if not act.root.visible:
			continue
		if act.age < 0.0 and ahead < lead and snapshot.phase == LegSim.Phase.RIVER:
			act.age = 0.0
			noticed.emit(act.root.global_position + Vector3.UP)
		elif act.age >= 0.0:
			act.age += delta
		_pose(act, boat)


func act_count() -> int:
	return _acts.size()


## The scenes the boat has set off so far.
func begun() -> int:
	var total: int = 0
	for act: Act in _acts:
		total += 1 if act.age >= 0.0 else 0
	return total


## True once, when the scene gets to this second.
func _cue(act: Act, bit: int, at: float) -> bool:
	if act.age < at or act.done & (1 << bit) != 0:
		return false
	act.done |= 1 << bit
	return true


func _splash(part: Node3D, size: float) -> void:
	var at: Vector3 = part.global_position
	splashed.emit(Vector2(at.x, -at.z), size)


func _pose(act: Act, boat: Vector3) -> void:
	match act.kind:
		ActPlan.Kind.ANGLER:
			_angler(act)
		ActPlan.Kind.GOOSE:
			_goose(act)
		ActPlan.Kind.DIVER:
			_diver(act)
		ActPlan.Kind.COW:
			_cow(act, boat)
		ActPlan.Kind.BEAR:
			_bear(act)
		ActPlan.Kind.PENGUINS:
			_penguins(act)
		ActPlan.Kind.FROGS:
			_frogs(act)


## A bite, a fight, and a boot that lands on the angler's own head.
func _angler(act: Act) -> void:
	var body: Node3D = act.parts[1]
	var rod: Node3D = act.parts[2]
	var boot: Node3D = act.parts[3]
	var t: float = act.age
	var pull: float = smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(1.5, 1.7, t))
	var fight: float = pull * sin(_time * 26.0)
	var fallen: float = smoothstep(2.35, 2.75, t)
	body.position = Vector3(-0.1 - 0.75 * fallen, lerpf(0.72, 0.36, fallen), 0.0)
	body.rotation = Vector3(0.28 * pull + 1.5 * fallen, _toward(act, 0.35), fight * 0.05)
	var legs: Node3D = body.get_child(0)
	legs.rotation.x = -1.35 - fallen * (0.2 + 0.25 * sin(_time * 11.0))
	_arms(body, 1.45 + 0.3 * pull + 0.6 * fallen, 0.12 + 0.7 * fallen)
	rod.position = Vector3(0.0, 0.5, -0.45)
	rod.rotation = Vector3(-1.1 + 0.55 * pull + 0.6 * fallen + fight * 0.06, 0.0, 0.0)
	var sea: Vector3 = Vector3(2.6, -0.5, act.side * -0.9)
	var crown: Vector3 = Vector3(-0.1, 2.0, 0.0)
	boot.visible = t > 1.5
	if t <= 2.35:
		var way: float = clampf((t - 1.5) / 0.85, 0.0, 1.0)
		boot.position = sea.lerp(crown, way) + Vector3.UP * sin(way * PI) * 1.9
		boot.rotation = Vector3(way * 9.4, 0.0, 0.0)
	else:
		boot.transform = body.transform * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 1.55, 0))
	if _cue(act, 0, 0.1):
		sounded.emit(&"splash_small", 0.1)
	if _cue(act, 1, 1.5):
		boot.position = sea
		_splash(boot, 0.9)
		sounded.emit(&"splash_mid", 0.1)
	if _cue(act, 2, 2.35):
		sounded.emit(&"boing", 0.1)


## Round and round: the villager in front, the goose behind with its neck out.
func _goose(act: Act) -> void:
	var body: Node3D = act.parts[0]
	var goose: Node3D = act.parts[1]
	var running: bool = act.age >= 0.0
	# Up the river to the boat and back. Before that both stand and stare at each other.
	var run: float = maxf(act.age, 0.0) * 1.15
	var up: float = act.side * -1.0
	_run_on(body, run, up)
	_run_on(goose, run - 0.42, up)
	var beat: float = sin(_time * 24.0)
	if running:
		body.position.y = 0.62 + absf(sin(_time * 13.0)) * 0.16
		(body.get_child(0) as Node3D).rotation.x = sin(_time * 13.0) * 0.5
		_arms(body, 2.9 + 0.2 * beat, 0.5)
		goose.position.y = absf(beat) * 0.12
	else:
		body.position.y = 0.62
		body.rotation.y += PI
		_arms(body, 0.4, 0.25)
	for index: int in 2:
		var side: float = 1.0 if index == 0 else -1.0
		var spread: float = 0.5 + 0.7 * beat if running else -1.1
		var wing: Node3D = act.parts[2 + index]
		wing.basis = (
			Basis(Vector3.BACK, side * spread) * Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
		)
	for honk: int in 3:
		if _cue(act, honk, 0.1 + 1.15 * float(honk)):
			sounded.emit(&"goose", 0.12)


## A place on a long flat loop along the bank: it starts at the far end and leads up the river.
func _run_on(node: Node3D, run: float, up: float) -> void:
	var angle: float = run * PI * 0.55
	node.position = Vector3(0.6 * sin(angle), 0.0, -up * 2.9 * cos(angle))
	var way: Vector3 = Vector3(0.6 * cos(angle), 0.0, up * 2.9 * sin(angle))
	node.rotation = Vector3(0.0, atan2(-way.x, -way.z), 0.0)


## A run-up, a tuck, a splash, and a head that comes up again.
func _diver(act: Act) -> void:
	var body: Node3D = act.parts[1]
	var legs: Node3D = body.get_child(0)
	var t: float = act.age
	var look: float = _toward(act, 0.0)
	body.visible = true
	body.scale = Vector3.ONE * 0.86
	if t < 0.0:
		body.position = Vector3(0.1, 0.95 + absf(sin(_time * 5.0)) * 0.1, 0.0)
		body.rotation = Vector3(0.0, _toward(act, 0.7), 0.0)
		_arms(body, 2.6 + 0.4 * sin(_time * 9.0), 0.35)
		return
	var run: float = clampf(t / 0.8, 0.0, 1.0)
	var air: float = clampf((t - 0.8) / 0.95, 0.0, 1.0)
	if air < 1.0:
		body.position = Vector3(0.1 + 2.1 * run + 2.0 * air, 0.95, 0.0)
		body.position.y += absf(sin(run * 12.0)) * 0.12 + 5.2 * air * (1.0 - air) - 1.35 * air
		body.rotation = Vector3(-TAU * air, look, 0.0)
		legs.rotation.x = lerpf(sin(_time * 18.0) * 0.6, -2.0, smoothstep(0.0, 0.25, air))
		_arms(body, lerpf(0.9, 1.5, air), 0.1)
	else:
		var up: float = smoothstep(2.5, 2.8, t)
		body.position = Vector3(4.2, lerpf(-2.2, -0.75, up) + sin(_time * 3.0) * 0.05, 0.0)
		body.rotation = Vector3(0.0, _toward(act, 0.8), 0.0)
		legs.rotation.x = 0.0
		_arms(body, 2.7 + 0.35 * sin(_time * 10.0), 0.3)
	if _cue(act, 0, 0.8):
		sounded.emit(&"boing_low", 0.15)
	if _cue(act, 1, 1.75):
		_splash(body, 2.0)
		sounded.emit(&"splash_big", 0.12)
	if _cue(act, 2, 2.6):
		sounded.emit(&"hooray", 0.3)


## Chews and never lets the boat out of its eyes, as far as a neck goes and then some.
func _cow(act: Act, boat: Vector3) -> void:
	var cow: Node3D = act.parts[0]
	var head: Node3D = act.parts[1]
	var t: float = act.age
	var turn: float = 0.0
	if is_inside_tree() and boat != Vector3.ZERO:
		var local: Vector3 = cow.to_local(boat) - head.position
		turn = clampf(atan2(-local.x, -local.z), -2.4, 2.4)
	head.rotation.y = lerp_angle(head.rotation.y, turn, 0.12)
	var moo: float = smoothstep(1.3, 1.6, t) * (1.0 - smoothstep(2.5, 2.9, t))
	head.rotation.x = 0.06 * sin(_time * 5.0) - 0.05 + 0.5 * moo
	head.rotation.z = 0.05 * sin(_time * 2.5)
	if _cue(act, 0, 1.35):
		sounded.emit(&"moo", 0.1)


## An itch, a tree, bliss. Then it sees that it has company and waves.
func _bear(act: Act) -> void:
	var tree: Node3D = act.parts[0]
	var bear: Node3D = act.parts[1]
	var t: float = act.age
	var caught: float = smoothstep(1.5, 1.8, t)
	var rub: float = sin(_time * 8.0) * (1.0 - caught)
	bear.position = Vector3(-0.1, 0.1 + rub * 0.14, 0.0)
	bear.rotation = Vector3(-0.1 * (1.0 - caught), _toward(act, 0.45), rub * 0.1)
	bear.scale = Vector3(1.0 - rub * 0.04, 1.0 + rub * 0.06, 1.0 - rub * 0.04)
	tree.rotation = Vector3(0.0, 0.0, 0.025 * absf(rub))
	var wave: float = 0.45 * sin(_time * 10.0)
	(act.parts[2] as Node3D).basis = Basis(Vector3.BACK, lerpf(0.55 + 0.2 * rub, 2.9, caught))
	(act.parts[3] as Node3D).basis = Basis(
		Vector3.BACK, lerpf(-0.55 + 0.2 * rub, -0.5 - wave * 0.6, caught)
	)
	for scratch: int in 3:
		if _cue(act, scratch, 0.1 + 0.4 * float(scratch)):
			sounded.emit(&"creak_b", 0.2)
	if _cue(act, 3, 1.6):
		sounded.emit(&"growl", 0.05)


## Down the drift on their bellies, one after the other. The last one looks twice.
func _penguins(act: Act) -> void:
	for bird: int in PENGUIN_COUNT:
		var node: Node3D = act.parts[1 + bird]
		var turn: float = 0.55 * float(bird) + (0.9 if bird == PENGUIN_COUNT - 1 else 0.0)
		var way: float = clampf((act.age - turn) / 0.8, 0.0, 1.0)
		var line: float = 1.2 - 0.6 * float(bird)
		var start: Vector3 = Vector3(-0.2, 0.42 - 0.05 * line * line, line)
		if way <= 0.0:
			node.position = start + Vector3.UP * absf(sin(_time * 4.0 + float(bird))) * 0.06
			node.rotation = Vector3(
				0.0, _toward(act, 0.4), sin(_time * 5.0 + float(bird) * 1.3) * 0.12
			)
			continue
		node.position = start + Vector3(2.9 * way, -1.15 * way * way, 0.0)
		node.rotation = Vector3(-1.4, _toward(act, 0.0), 0.0)
		node.visible = way < 1.0
		if _cue(act, bird, turn + 0.78):
			_splash(node, 0.7)
			sounded.emit(&"plop", 0.2)


## Each leaps from its leaf when the boat gets too close.
func _frogs(act: Act) -> void:
	for index: int in FROG_COUNT:
		var leaf: Node3D = act.parts[index * 2]
		var frog: Node3D = act.parts[index * 2 + 1]
		var home: Vector3 = Vector3(
			0.5 * float(index % 2) - 0.2, 0.05 + 0.02 * sin(_time * 1.7 + float(index)), 0.0
		)
		home.z = (float(index) - 1.5) * 1.15
		leaf.position = home
		leaf.rotation.y = float(index) * 1.9
		var start: float = 0.4 + 0.5 * float(index)
		var way: float = clampf((act.age - start) / 0.7, 0.0, 1.0)
		var puff: float = maxf(sin(_time * 3.2 + float(index) * 1.6), 0.0) * 0.16
		frog.visible = way < 1.0
		frog.scale = Vector3(1.0 + puff, 1.0 + puff * 0.4, 1.0 + puff) * 1.25
		frog.rotation = Vector3(0.9 * (0.5 - way) if way > 0.0 else 0.0, _toward(act, 0.5), 0.0)
		frog.position = home + Vector3(1.9 * way, 4.6 * way * (1.0 - way), 0.0)
		if _cue(act, index, start):
			sounded.emit(&"croak", 0.2)
		if _cue(act, FROG_COUNT + index, start + 0.68):
			_splash(frog, 0.6)
			sounded.emit(&"plop", 0.2)
