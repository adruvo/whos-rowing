class_name WayPicture
extends StagePicture
## What waits on a way of the open river (WayBoard): the water it is on, and the big one that lives
## there, played by the actor of the river itself. Without a big one the boat drifts there alone.

## Per big one: what the camera looks at, how far away it is, half the width of the water, and
## whether the boat is in the picture.
const LOOKS: Dictionary[int, Array] = {
	TroubleDefs.Kind.WEDDING: [Vector3(0.0, 2.6, 0.0), 12.5, 7.4, true],
	TroubleDefs.Kind.REGATTA: [Vector3(0.0, 1.35, 0.0), 7.0, 9.0, false],
	TroubleDefs.Kind.BELL: [Vector3(0.0, 2.6, -1.0), 11.0, 2.4, false],
	TroubleDefs.Kind.LUNCH: [Vector3(0.0, 2.3, -4.5), 11.5, 9.0, false],
	TroubleDefs.Kind.CUSTOMS: [Vector3(0.0, 1.9, 0.0), 8.5, 9.0, false],
	TroubleDefs.Kind.CATFISH: [Vector3(0.0, 0.7, 0.0), 7.0, 9.0, false],
}
const FROM: Vector3 = Vector3(0.22, 0.2, 1.0)
const LONG: int = 60
## The show is played so many frames before the picture is taken, so that everybody stands.
const REHEARSAL: int = 50

var _code: int = 0
var _boat: BoatModel


static func of_way(code: int, extent: Vector2) -> WayPicture:
	var picture: WayPicture = WayPicture.new(extent)
	picture._code = code
	picture._stand_on(MixCode.river(code))
	picture._view.render_target_update_mode = SubViewport.UPDATE_ONCE
	return picture


func _ready() -> void:
	var big: int = MixCode.big(_code)
	if big == TroubleDefs.Kind.NONE:
		_float_boat(Vector3.ZERO, -0.7)
		_look(Vector3(0.0, 1.1, 0.0), FROM, 11.0)
		return
	var look: Array = LOOKS[big]
	var at: Vector3 = look[0]
	var away: float = look[1]
	var half: float = look[2]
	_look(at, FROM, away)
	var has_boat: bool = look[3]
	_play(big, half, has_boat)


func _float_boat(at: Vector3, turn: float) -> void:
	_boat = BoatModel.new()
	_view.add_child(_boat)
	_boat.build(2, {}, 1)
	_boat.set_water(0.0, 0.0, Color.WHITE)
	_boat.position = at
	_boat.rotation.y = turn


## The big one on a piece of straight water that ends right behind it.
func _play(big: int, half: float, has_boat: bool) -> void:
	var stage: TroubleStage = TroubleStage.new()
	stage.river = _water(half)
	stage.picture = LegSnapshot.new()
	var show: Node3D = Node3D.new()
	_view.add_child(show)
	var record: TroubleRecord = TroubleRecord.new()
	record.kind = big
	record.phase = TroubleRecord.Phase.HERE
	record.progress = 0.2
	record.way = 0.3
	record.place = Vector2.ZERO
	var middle: Vector3 = Vector3(0.0, 0.0, 6.0)
	var turn: float = 0.0
	match big:
		TroubleDefs.Kind.WEDDING:
			record.count = 8
			middle = Vector3(0.0, 0.0, 1.5)
			show.position.z = StageRules.gate_y(stage.river)
			middle -= show.position
		TroubleDefs.Kind.CUSTOMS:
			# He has just turned around.
			record.phase = TroubleRecord.Phase.BUSY
			record.progress = 1.0
		TroubleDefs.Kind.CATFISH:
			# On his way to the boat, before he has the rope.
			middle = Vector3(0.0, 0.0, 7.6)
			record.phase = TroubleRecord.Phase.COMING
			record.is_aboard = true
			record.way = 0.5
	if has_boat:
		_float_boat(middle + show.position, turn)
	stage.boat_root = _boat if has_boat else _mark(middle)
	stage.picture.boat_position = Vector2(middle.x, -middle.z)
	var actor: TroubleActor = TroubleView.actor_of(big)
	show.add_child(actor)
	actor.begin(record, stage)
	for frame: int in REHEARSAL:
		actor.play(record, 1.0 / 30.0)


func _mark(at: Vector3) -> Node3D:
	var mark: Node3D = Node3D.new()
	_view.add_child(mark)
	mark.position = at
	return mark


static func _water(half: float) -> River:
	var river: River = River.new()
	river.length = River.STEP * float(LONG)
	for sample: int in LONG + 1:
		river.center.append(0.0)
		river.half_width.append(half)
		river.current.append(1.0)
		river.lane.append(0.0)
		river.kinds.append(0)
	river.floe_gates.append(Vector4(1.0, -1.0, 100.0, 0.0))
	return river
