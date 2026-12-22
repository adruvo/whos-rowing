extends "res://tools/wardrobe.gd"
## The crew up close on the stage of the wardrobe, for `tools\look.cmd WxH crew`: four rowers in
## a boat through one stroke, every mood of the face, walking, carrying, wet and cold.

const HATS: PackedStringArray = ["captain", "none", "chef", "none"]

var _boat: BoatModel
var _stroke: float = -1.0
var _state: CrewMember.State = CrewMember.State.STANDING
var _moves: bool = false
var _carries: bool = false
var _stunned: bool = false


func walk(wait: Callable, shot: Callable) -> void:
	_row_boat()
	for moment: int in 6:
		_stroke = float(moment) / 6.0
		await wait.call(0.5)
		await shot.call("stroke_%d" % moment)
	_line_up()
	for mood: int in FaceModel.Mood.size():
		for person: CharacterModel in _people:
			person.set_mood(mood as FaceModel.Mood)
		await wait.call(0.7)
		await shot.call("mood_%s" % str(FaceModel.Mood.keys()[mood]).to_lower())
	for person: CharacterModel in _people:
		person.set_mood(FaceModel.Mood.HAPPY)
	_moves = true
	await wait.call(0.5)
	await shot.call("walk")
	_carries = true
	await wait.call(0.5)
	await shot.call("carry")
	_carries = false
	_moves = false
	_stunned = true
	await wait.call(0.6)
	await shot.call("stunned")
	_stunned = false
	_state = CrewMember.State.SWIMMING
	await wait.call(0.6)
	_state = CrewMember.State.STANDING
	await wait.call(0.6)
	await shot.call("wet")
	camera.position = Vector3(0.0, 2.2, 6.4)
	camera.look_at(Vector3(0.0, 1.45, 0.0))
	await wait.call(0.3)
	await shot.call("backs")


func _row_boat() -> void:
	_clear()
	_boat = BoatModel.new()
	add_child(_boat)
	_boat.position.y = 0.4
	_boat.build(4, {}, 3)
	_boat.set_water(0.0, 0.0, Color.WHITE)
	_shown.append(_boat)
	for seat: int in 4:
		var person: CharacterModel = CharacterModel.new()
		_boat.add_child(person)
		person.build(seat, HATS[seat], seat == 3)
		var at: Vector2 = BoatSpec.seat_position(seat)
		person.position = Vector3(at.x, BoatModel.DECK_Y + 0.34, -at.y - BoatModel.SEAT_BACK)
		person.rotation.y = PI
		_people.append(person)
	camera.position = Vector3(-2.6, 4.2, 7.2)
	camera.look_at(Vector3(0.0, 0.95, -0.4))


## All four on the ground, two hats and two heads of hair.
func _line_up() -> void:
	_clear()
	_boat = null
	for index: int in 4:
		var person: CharacterModel = CharacterModel.new()
		add_child(person)
		person.build(index, HATS[index], false)
		person.position = Vector3((float(index) - 1.5) * 1.6, 0.0, 0.0)
		person.rotation.y = 0.3
		_people.append(person)
		_shown.append(person)
	camera.position = Vector3(0.0, 2.0, -6.0)
	camera.look_at(Vector3(0.0, 1.35, 0.0))


func _process(delta: float) -> void:
	if _boat == null:
		for person: CharacterModel in _people:
			person.pose(_state, 0.0, _moves, _carries, _stunned, delta)
		return
	var pulls: bool = _stroke < 0.6
	var phase: OarSim.Phase = OarSim.Phase.PULL if pulls else OarSim.Phase.RECOVER
	var progress: float = _stroke / 0.6 if pulls else (_stroke - 0.6) / 0.4
	for seat: int in _people.size():
		_boat.pose_oar(seat, phase, progress, 1, 0.0)
		var lean: float = (
			lerpf(-1.15, 1.1, 1.0 - pow(1.0 - progress, 1.9))
			if pulls
			else lerpf(1.1, -1.15, smoothstep(0.08, 0.95, progress))
		)
		var person: CharacterModel = _people[seat]
		person.set_mood(FaceModel.Mood.STRAIN if pulls else FaceModel.Mood.HAPPY)
		person.pose(CrewMember.State.SEATED, lean, false, false, false, delta)
		if _boat.has_method("handle_way"):
			var way: Vector3 = _boat.call("handle_way", seat)
			person.call("hold", _boat.handle_position(seat), way)
		else:
			person.hold(_boat.handle_position(seat))
