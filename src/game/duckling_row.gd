class_name DucklingRow
extends Node3D
## The lost ducklings of a leg: each one bobs and calls beside the lane until the boat comes
## close, then it paddles along in the arms of the wake, where the camera sees it, like geese on
## their way south. Reads the snapshot, knows no rules.

## The first pair swims this far behind the middle of the boat and beside its way, every pair after
## it so much farther back and out (m).
const BEHIND: float = 3.1
const BESIDE: float = 1.5
const APART: Vector2 = Vector2(0.75, 0.55)
const SIZE: float = 1.5
## Lost ones hop and call when the boat is this near (m).
const HEAR: float = 26.0
const CALL_SECONDS: float = 2.6
const SEEN: float = 70.0
const CATCH_UP: float = 5.0
## One that had enough paddles off to the bank for so long (s), so fast (m/s).
const FLEE_SECONDS: float = 3.0
const FLEE_SPEED: float = 3.4
## Water that far below it (m) is a waterfall and not a wave.
const STEP_DOWN: float = 0.9

static var _mesh: ArrayMesh

var _river: River
var _birds: Array[MeshInstance3D] = []
var _trail: PackedVector2Array = PackedVector2Array()
var _time: float = 0.0
var _call_in: float = 0.0
var _joined: int = 0
var _gone: int = 0
## How fast each one of the row falls (m/s).
var _sinking: PackedFloat32Array = PackedFloat32Array()
## Seconds each one still flees.
var _fleeing: PackedFloat32Array = PackedFloat32Array()


func build(river: River) -> void:
	for bird: MeshInstance3D in _birds:
		bird.queue_free()
	_birds.clear()
	_trail.clear()
	_river = river
	_joined = 0
	_gone = 0
	_fleeing.resize(river.ducklings.size())
	_fleeing.fill(0.0)
	_sinking.resize(river.ducklings.size())
	_sinking.fill(0.0)
	for spot: Vector2 in river.ducklings:
		var bird: MeshInstance3D = MeshInstance3D.new()
		bird.mesh = _duckling()
		bird.scale = Vector3.ONE * SIZE
		bird.position = RiverScenery.to_world(river, spot)
		bird.visible = false
		add_child(bird)
		_birds.append(bird)


func count() -> int:
	return _birds.size()


func update(snapshot: LegSnapshot, delta: float) -> void:
	if _river == null:
		return
	_time += delta
	_call_in -= delta
	_note_trail(snapshot.boat_position)
	var place: int = 0
	for index: int in _birds.size():
		var bird: MeshInstance3D = _birds[index]
		if snapshot.ducklings & (1 << index) != 0:
			bird.visible = true
			_follow(bird, place, delta)
			place += 1
		elif _joined & (1 << index) != 0 or _fleeing[index] > 0.0:
			if _fleeing[index] <= 0.0:
				_fleeing[index] = FLEE_SECONDS
			_flee(bird, index, delta)
		else:
			_wait(bird, index, snapshot)
	_joined = snapshot.ducklings


## The way the boat came, a point every so often, the newest last.
func _note_trail(boat: Vector2) -> void:
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(boat) > 0.3:
		_trail.append(boat)
	if _trail.size() > 90:
		_trail = _trail.slice(20)


func _behind(distance: float) -> Vector2:
	var left: float = distance
	for index: int in range(_trail.size() - 1, 0, -1):
		var step: float = _trail[index].distance_to(_trail[index - 1])
		if step >= left:
			return _trail[index].lerp(_trail[index - 1], left / maxf(step, 0.001))
		left -= step
	var last: Vector2 = _trail[0] if not _trail.is_empty() else Vector2.ZERO
	return last - Vector2(0.0, left)


func _follow(bird: MeshInstance3D, place: int, delta: float) -> void:
	var pair: float = floorf(float(place) * 0.5)
	var side: float = 1.0 if place % 2 == 0 else -1.0
	var goal: Vector2 = _behind(BEHIND + APART.y * pair)
	goal.x += side * (BESIDE + APART.x * pair) + sin(_time * 1.9 + float(place)) * 0.16
	var now: Vector2 = Vector2(bird.position.x, -bird.position.z)
	var next: Vector2 = now.lerp(goal, 1.0 - exp(-2.6 * delta))
	next = now + (next - now).limit_length(maxf(CATCH_UP * 2.0 * delta, 0.0))
	var way: Vector2 = next - now
	var level: Vector3 = RiverScenery.to_world(_river, next, WaterShape.height(_river, next))
	level.y += absf(sin(_time * 9.0 + float(place))) * 0.05
	if bird.position.y - level.y > STEP_DOWN:
		_dive(bird, place, level, delta)
		return
	_sinking[place] = 0.0
	bird.position = level
	if way.length() > 0.004:
		var yaw: float = atan2(-way.x, way.y)
		bird.rotation.y = lerp_angle(bird.rotation.y, yaw, minf(delta * 8.0, 1.0))
	bird.rotation.z = sin(_time * 12.0 + float(place) * 1.4) * 0.13
	bird.rotation.x = 0.0


## After the boat, over the edge of a waterfall: head over tail, no wings to speak of.
func _dive(bird: MeshInstance3D, place: int, level: Vector3, delta: float) -> void:
	_sinking[place] += 9.0 * delta
	bird.position = Vector3(
		level.x, maxf(bird.position.y - _sinking[place] * delta, level.y), level.z
	)
	bird.rotation.x -= delta * 7.0
	bird.rotation.z = sin(_time * 30.0 + float(place)) * 0.4


## Straight to the nearer bank with a wake of its own, then it is home.
func _flee(bird: MeshInstance3D, index: int, delta: float) -> void:
	_fleeing[index] = maxf(_fleeing[index] - delta, 0.0)
	var now: Vector2 = Vector2(bird.position.x, -bird.position.z)
	var side: float = signf(now.x - _river.center_at(now.y) + 0.01)
	var next: Vector2 = now + Vector2(side * FLEE_SPEED * delta, 0.0)
	bird.position = RiverScenery.to_world(_river, next, WaterShape.height(_river, next))
	bird.rotation = Vector3(0.0, -side * PI * 0.5, sin(_time * 22.0) * 0.22)
	bird.position.y += absf(sin(_time * 16.0)) * 0.12
	if _fleeing[index] <= 0.0:
		bird.visible = false
		_gone |= 1 << index


func _wait(bird: MeshInstance3D, index: int, snapshot: LegSnapshot) -> void:
	var spot: Vector2 = _river.ducklings[index]
	var ahead: float = spot.y - snapshot.boat_position.y
	bird.visible = ahead < SEEN and ahead > -16.0 and _gone & (1 << index) == 0
	if not bird.visible:
		return
	var excited: bool = absf(ahead) < HEAR and snapshot.phase == LegSim.Phase.RIVER
	bird.position = RiverScenery.to_world(_river, spot, WaterShape.height(_river, spot))
	var hop: float = absf(sin(_time * 7.0)) * 0.34 if excited else 0.0
	bird.position.y += hop
	var to_boat: Vector2 = snapshot.boat_position - spot
	bird.rotation.y = atan2(-to_boat.x, to_boat.y) if excited else _time * 0.8 + float(index)
	bird.rotation.z = sin(_time * 14.0) * 0.2 if excited else 0.0
	if excited and ahead > 0.0 and _call_in <= 0.0:
		_call_in = CALL_SECONDS
		Audio.play_sfx(&"peep", 0.12)


static func _duckling() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var tool: SurfaceTool = MeshKit.begin()
	var yellow: Color = MeshKit.glossy(Color("ffd83a"), 0.3)
	var orange: Color = Color("f58a1f")
	MeshKit.blob(tool, Vector3(0.0, 0.13, 0.04), Vector3(0.21, 0.18, 0.28), yellow, Basis(), 12, 8)
	MeshKit.blob(
		tool,
		Vector3(0.0, 0.24, 0.3),
		Vector3(0.08, 0.08, 0.1),
		yellow.darkened(0.08),
		Basis(),
		8,
		5
	)
	MeshKit.blob(tool, Vector3(0.0, 0.42, -0.14), Vector3(0.18, 0.17, 0.17), yellow, Basis(), 12, 8)
	MeshKit.blob(tool, Vector3(0.0, 0.39, -0.32), Vector3(0.08, 0.035, 0.1), orange, Basis(), 8, 5)
	MeshKit.blob(tool, Vector3(0.0, 0.6, -0.12), Vector3(0.03, 0.09, 0.03), yellow, Basis(), 6, 4)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(
			tool,
			Vector3(side * 0.08, 0.47, -0.28),
			Vector3(0.035, 0.045, 0.025),
			Color("2a2226"),
			Basis(),
			7,
			5
		)
		MeshKit.blob(
			tool,
			Vector3(side * 0.2, 0.16, 0.06),
			Vector3(0.05, 0.1, 0.17),
			yellow.darkened(0.1),
			Basis(),
			8,
			5
		)
	_mesh = MeshKit.commit(tool)
	return _mesh
