class_name TroubleView
extends Node3D
## Everybody who makes trouble on this leg, as actors (TroubleActor): one for every record of the
## picture, and those who live at a place of the river from the moment it comes into sight. A new
## kind needs one more line in actor_of.

signal splashed(at: Vector3, size: float)
signal chipped(at: Vector3, size: float)
signal sounded(id: StringName, vary: float)

## From so far off somebody who stands in the river is there (m), and so far behind it is gone.
const SIGHT: float = 85.0
const BEHIND: float = 30.0
## Passed so far without a word: it was asleep.
const SLEPT: float = 1.0

var stage: TroubleStage = TroubleStage.new()
var actors: Array[TroubleActor] = []

## Per trouble of the river whether its actor was made already.
var _made: PackedByteArray = PackedByteArray()
## Troubles of the river whose bodies are still to be made, one per frame at the dock: made on the
## river they would cost a frame of 30 ms.
var _to_make: PackedVector4Array = PackedVector4Array()


func build(river: River) -> void:
	for actor: TroubleActor in actors:
		actor.queue_free()
	actors.clear()
	stage.river = river
	_made.resize(river.troubles.size())
	_made.fill(0)
	_to_make.clear()
	var kinds: PackedInt32Array = PackedInt32Array()
	for place: Vector4 in river.troubles:
		if not kinds.has(roundi(place.x)):
			kinds.append(roundi(place.x))
			_to_make.append(place)


## The view of a kind, null for nobody.
static func actor_of(kind: int) -> TroubleActor:
	match kind:
		TroubleDefs.Kind.BEAVERS:
			return BeaverActor.new()
		TroubleDefs.Kind.GOOSE:
			return GooseActor.new()
		TroubleDefs.Kind.TROLL:
			return TrollActor.new()
		TroubleDefs.Kind.HADDOCK:
			return HaddockActor.new()
		TroubleDefs.Kind.NET:
			return NetActor.new()
		TroubleDefs.Kind.KRAKEN:
			return KrakenActor.new()
		TroubleDefs.Kind.WEDDING:
			return WeddingActor.new()
		TroubleDefs.Kind.REGATTA:
			return RegattaActor.new()
		TroubleDefs.Kind.BELL:
			return BellActor.new()
		TroubleDefs.Kind.LUNCH:
			return LunchActor.new()
		TroubleDefs.Kind.CUSTOMS:
			return CustomsActor.new()
		TroubleDefs.Kind.CATFISH:
			return CatfishActor.new()
		TroubleDefs.Kind.VISITOR:
			return VisitorActor.new()
	return null


func update(snapshot: LegSnapshot, delta: float) -> void:
	if stage.river == null or stage.boat_root == null:
		return
	stage.picture = snapshot
	if not _to_make.is_empty():
		_rehearse(_to_make[-1])
		_to_make.remove_at(_to_make.size() - 1)
	_put_up_waiting(snapshot.boat_position.y)
	var is_told: Array[TroubleActor] = []
	for record: TroubleRecord in snapshot.troubles:
		var actor: TroubleActor = find(record.kind)
		if actor != null and actor.now.is_over() and not record.is_over():
			# Somebody of this kind came again, somewhere else.
			actors.erase(actor)
			actor.queue_free()
			actor = null
		if actor == null:
			actor = _add(record)
		if actor != null:
			actor.is_waiting = false
			actor.play(record, delta)
			is_told.append(actor)
	for index: int in range(actors.size() - 1, -1, -1):
		var actor: TroubleActor = actors[index]
		if not is_told.has(actor) and not _goes_on(actor, snapshot.boat_position.y, delta):
			actors.remove_at(index)
			actor.queue_free()


## The actor of a kind that is here, null for none.
func find(kind: int) -> TroubleActor:
	for actor: TroubleActor in actors:
		if actor.now.kind == kind:
			return actor
	return null


## What stands in the way of a camera.
func bodies() -> PackedVector3Array:
	var all: PackedVector3Array = PackedVector3Array()
	for actor: TroubleActor in actors:
		all.append_array(actor.bodies())
	return all


## The goose sits where this duck did: it stands on the other side of the deck and says so. False
## when the bench is its own, and then it goes back to it.
static func shoo(duck: CharacterModel, snapshot: LegSnapshot, seat: int, delta: float) -> bool:
	var is_out: bool = false
	for record: TroubleRecord in snapshot.troubles:
		is_out = is_out or Trouble.is_taken(record, seat)
	var bench: Vector2 = BoatSpec.seat_position(seat)
	var at: Vector2 = TroubleGoose.duck_spot(seat) if is_out else bench
	var goal: Vector3 = Vector3(at.x, duck.position.y, -at.y - BoatModel.SEAT_BACK)
	if not is_out and duck.position.distance_squared_to(goal) < 0.0001:
		return false
	goal.y = BoatModel.DECK_Y if is_out else BoatModel.DECK_Y + 0.34
	duck.position = duck.position.move_toward(goal, delta * 5.0)
	var way: Vector2 = bench - at
	var yaw: float = -atan2(way.x, way.y) if is_out else PI
	duck.rotation.y = lerp_angle(duck.rotation.y, yaw, minf(delta * 9.0, 1.0))
	duck.set_mood(FaceModel.Mood.ANGRY)
	duck.pose(CrewMember.State.STANDING, 0.0, not is_out, false, false, delta)
	duck.finish_pose(delta)
	return true


## A TROUBLE event happened.
func hear(event: SimEvent) -> void:
	var actor: TroubleActor = find(Trouble.kind_of(event.value))
	if actor != null:
		var who: int = Trouble.who_of(event.who)
		actor.hear(Trouble.beat_of(event.value), who, Trouble.by_of(event.who), event.position)


## Makes the meshes of somebody who comes later (MeshKit keeps them), and sends them away again.
func _rehearse(place: Vector4) -> void:
	var actor: TroubleActor = actor_of(TroubleDefs.clamp_kind(roundi(place.x)))
	if actor == null:
		return
	add_child(actor)
	actor.visible = false
	actor.begin(_record_of(place), stage)
	actor.queue_free()


func _record_of(place: Vector4) -> TroubleRecord:
	var record: TroubleRecord = TroubleRecord.new()
	record.kind = roundi(place.x)
	record.twist = roundi(place.y)
	record.count = maxi(MixCode.visitor(stage.river.stage), 0)
	record.place = place_of(stage.river, record, place.z)
	return record


func _put_up_waiting(y: float) -> void:
	for index: int in mini(_made.size(), stage.river.troubles.size()):
		var place: Vector4 = stage.river.troubles[index]
		var kind: int = TroubleDefs.clamp_kind(roundi(place.x))
		if _made[index] == 1 or TroubleDefs.HAS_PLACE[kind] == 0 or place.z - y > SIGHT:
			continue
		_made[index] = 1
		if place.z < y or find(kind) != null:
			continue
		var actor: TroubleActor = _add(_record_of(place))
		if actor != null:
			actor.is_waiting = true


## Where somebody who lives in the river will be, before the rules say so.
static func place_of(river: River, record: TroubleRecord, y: float) -> Vector2:
	if record.kind == TroubleDefs.Kind.TROLL:
		return TroubleTroll.stone(river, record, y)
	if record.kind == TroubleDefs.Kind.NET:
		record.way = TroubleNet.gap(river, record, y)
	if record.kind == TroubleDefs.Kind.VISITOR:
		return TroubleVisitor.spot_of(river, record, y)
	return Vector2(river.center_at(y), y)


func _add(record: TroubleRecord) -> TroubleActor:
	var actor: TroubleActor = actor_of(record.kind)
	if actor == null:
		return null
	add_child(actor)
	actor.splashed.connect(splashed.emit)
	actor.chipped.connect(chipped.emit)
	actor.sounded.connect(sounded.emit)
	actor.begin(record, stage)
	actors.append(actor)
	return actor


## Without a record: it waits, sleeps or takes its leave. False when it is gone.
func _goes_on(actor: TroubleActor, y: float, delta: float) -> bool:
	if actor.is_waiting:
		actor.is_asleep = actor.now.place.y - y < TroubleSim.TOO_NEAR - SLEPT
		actor.play(actor.now, delta)
		return y - actor.now.place.y < BEHIND
	actor.outlasts -= delta
	if actor.outlasts <= 0.0 or not actor.now.is_over():
		return false
	var left: float = actor.outlasts
	actor.play(actor.now, delta)
	# Whoever plays an end says how long it is, every time.
	actor.outlasts = minf(actor.outlasts, left)
	return true
