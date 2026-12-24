class_name NetActor
extends TroubleActor
## The Haddocks' net (TroubleNet) with a gate in it, and Gill, the smallest of them, who guards it
## from a swimming ring with a bag of popcorn. The better the show, the nearer he comes. When it
## takes too long he helps himself.

const FLOAT_STEP: float = 1.05
const COLORS: PackedColorArray = [Color("e5383f"), Color("ff8a2b")]
## Where Gill waits: so far from the gate on the closed side, and behind the net, so
## that he looks at the boat and at us.
const FROM_GATE: float = 2.6
const BEHIND: float = 1.2

var _gill: Puppet
var _ring: Node3D
var _corn: Node3D
var _bulk: Array[MultiMeshInstance3D] = []
var _field: MultiMeshInstance3D
var _line: PackedFloat32Array = PackedFloat32Array()
var _posts: Array[Node3D] = []
var _loot: CrateModel
var _held: float = 0.0
var _was_caught: bool = false
var _hung_at: Vector3 = Vector3.ZERO
var _from: Vector3 = Vector3.ZERO
var _center: float = 0.0
var _y: float = 0.0
var _gap: float = 0.0


func spot() -> Vector3:
	return _ring.global_position + Vector3.UP * 0.9


func _build() -> void:
	_y = now.place.y
	_center = stage.river.center_at(_y)
	_gap = _center + now.way
	var half: float = stage.river.half_width_at(_y) - 0.2
	var count: int = floori(half * 2.0 / FLOAT_STEP)
	for index: int in count + 1:
		var x: float = _center - half + 2.0 * half * float(index) / float(count)
		if absf(x - _gap) > TroubleNet.GAP:
			_line.append(x)
	for color: int in COLORS.size():
		var ball: MeshInstance3D = MeshKit.kept(
			["net float", color], HaddockKit.float_of.bind(COLORS[color])
		)
		_bulk.append(_many(ball.mesh, (_line.size() + 1 - color) / 2))
		ball.free()
	var net: MeshInstance3D = MeshKit.kept(["net field"], HaddockKit.mesh_of_net)
	_field = _many(net.mesh, _line.size())
	net.free()
	for side: float in [-1.0, 1.0]:
		var post: Node3D = MeshKit.kept(["net gate", side], HaddockKit.gate.bind(side))
		add_child(post)
		post.position = RiverScenery.to_world(
			stage.river, Vector2(_gap + side * TroubleNet.GAP, _y), 0.0
		)
		post.scale = Vector3.ONE * 1.35
		_posts.append(post)
	_ring = Node3D.new()
	add_child(_ring)
	_ring.scale = Vector3.ONE * 1.3
	_ring.add_child(MeshKit.kept(["gill ring"], HaddockKit.ring))
	_gill = HaddockKit.brother(2)
	_gill.position.y = -0.42
	_gill.scale = Vector3.ONE * 0.95
	_ring.add_child(_gill)
	_corn = _gill.wear(_gill.arms[0].tip, "popcorn", HaddockKit.popcorn)
	_ring.position = _home()


func _many(shape: Mesh, count: int) -> MultiMeshInstance3D:
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = shape
	node.multimesh.instance_count = count
	add_child(node)
	return node


func _home() -> Vector3:
	var side: float = -signf(now.way) if now.way != 0.0 else 1.0
	return on_water(Vector2(_gap + side * (TroubleNet.GAP + FROM_GATE), _y + BEHIND))


func hear(beat: Trouble.Beat, _who: int, _by: int, _at: Vector2) -> void:
	if beat == Trouble.Beat.SLIP:
		_gill.kick(0.5)
		sounded.emit(&"gill_giggle", 0.08)
	elif beat == Trouble.Beat.HERE:
		sounded.emit(&"net_twang", 0.05)
		sounded.emit(&"gill_giggle", 0.05)


func _play(delta: float) -> void:
	var is_hung: bool = now.phase == TroubleRecord.Phase.HERE
	_was_caught = _was_caught or is_hung
	_held = move_toward(_held, 1.0 if is_hung else 0.0, delta * (5.0 if is_hung else 2.2))
	if is_hung:
		_hung_at = stage.boat_root.to_global(Vector3(0.0, 0.45, -BoatSpec.HALF_LENGTH - 0.25))
	_hang_net()
	match now.phase:
		TroubleRecord.Phase.COMING:
			_guard()
		TroubleRecord.Phase.HERE:
			_enjoy(delta)
		TroubleRecord.Phase.BEATEN:
			_sulk()
		_:
			_help_himself(delta)
	_gill.animate(delta)
	_ring.rotation.z = 0.07 * sin(_time * 2.1)


## The floats and what hangs between them, dragged along by the bow that is in it.
func _hang_net() -> void:
	var tight: float = (
		lerpf(0.55, 1.0, now.progress) if now.phase == TroubleRecord.Phase.HERE else 1.0
	)
	var sinks: float = (
		1.6 if now.phase in [TroubleRecord.Phase.PLEASED, TroubleRecord.Phase.WON] else 0.0
	)
	sinks *= minf(age * 1.5, 1.0)
	var places: PackedVector3Array = PackedVector3Array()
	for index: int in _line.size():
		var at: Vector3 = on_water(Vector2(_line[index], _y), 0.06 - sinks)
		at.y += 0.05 * sin(_time * 2.2 + float(index) * 0.9)
		if _held > 0.0:
			var away: float = (at.x - _hung_at.x) / 2.6
			var pull: float = exp(-away * away) * _held * tight
			at = at.lerp(_hung_at + Vector3(away * 1.3, 0.0, 0.0), pull)
			at.y += 0.05 * sin(_time * 26.0 + float(index)) * pull * now.progress
		places.append(at)
	for index: int in places.size():
		var turn: Basis = Basis.from_euler(Vector3(0.2 * sin(_time * 1.7 + float(index)), 0.0, 0.1))
		_bulk[index % 2].multimesh.set_instance_transform(
			index / 2, Transform3D(turn, places[index])
		)
		var next: int = index + 1
		var has_next: bool = next < places.size() and _line[next] - _line[index] < FLOAT_STEP * 1.6
		var field: Transform3D = Transform3D(Basis().scaled(Vector3.ONE * 0.001), places[index])
		if has_next:
			var way: Vector3 = places[next] - places[index]
			var along: Vector3 = way.normalized()
			var out: Vector3 = along.cross(Vector3.UP).normalized()
			var up: Vector3 = out.cross(along)
			field = Transform3D(
				Basis(along * way.length(), up, out), places[index].lerp(places[next], 0.5)
			)
		_field.multimesh.set_instance_transform(index, field)
	for index: int in _posts.size():
		_posts[index].rotation = Vector3(0.05 * sin(_time * 1.9 + float(index)), 0.0, 0.0)


func _sit_at(at: Vector3) -> void:
	_ring.position = at
	var way: Vector3 = stage.boat_root.global_position - at
	_ring.rotation.y = lerp_angle(_ring.rotation.y, atan2(-way.x, -way.z), 0.1)


func _munch(speed: float) -> void:
	var up: float = 0.5 + 0.5 * sin(_time * speed)
	_gill.hands[0] = Vector3(-0.2, 0.42, -0.4)
	_gill.hands[1] = Vector3(-0.1, 0.55, -0.44).lerp(Vector3(0.06, 0.7, -0.4), up)


func _guard() -> void:
	_sit_at(_home())
	_gill.mood = FaceModel.Mood.SLEEPY if is_asleep else FaceModel.Mood.HAPPY
	_gill.look_at_point(stage.middle())
	_munch(3.0)
	if not is_waiting and cue(&"see", 0.3):
		sounded.emit(&"haddock_horn", 0.2)


## They hang! He has to see this from near by.
func _enjoy(delta: float) -> void:
	var side: float = signf(_home().x - _hung_at.x)
	var beside: Vector3 = _hung_at + Vector3(side * 2.2, 0.0, -1.1)
	var near: Vector3 = _home().lerp(beside, float(now.count) / 15.0)
	near.y = on_water(Vector2(near.x, -near.z)).y
	_sit_at(_ring.position.lerp(near, minf(delta * 2.0, 1.0)))
	_gill.mood = FaceModel.Mood.CHEER
	_gill.look_at_point(_hung_at + Vector3.UP * 0.7)
	_munch(9.0)
	if fmod(age, 4.3) < delta and age > 1.0:
		sounded.emit(&"gill_giggle", 0.12)


## Out already? The popcorn was not even finished. It goes over his head.
func _sulk() -> void:
	outlasts = 5.0
	if cue(&"free", 0.0):
		_gill.kick(0.6)
		_from = _corn.global_position
		sounded.emit(&"gill_aww" if _was_caught else &"gill_huh", 0.05)
	_sit_at(on_water(Vector2(_ring.position.x, -_ring.position.z)))
	_gill.look_at_point(stage.middle())
	_gill.mood = FaceModel.Mood.OOPS if age < 1.2 else FaceModel.Mood.ANGRY
	_gill.hands[0] = Vector3(-0.42, 0.45, 0.0)
	_gill.hands[1] = Vector3(0.42, 0.45, 0.0)
	if not _was_caught:
		return
	if age < 1.1:
		if _corn.get_parent() != self:
			_corn.reparent(self)
		_corn.global_position = flight(_from, Vector3(0.6, 5.5, 0.8), age)
		_corn.rotation = Vector3(age * 8.0, 0.0, age * 5.0)
	elif cue(&"plop", 1.1):
		_corn.visible = false
		splashed.emit(on_water(Vector2(_corn.position.x, -_corn.position.z)), 0.5)


## A crate for the show, and a hat that is lifted. The net sinks out of the way.
func _help_himself(delta: float) -> void:
	outlasts = 6.0
	if cue(&"take", 0.0):
		_loot = make_crate(now.goods)
		sounded.emit(&"gill_thanks", 0.05)
		if _loot != null:
			_loot.position = stage.middle()
			_loot.scale = Vector3.ONE * 0.85
	if cue(&"off", 1.6):
		_from = _ring.position
	var at: Vector3 = _ring.position
	if age > 1.6:
		at = at.lerp(_home(), minf(delta * 0.7, 1.0))
	_sit_at(on_water(Vector2(at.x, -at.z)))
	if _loot != null:
		var lap: Vector3 = _gill.to_global(Vector3(0.0, 0.45, -0.62))
		_loot.position = _loot.position.lerp(lap, minf(delta * 6.0, 1.0))
		_loot.rotation.y = _ring.rotation.y
	_gill.mood = FaceModel.Mood.CHEER
	_gill.look_at_point(stage.middle())
	_corn.visible = false
	_gill.hands[0] = Vector3(-0.4, 0.66, -0.5)
	var bow: float = sin(clampf((age - 0.5) / 1.2, 0.0, 1.0) * PI)
	_gill.lean = Vector2(0.4 * bow, 0.0)
	_gill.hands[1] = Vector3(0.36, 1.05 + 0.2 * bow, -0.1)
