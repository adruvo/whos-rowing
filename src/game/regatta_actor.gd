class_name RegattaActor
extends HaddockActor
## The brothers with a number on their backs (TroubleRegatta). They row for the line, throw the hook
## when the crew comes near, and see stars when somebody rams them.

const POLE_HIGH: float = 2.5

var _flag: Node3D
var _was_dazed: bool = false


func _build() -> void:
	super()
	# By its bare name: "RegattaActor.race_flag" in a class that extends another actor kept every
	# script of the game in memory at the end (214 resources, Godot 4.7.2).
	_flag = MeshKit.kept(["regatta flag"], race_flag)
	_tub.add_child(_flag)
	_flag.position = Vector3(0.62, 0.3, 0.75)


func hear(beat: Trouble.Beat, who: int, by: int, at: Vector2) -> void:
	super(beat, who, by, at)
	if beat == Trouble.Beat.HERE:
		sounded.emit(&"haddock_horn", 0.0)
	elif beat == Trouble.Beat.HIT:
		sounded.emit(&"haddock_howl", 0.08)


func _play(delta: float) -> void:
	_tub.position = on_water(now.place)
	var is_dazed: bool = now.count > 0
	if is_dazed != _was_dazed and is_dazed:
		_finn.kick(0.8)
		_cod.kick(0.8)
		splashed.emit(_tub.position, 1.4)
		chipped.emit(_tub.position + Vector3.UP * 0.5, 0.7)
		sounded.emit(&"thunk_big", 0.05)
	_was_dazed = is_dazed
	if is_dazed:
		_see_stars(delta)
	else:
		_tub.rotation = Vector3(0.05 * sin(_time * 2.3), -now.way, 0.06 * sin(_time * 1.9))
		_race(delta)
	if now.phase == TroubleRecord.Phase.WON:
		outlasts = 5.0
	_flag.rotation.z = 0.12 * sin(_time * 2.7)
	_finn.animate(delta)
	_cod.animate(delta)
	for index: int in 2:
		_paddles[index].global_position = _cod.arms[index].tip.global_position


func _see_stars(delta: float) -> void:
	_drop_hook()
	_tub.rotation.y += 5.0 * delta
	_row(0.0)
	for one: Puppet in [_finn, _cod]:
		one.mood = FaceModel.Mood.DIZZY
		one.look_at_point(Vector3.INF)
		one.lean = Vector2(0.0, 0.25 * sin(_time * 6.0))
		one.hands[0] = Vector3(-0.6, 1.1 + 0.14 * sin(_time * 12.0), 0.0)
		one.hands[1] = Vector3(0.6, 1.1 - 0.14 * sin(_time * 12.0), 0.0)


func _race(delta: float) -> void:
	_row(11.0)
	_cod.mood = FaceModel.Mood.STRAIN
	_cod.look_at_point(stage.middle())
	_finn.lean = Vector2.ZERO
	var to: Vector3 = stage.middle() - _finn.global_position
	_finn.rotation.y = lerp_angle(_finn.rotation.y, atan2(-to.x, -to.z) - _tub.rotation.y, 0.12)
	_finn.look_at_point(stage.middle())
	if now.phase == TroubleRecord.Phase.BUSY:
		var bow: Vector3 = on_deck(PolePush.BOW + Vector2(0.0, 0.5), 0.35)
		var tug: float = 0.08 * sin(_time * 13.0)
		_finn.mood = FaceModel.Mood.HAPPY
		_finn.hands[0] = Vector3(-0.14, 0.78, -0.42 + tug)
		_finn.hands[1] = Vector3(0.14, 0.82, -0.26 + tug)
		_carry_hook(bow)
		if fmod(_time, 1.1) < delta:
			sounded.emit(&"creak_b", 0.15)
		return
	var ahead: float = now.place.y - stage.picture.boat_position.y
	_finn.mood = FaceModel.Mood.CHEER if ahead > 0.0 else FaceModel.Mood.ANGRY
	var wag: float = sin(_time * 14.0)
	_finn.hands[0] = Vector3(-0.6, 1.3 + 0.1 * wag, 0.0)
	_finn.hands[1] = Vector3(0.24, 0.95, -0.3)
	_carry_hook(_finn.to_global(Vector3(0.3, 2.1, 0.5)))


## Checks on a pole.
static func race_flag(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3.ZERO, 0.045, 0.035, POLE_HIGH, 8, Color("7a5233"))
	for part: int in 20:
		var column: int = part % 5
		var line: int = part / 5
		var ink: Color = Color("fff7e6") if (column + line) % 2 == 0 else Color("22303a")
		MeshKit.box(
			tool,
			Vector3(0.13 + 0.2 * float(column), POLE_HIGH - 0.12 - 0.18 * float(line), 0.0),
			Vector3(0.2, 0.18, 0.03),
			ink
		)
