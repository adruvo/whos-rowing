class_name GullGuest
extends Node3D
## A gull that drops in on a quiet stretch: it lands on somebody's head, looks around as if it
## owned the boat, and flaps off at the next knock. Everybody sees their own, it means nothing.

enum State { AWAY, COMING, SITTING, LEAVING }

const FIRST_WAIT: float = 24.0
const WAIT: float = 46.0
const FLY_IN: float = 1.7
const FLY_OUT: float = 1.5
const STAY: float = 11.0

var state: State = State.AWAY

var _body: MeshInstance3D
var _wings: Array[MeshInstance3D] = []
var _host: CharacterModel
var _left: float = FIRST_WAIT
var _time: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _turn: int = 0


func _ready() -> void:
	_body = MeshKit.instance(_gull())
	_body.scale = Vector3.ONE * 1.15
	add_child(_body)
	for side: float in [-1.0, 1.0]:
		var wing: MeshInstance3D = MeshKit.instance(_wing(side), false)
		wing.position = Vector3(side * 0.09, 0.3, 0.02)
		_body.add_child(wing)
		_wings.append(wing)
	visible = false


## A new leg: gone without a word.
func reset() -> void:
	state = State.AWAY
	_left = FIRST_WAIT
	visible = false


## A knock, a splash, a shout: off it goes.
func startle() -> void:
	if state == State.COMING or state == State.SITTING:
		state = State.LEAVING
		_left = FLY_OUT
		_from = _body.global_position
		Audio.play_sfx(&"gull", 0.1)


## calm: nothing is going on. crew: whoever sits in the boat.
func update(crew: Array[CharacterModel], calm: bool, delta: float) -> void:
	_time += delta
	_left -= delta
	match state:
		State.AWAY:
			if _left <= 0.0 and calm and not crew.is_empty():
				_host = crew[_turn % crew.size()]
				_turn += 1
				state = State.COMING
				_left = FLY_IN
				visible = true
		State.COMING:
			_fly(1.0 - _left / FLY_IN)
			if _left <= 0.0:
				state = State.SITTING
				_left = STAY
				Audio.play_sfx(&"gull", 0.1)
				if _has_host():
					_host.squash(0.3)
		State.SITTING:
			_sit(crew)
			if _left <= 0.0 or not _has_host():
				startle()
		State.LEAVING:
			_fly(_left / FLY_OUT)
			if _left <= 0.0:
				state = State.AWAY
				_left = WAIT
				visible = false


func _has_host() -> bool:
	return is_instance_valid(_host) and _host.is_inside_tree() and _host.visible


## near: 0 far up in the sky ahead, 1 on the head.
func _fly(near: float) -> void:
	var perch: Vector3 = _host.crown() if _has_host() else _from
	var part: float = smoothstep(0.0, 1.0, near)
	var sky: Vector3 = perch + Vector3(9.0 if _turn % 2 == 0 else -9.0, 6.5, -11.0)
	var at: Vector3 = sky.lerp(perch, part)
	var way: Vector3 = (perch - sky) if state == State.COMING else (sky - perch)
	_body.global_position = at
	_body.global_rotation = Vector3(0.25 * (1.0 - part), atan2(-way.x, -way.z), 0.0)
	var beat: float = sin(_time * 21.0) * 0.8
	_wings[0].rotation.z = -beat
	_wings[1].rotation.z = beat


func _sit(crew: Array[CharacterModel]) -> void:
	if not _has_host():
		return
	_body.global_position = _host.crown() + Vector3(0.0, absf(sin(_time * 2.0)) * 0.03, 0.0)
	# Looks this way and that, in jerks.
	var look: float = roundf(sin(_time * 1.3) * 2.0) * 0.7
	_body.rotation = Vector3(0.0, lerp_angle(_body.rotation.y, PI + look, 0.25), 0.0)
	_wings[0].rotation.z = 1.25
	_wings[1].rotation.z = -1.25
	for model: CharacterModel in crew:
		if model != _host:
			model.gaze(_body.global_position, 0.3)


static func _gull() -> SurfaceTool:
	var tool: SurfaceTool = MeshKit.begin()
	var white: Color = Color("fafaf6")
	var yellow: Color = Color("f7b52a")
	MeshKit.blob(tool, Vector3(0.0, 0.26, 0.03), Vector3(0.15, 0.14, 0.27), white, Basis(), 12, 8)
	MeshKit.blob(tool, Vector3(0.0, 0.28, 0.33), Vector3(0.07, 0.03, 0.14), Color("7e8893"))
	MeshKit.blob(tool, Vector3(0.0, 0.48, -0.16), Vector3(0.115, 0.12, 0.12), white, Basis(), 11, 8)
	MeshKit.blob(
		tool, Vector3(0.0, 0.46, -0.33), Vector3(0.035, 0.035, 0.11), yellow, Basis(), 8, 5
	)
	for side: float in [-1.0, 1.0]:
		MeshKit.blob(tool, Vector3(side * 0.07, 0.52, -0.24), Vector3.ONE * 0.03, Color("2a2226"))
		MeshKit.prism(tool, Vector3(side * 0.06, 0.0, 0.02), 0.018, 0.018, 0.16, 5, yellow)
		MeshKit.box(tool, Vector3(side * 0.06, 0.01, -0.03), Vector3(0.09, 0.02, 0.13), yellow)
	return tool


static func _wing(side: float) -> SurfaceTool:
	var tool: SurfaceTool = MeshKit.begin()
	var gray: Color = Color("aab3bd")
	MeshKit.blob(
		tool, Vector3(side * 0.24, 0.0, 0.03), Vector3(0.26, 0.025, 0.13), gray, Basis(), 9, 5
	)
	MeshKit.blob(
		tool,
		Vector3(side * 0.5, 0.0, 0.08),
		Vector3(0.18, 0.02, 0.08),
		Color("39404a"),
		Basis(),
		8,
		5
	)
	return tool
