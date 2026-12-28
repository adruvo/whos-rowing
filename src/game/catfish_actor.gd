class_name CatfishActor
extends TroubleActor
## Old Gustav (TroubleCatfish): a broad brown back before the bow, whiskers, a rope in his mouth.
## He looks at the crew and drags to the side he pulls to, hangs his whiskers when he is tired, and
## jumps when he is done.

const BACK: Color = Color("6b5a43")
const BELLY: Color = Color("d9c7a0")
const SPOTS: Color = Color("4c4030")
const LENGTH: float = 3.6
const JOINTS: int = 6
## Big enough to be seen past everybody's hat.
const SIZE: float = 1.75
const TELL: Color = Color("ffc23d")

var _fish: Node3D
var _parts: Array[Node3D] = []
var _whiskers: Array[Node3D] = []
var _rope: Node3D
var _arrow: Node3D
var _way: float = 0.0
var _gone_from: Vector3 = Vector3.ZERO


func spot() -> Vector3:
	return _fish.global_position + Vector3.UP * 0.8


func bodies() -> PackedVector3Array:
	return PackedVector3Array(
		[_fish.global_position + Vector3.UP * 0.4, _parts[2].global_position + Vector3.UP * 0.3]
	)


func _build() -> void:
	_fish = Node3D.new()
	_fish.scale = Vector3.ONE * SIZE
	add_child(_fish)
	_fish.add_child(MeshKit.kept(["catfish head"], CatfishActor.head))
	var parent: Node3D = _fish
	for joint: int in JOINTS:
		var part: Node3D = Node3D.new()
		part.add_child(MeshKit.kept(["catfish", joint], CatfishActor.trunk.bind(joint)))
		part.position.z = 0.5 if joint == 0 else LENGTH / float(JOINTS)
		parent.add_child(part)
		_parts.append(part)
		parent = part
	for side: float in [-1.0, 1.0]:
		for pair: int in 2:
			var one: Node3D = MeshKit.kept(["catfish whisker"], CatfishActor.whisker)
			one.position = Vector3(side * (0.42 - 0.12 * float(pair)), 0.1, -0.72)
			one.set_meta(&"side", side)
			_fish.add_child(one)
			_whiskers.append(one)
	_rope = MeshKit.kept(["catfish rope"], CatfishActor.rope)
	add_child(_rope)
	_arrow = MeshKit.kept(["catfish arrow"], CatfishActor.arrow, false)
	_arrow.scale = Vector3.ONE * 1.6
	add_child(_arrow)


func hear(beat: Trouble.Beat, _who: int, _by: int, _at: Vector2) -> void:
	match beat:
		Trouble.Beat.HURT:
			sounded.emit(&"splash_big", 0.05)
			splashed.emit(_fish.position, 1.6)
		Trouble.Beat.MOVES:
			sounded.emit(&"creak_b", 0.1)
			splashed.emit(_fish.position, 0.9)
		Trouble.Beat.BEATEN:
			sounded.emit(&"splash_big", 0.05)


func _play(delta: float) -> void:
	_way = move_toward(_way, now.way, delta * 3.2)
	var pulls: bool = now.phase == TroubleRecord.Phase.HERE
	_rope.visible = pulls
	_arrow.visible = pulls
	match now.phase:
		TroubleRecord.Phase.COMING:
			var far: float = maxf(4.0 - age * 1.1, 0.0)
			_swim(Vector2(sin(_time * 1.3) * 0.8, 5.8 + far), 0.35, 0.35, delta)
		TroubleRecord.Phase.BEATEN, TroubleRecord.Phase.PLEASED, TroubleRecord.Phase.WON:
			_leave()
		_:
			var tired: float = now.progress
			var tug: float = 0.12 * sin(_time * lerpf(17.0, 6.0, tired))
			_swim(
				Vector2(_way * TroubleCatfish.WIDE + tug, 5.2), 0.1, lerpf(0.75, 0.2, tired), delta
			)
			_pull()


## at: in boat axes. deep: how far the back is under the water.
func _swim(at: Vector2, deep: float, effort: float, delta: float) -> void:
	var place_now: Vector3 = stage.boat_root.to_global(Vector3(at.x, 0.0, -at.y))
	var water: Vector2 = now.world(stage.picture.boat_position, stage.picture.boat_heading)
	place_now.y = on_water(water).y - deep
	_fish.position = place_now
	_fish.rotation = Vector3(-0.12, stage.boat_root.rotation.y + PI - _way * 0.8, -0.2 * _way)
	_gone_from = place_now
	_bend(effort)
	if fmod(_time, 0.5) < delta and effort > 0.4:
		splashed.emit(_parts[-1].global_position, 0.5)


func _bend(effort: float) -> void:
	for joint: int in JOINTS:
		var wave: float = sin(_time * 8.0 - float(joint) * 0.9)
		_parts[joint].rotation.y = wave * effort * (0.12 + 0.06 * float(joint)) + _way * 0.1
	for index: int in _whiskers.size():
		var one: Node3D = _whiskers[index]
		var side: float = one.get_meta(&"side", 1.0)
		var hang: float = lerpf(0.15, -0.9, now.progress)
		var out: float = side * (0.9 + 0.35 * float(index % 2))
		one.rotation = Vector3(hang + 0.1 * sin(_time * 5.0 + float(index)), -out, 0.0)


func _pull() -> void:
	var mouth: Vector3 = _fish.to_global(Vector3(0.0, 0.12, -0.85))
	var cleat: Vector3 = on_deck(Vector2(0.0, BoatSpec.HALF_LENGTH - 0.15), 0.3)
	_rope.global_position = mouth
	var way: Vector3 = cleat - mouth
	if way.length() > 0.05:
		_rope.look_at(cleat, Vector3.UP)
		_rope.scale = Vector3(1.0, 1.0, way.length())
	# Over the oars that count, high enough to be seen over the crates.
	var side: float = -1.0 if now.way < 0.0 else 1.0
	var hop: float = 0.12 * absf(sin(_time * 5.0))
	_arrow.position = on_deck(Vector2(side * (1.9 + hop), 0.0), 1.3)
	_arrow.rotation.y = stage.boat_root.rotation.y + (0.0 if side > 0.0 else PI)


func _leave() -> void:
	outlasts = 2.0
	if now.phase == TroubleRecord.Phase.WON:
		_fish.position = _gone_from + Vector3.DOWN * age * 0.9
		_bend(0.9)
		return
	# A last jump, out of respect.
	var speed: Vector3 = Vector3(2.6 * now.side(), 7.0, 1.2)
	_fish.position = TroubleActor.flight(_gone_from, speed, minf(age, 1.3))
	_fish.rotation = Vector3(1.1 - age * 1.9, stage.boat_root.rotation.y - now.side() * 0.8, 0.0)
	_bend(0.8)
	if cue(&"plop", 0.98):
		splashed.emit(_fish.position, 2.0)


static func head(tool: SurfaceTool) -> void:
	var skin: Color = MeshKit.glossy(BACK, 0.65)
	MeshKit.blob(tool, Vector3.ZERO, Vector3(0.68, 0.4, 0.85), skin, Basis(), 24, 14)
	MeshKit.blob(
		tool, Vector3(0.0, -0.14, -0.05), Vector3(0.64, 0.3, 0.84), MeshKit.glossy(BELLY, 0.5)
	)
	# A mouth from one side to the other, and small eyes far apart.
	MeshKit.blob(
		tool, Vector3(0.0, 0.0, -0.72), Vector3(0.44, 0.09, 0.16), Color("a4574e"), Basis(), 16, 8
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.42, 0.3, -0.38),
			Vector3.ONE * 0.12,
			MeshKit.glossy(Color("f7efd2"), 0.7)
		)
		MeshKit.blob(
			tool, Vector3(side * 0.46, 0.36, -0.44), Vector3.ONE * 0.065, MeshKit.glossy(SPOTS, 0.9)
		)
	for mark: int in 7:
		var turn: float = 2.4 * float(mark)
		MeshKit.blob(
			tool,
			Vector3(0.34 * sin(turn), 0.355, 0.3 * cos(turn) + 0.1),
			Vector3(0.09, 0.03, 0.07),
			SPOTS,
			Basis(),
			8,
			5
		)


static func trunk(tool: SurfaceTool, joint: int) -> void:
	var part: float = float(joint) / float(JOINTS)
	var wide: float = lerpf(0.6, 0.12, part)
	var high: float = lerpf(0.4, 0.2, part)
	var long: float = LENGTH / float(JOINTS) * 0.85
	MeshKit.blob(
		tool,
		Vector3(0.0, 0.0, long * 0.4),
		Vector3(wide, high, long),
		MeshKit.glossy(BACK.lerp(SPOTS, part * 0.4), 0.65),
		Basis(),
		18,
		11
	)
	MeshKit.blob(
		tool,
		Vector3(0.0, -0.1, long * 0.4),
		Vector3(wide * 0.92, high * 0.8, long * 0.95),
		MeshKit.glossy(BELLY, 0.5)
	)
	if joint == 0:
		for side: float in [-1.0, 1.0]:
			MeshKit.blob(
				tool,
				Vector3(side * 0.72, -0.02, 0.2),
				Vector3(0.34, 0.04, 0.2),
				BACK.darkened(0.15),
				Basis(Vector3.UP, side * 0.5)
			)
		MeshKit.blob(tool, Vector3(0.0, 0.46, 0.3), Vector3(0.04, 0.2, 0.26), BACK.darkened(0.15))
	if joint == JOINTS - 1:
		MeshKit.blob(
			tool, Vector3(0.0, 0.02, long + 0.28), Vector3(0.04, 0.42, 0.34), BACK.darkened(0.15)
		)


static func whisker(tool: SurfaceTool) -> void:
	MeshKit.prism_along(
		tool,
		Vector3.ZERO,
		Basis(Vector3.RIGHT, -PI * 0.5),
		Vector2(0.045, 0.012),
		0.95,
		BACK.darkened(0.25)
	)


## One meter along -Z, the actor stretches it.
static func rope(tool: SurfaceTool) -> void:
	MeshKit.prism_along(
		tool,
		Vector3.ZERO,
		Basis(Vector3.RIGHT, -PI * 0.5),
		Vector2(0.045, 0.045),
		1.0,
		Color("e8cf9a")
	)


## Points along +X.
static func arrow(tool: SurfaceTool) -> void:
	var ink: Color = MeshKit.glossy(TELL, 0.3)
	MeshKit.box(tool, Vector3(0.2, 0.0, 0.0), Vector3(0.5, 0.12, 0.2), ink)
	var tip: Array[Vector3] = [
		Vector3(0.9, 0.0, 0.0), Vector3(0.42, 0.0, -0.32), Vector3(0.42, 0.0, 0.32)
	]
	for lift: float in [-0.06, 0.06]:
		var up: Vector3 = Vector3.UP * lift
		MeshKit.tri(tool, tip[0] + up, tip[1] + up, tip[2] + up, ink, Vector3.UP * lift)
	for edge: int in 3:
		var a: Vector3 = tip[edge]
		var b: Vector3 = tip[(edge + 1) % 3]
		var low: Vector3 = Vector3.DOWN * 0.06
		var out: Vector3 = (a + b) * 0.5 - Vector3(0.58, 0.0, 0.0)
		MeshKit.quad(tool, a - low, b - low, b + low, a + low, ink, out)
