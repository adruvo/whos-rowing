class_name DeedView
extends Node3D
## Draws what waits for the whole crew (Deeds): a jam that shakes with every stroke in sync and
## flies apart. Only reads the picture; the rules are in DeedSim.

## Something fell into the water: where, and how big the splash is.
signal splashed(at: Vector2, size: float)

const SIGHT: float = 110.0
const BEHIND: float = 26.0
const PIECE: float = 3.5
const BREAK_SECONDS: float = 1.8

var _river: River
var _look: int = 0
var _roots: Array[Node3D] = []
## Per place: the pieces of the jam.
var _parts: Array[Array] = []
## Seconds since it broke, negative before.
var _ages: PackedFloat32Array = PackedFloat32Array()
var _shake: float = 0.0
var _bits: int = 0
var _time: float = 0.0


func build(river: River) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_river = river
	_look = river.river_index
	_roots.clear()
	_parts.clear()
	_ages.clear()
	_bits = 0
	_shake = 0.0
	for deed: Vector3 in river.deeds:
		var root: Node3D = Node3D.new()
		add_child(root)
		root.position = RiverScenery.to_world(river, Vector2(deed.y, deed.z), 0.0)
		_roots.append(root)
		_ages.append(-1.0)
		var parts: Array = []
		if Deeds.kind_of(deed) == Deeds.Kind.JAM:
			parts = _build_jam(root, river.half_width_at(deed.z))
		_parts.append(parts)


func update(snapshot: LegSnapshot, delta: float) -> void:
	if _river == null:
		return
	_time += delta
	_shake = move_toward(_shake, 0.0, delta * 2.4)
	if DeedSim.progress_of(snapshot.deeds) > DeedSim.progress_of(_bits):
		_shake = 1.0
	_bits = snapshot.deeds
	for index: int in _roots.size():
		var deed: Vector3 = _river.deeds[index]
		var ahead: float = deed.z - snapshot.boat_position.y
		_roots[index].visible = ahead > -BEHIND and ahead < SIGHT
		if not _roots[index].visible or _parts[index].is_empty():
			continue
		_ages[index] = _aged(index, DeedSim.is_over(_bits, index), delta)
		_pose_jam(index, deed)


## The bow is over the edge: how the boat lies there (rad), more with everybody at the bow.
static func teeter(snapshot: LegSnapshot, time: float) -> float:
	var aboard: int = 0
	var ahead: int = 0
	for slot: int in snapshot.player_state.size():
		var state: int = snapshot.player_state[slot]
		if state == CrewMember.State.SEATED or state == CrewMember.State.STANDING:
			aboard += 1
			ahead += 1 if snapshot.player_position[slot].y > DeedSim.BOW_LINE else 0
	var weight: float = float(ahead) / float(maxi(aboard, 1))
	var sway: float = 0.0 if Juice.reduced_motion else sin(time * 2.3) * 0.07 * (1.0 - weight)
	return lerpf(0.1, -0.3, weight) + sway


func _aged(index: int, over: bool, delta: float) -> float:
	if not over:
		return -1.0
	if _ages[index] < 0.0:
		var deed: Vector3 = _river.deeds[index]
		for side: float in [-3.0, 0.0, 3.0]:
			splashed.emit(Vector2(deed.y + side, deed.z), 1.5)
		return 0.0
	return _ages[index] + delta


func _build_jam(root: Node3D, half: float) -> Array:
	var parts: Array = []
	var count: int = ceili(half * 2.0 / PIECE) + 1
	for row: int in 2:
		for index: int in count:
			var node: MeshInstance3D = DeedFigures.piece(_look, index + row)
			var x: float = (float(index) - float(count - 1) * 0.5) * PIECE
			x += PIECE * 0.5 * float(row)
			var home: Vector3 = Vector3(x, 0.12 + 0.45 * float(row), -0.75 * float(row))
			node.set_meta(&"home", home)
			node.set_meta(&"turn", (RiverScenery.hash_of(index * 7 + row * 31) - 0.5) * 0.5)
			root.add_child(node)
			parts.append(node)
	if _look != 5:
		var lord: MeshInstance3D = DeedFigures.beaver()
		lord.set_meta(&"home", Vector3(2.2, 0.95, -0.6))
		lord.set_meta(&"turn", -0.4)
		root.add_child(lord)
		parts.append(lord)
	return parts


func _pose_jam(index: int, deed: Vector3) -> void:
	var age: float = _ages[index]
	var part: float = clampf(age / BREAK_SECONDS, 0.0, 1.0)
	var calm: bool = Juice.reduced_motion
	var is_next: bool = DeedSim.next_of(_river, _bits, deed.z) == index
	var give: float = 0.32 * float(DeedSim.progress_of(_bits)) if is_next else 0.0
	for number: int in _parts[index].size():
		var node: Node3D = _parts[index][number]
		var home: Vector3 = node.get_meta(&"home")
		var turn: float = node.get_meta(&"turn")
		var side: float = signf(home.x) if absf(home.x) > 0.3 else 1.0
		var at: Vector3 = home
		at.y += 0.0 if calm else sin(_time * 1.3 + float(number)) * 0.05
		if age < 0.0:
			var near: float = maxf(1.0 - absf(home.x) / 5.0, 0.0)
			at.x += side * give * near
			at.y += absf(sin(_shake * 9.0 + float(number))) * _shake * 0.5 * (0.0 if calm else 1.0)
		else:
			at.x += side * (3.0 + 5.0 * part) * part
			at.z -= 4.0 * part
			at.y += sin(part * PI) * (1.6 + 0.5 * float(number % 3)) - 2.4 * part * part
			turn += side * part * 2.2
		node.position = at
		node.rotation = Vector3(0.0, turn, 0.05 * side + part * side)
		node.visible = age < BREAK_SECONDS
