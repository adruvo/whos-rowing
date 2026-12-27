class_name LunchActor
extends KrakenActor
## Auntie at table (TroubleLunch), as big as the mouth of the river. One arm lies across it from
## bank to bank, the other one points at the crate she wants.

const BIG: float = 2.1
const BEHIND: float = 6.2
const ACROSS: int = 16

var _bar: Array[Node3D] = []
var _finger: Vector3 = Vector3.ZERO
var _chew: float = 0.0
var _rage: float = 0.0
var _eaten: CrateModel
var _fly: float = 1.0


func _build() -> void:
	super()
	for index: int in ACROSS:
		var piece: Node3D = MeshKit.kept(["auntie arm"], KrakenKit.piece)
		add_child(piece)
		_bar.append(piece)
	_root.scale = Vector3.ONE * BIG
	for piece: Node3D in _tea_arm:
		piece.visible = false
	_cup.visible = false
	_pick.visible = false
	_napkin.visible = true


func dress() -> void:
	_pick.visible = false


func hear(beat: Trouble.Beat, _who: int, _by: int, _at: Vector2) -> void:
	match beat:
		Trouble.Beat.HERE:
			sounded.emit(&"auntie_hum", 0.03)
		Trouble.Beat.HIT:
			_chew = 1.3
			sounded.emit(&"auntie_munch", 0.05)
		Trouble.Beat.SLIP:
			sounded.emit(&"auntie_burp", 0.05)
			splashed.emit(stage.middle() + Vector3.DOWN, 1.0)
		Trouble.Beat.HURT:
			_rage = 1.2
			sounded.emit(&"oar_snap", 0.03)
			splashed.emit(stage.middle() + Vector3.DOWN, 2.0)


func _play(delta: float) -> void:
	_chew = maxf(_chew - delta, 0.0)
	_rage = maxf(_rage - delta, 0.0)
	var is_over: bool = now.is_over()
	_up = lerpf(_up, 0.0 if is_over and age > 2.2 else 1.0, minf(delta * 2.6, 1.0))
	var bob: float = 0.0 if Juice.reduced_motion else 0.1 * sin(_time * 1.6)
	var base: Vector3 = on_water(now.place + Vector2(0.0, BEHIND))
	_root.position = base + Vector3.UP * (lerpf(LOW * BIG, 0.2, _up) + bob)
	var to: Vector3 = stage.middle() - _root.position
	_root.rotation = Vector3(0.1, atan2(-to.x, -to.z), 0.05 * sin(_time * 30.0) * _rage)
	_stare(delta)
	_lie_across(is_over)
	_point(delta)


## Her eye goes from the crate she wants to whoever is slow about it.
func _stare(delta: float) -> void:
	var target: Vector3 = stage.middle()
	if (
		now.goods >= 0
		and now.goods < stage.picture.crate_position.size()
		and fmod(_time, 2.6) < 1.7
	):
		target = on_deck(stage.picture.crate_position[now.goods], 0.5)
	_blink -= delta
	if _blink < -0.16:
		_blink = 1.8 + fmod(_time * 3.7, 2.2)
	var goal: float = lerpf(0.4, 0.02, now.progress)
	if _chew > 0.0 or now.phase == TroubleRecord.Phase.PLEASED:
		goal = 0.62
	_lid = lerpf(_lid, goal, minf(delta * 9.0, 1.0))
	var shut: float = _lid
	if _blink < 0.0:
		shut = maxf(shut, sin(clampf(-_blink / 0.16, 0.0, 1.0) * PI))
	_lids[0].rotation.x = lerpf(1.4, -0.35, shut)
	_lids[1].rotation.x = lerpf(-1.4, 0.0, minf(shut * 0.8, 0.8))
	var local: Vector3 = (_eye.global_transform.affine_inverse() * target).normalized()
	_gaze = _gaze.lerp(Vector2(local.x, local.y) * 0.3, minf(delta * 7.0, 1.0))
	var deep: float = 1.0 - pow(_gaze.length() / KrakenKit.EYE, 2.0)
	_iris.position = Vector3(_gaze.x, _gaze.y, -0.42 * sqrt(maxf(deep, 0.1)))
	_iris.rotation = Vector3(_gaze.y * 1.1, _gaze.x * 1.1, 0.0)
	_mouth.visible = _chew > 0.9 or _rage > 0.0
	_lips.visible = not _mouth.visible
	var chew: float = 0.2 * sin(_time * 14.0) if _chew > 0.0 else 0.0
	_lips.scale = Vector3(1.0 + chew, 1.0 - chew, 1.0)


## From bank to bank, a little bent down the river like a rope that gives.
func _lie_across(is_over: bool) -> void:
	var half: float = stage.river.half_width_at(now.place.y) + 1.0
	var sinks: float = clampf(age - 0.6, 0.0, 1.0) * 2.2 if is_over else 0.0
	var points: PackedVector3Array = PackedVector3Array()
	for index: int in ACROSS + 1:
		var part: float = float(index) / float(ACROSS) * 2.0 - 1.0
		var at: Vector2 = now.place + Vector2(part * half, 1.1 * (1.0 - part * part) + 0.6)
		points.append(on_water(at, 0.1 + 0.16 * sin(_time * 1.7 + part * 5.0) - sinks))
	KrakenActor._lay(_bar, points, 0.95, 0.5)


## The other arm hangs over the boat with its tip on the crate.
func _point(delta: float) -> void:
	var root: Vector3 = _root.to_global(Vector3(1.2, -0.4, -0.3))
	var goal: Vector3 = _root.to_global(Vector3(1.9, 1.6, -0.6))
	var has_wish: bool = now.phase == TroubleRecord.Phase.HERE and now.goods >= 0
	if has_wish and now.goods < stage.picture.crate_position.size():
		var at: Vector2 = stage.picture.crate_position[now.goods]
		var level: float = float(stage.picture.crate_level[now.goods]) * CrateModel.SIZE
		var tap: float = 0.18 * absf(sin(_time * (4.0 + 5.0 * now.progress)))
		goal = on_deck(at, CrateModel.SIZE + level + 0.2 + tap)
	if _finger == Vector3.ZERO:
		_finger = goal
	_finger = _finger.lerp(goal, minf(delta * 6.0, 1.0))
	var top: Vector3 = root.lerp(_finger, 0.55) + Vector3.UP * 3.6
	var points: PackedVector3Array = PackedVector3Array()
	for index: int in PIECES + 1:
		var part: float = float(index) / float(PIECES)
		points.append(root.lerp(top, part).lerp(top.lerp(_finger, part), part))
	KrakenActor._lay(_arm, points, 0.7, 0.18)
