class_name CourtStage
extends StagePicture
## The accused of the river court on their plank: the whole crew and the duck, side by side, in the
## hats they came in. Whoever has pointed holds an arm up; when the verdict falls all arms swing to
## the guilty one at once, and then comes the bucket.

const TALL: float = 3.1
## Seconds from the arms to the bucket.
const BUCKET_AFTER: float = 0.55
const BUCKET_FALL: float = 0.3
const HOLD: float = 600.0

## Slots of the accused from left to right, CourtSim.DUCK for the duck.
var suspects: PackedInt32Array = PackedInt32Array()

var _models: Array[CharacterModel] = []
var _moods: Array[FaceModel.Mood] = []
var _raised: PackedByteArray = PackedByteArray()
var _bucket: MeshInstance3D
var _wears: int = CourtSim.NOBODY
var _wait: float = -1.0


func _init(extent: Vector2, new_suspects: PackedInt32Array, hats: PackedStringArray) -> void:
	super(extent)
	suspects = new_suspects
	var wide: float = TALL * extent.x / extent.y
	var step: float = wide / float(maxi(suspects.size(), 1))
	var tool: SurfaceTool = MeshKit.begin()
	for plank: int in 4:
		var tone: float = 0.16 * RiverScenery.hash_of(plank * 7 + 2)
		var at: Vector3 = Vector3(0.0, -0.09, -0.75 + 0.5 * float(plank))
		MeshKit.box(tool, at, Vector3(wide + 1.0, 0.18, 0.47), RiverProps.WOOD.darkened(tone))
	for index: int in suspects.size():
		var x: float = -wide * 0.5 + step * (float(index) + 0.5)
		var model: CharacterModel = CharacterModel.new()
		var slot: int = suspects[index]
		var is_duck: bool = slot == CourtSim.DUCK
		_view.add_child(model)
		model.build(0 if is_duck else slot, "" if is_duck else _hat_of(slot, hats), is_duck)
		model.position = Vector3(x, 0.62 if is_duck else 0.0, 0.0)
		# A look into the room: nobody stands quite straight in front of a judge.
		model.rotation.y = PI + (0.12 if x < 0.0 else -0.12)
		if is_duck:
			MeshKit.box(
				tool, Vector3(x, 0.31, 0.0), Vector3(1.0, 0.62, 0.8), RiverProps.WOOD.lightened(0.1)
			)
		_models.append(model)
		_moods.append(FaceModel.Mood.OOPS if index % 2 == 0 else FaceModel.Mood.HAPPY)
		_raised.append(0)
	_view.add_child(MeshKit.instance(tool))
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = TALL
	var middle: Vector3 = Vector3(0.0, 1.32, 0.0)
	_camera.look_at_from_position(middle + Vector3(0.0, 1.2, 9.0), middle)


static func _hat_of(slot: int, hats: PackedStringArray) -> String:
	return hats[slot] if slot < hats.size() else ""


func _find(slot: int) -> CharacterModel:
	var index: int = suspects.find(slot)
	return _models[index] if index >= 0 else null


## Somebody has made up their mind. At whom, nobody knows yet.
func raise(slot: int, up: bool) -> void:
	var index: int = suspects.find(slot)
	if index < 0 or (_raised[index] == 1) == up:
		return
	_raised[index] = 1 if up else 0
	_models[index].signal_way(Vector3(0.12, 1.0, 0.1), HOLD if up else 0.0)
	_models[index].squash(0.2)


## At a crossroads: an arm to the left (0) or to the right (1), or none.
func lean(slot: int, way: int) -> void:
	var index: int = suspects.find(slot)
	if index < 0:
		return
	var side: float = -1.0 if way == 0 else 1.0
	_models[index].signal_way(Vector3(side, 0.35, 0.3), HOLD if way >= 0 else 0.0)
	_moods[index] = FaceModel.Mood.CHEER if way >= 0 else FaceModel.Mood.HAPPY
	_models[index].squash(0.25)


## All at once. points: per slot at whom, CourtSim.NOBODY for nobody.
func accuse(points: PackedInt32Array, guilty: int, wears: int) -> void:
	for index: int in suspects.size():
		var slot: int = suspects[index]
		var at: int = points[slot] if slot < points.size() else CourtSim.NOBODY
		if slot == CourtSim.DUCK:
			at = guilty
		var target: CharacterModel = _find(at)
		_moods[index] = FaceModel.Mood.CHEER
		if slot == guilty:
			_moods[index] = FaceModel.Mood.PANIC
		if target == null:
			_models[index].signal_way(Vector3.UP, 0.0)
			continue
		if target == _models[index]:
			# A confession.
			_models[index].signal_way(Vector3.UP, HOLD)
			continue
		# Half towards the room: two neighbours who point at each other must not shake hands.
		var way: Vector3 = target.position - _models[index].position
		_models[index].signal_way(Vector3(0.8 * signf(way.x), 0.15, 0.55).normalized(), HOLD)
		_models[index].gaze(target.crown(), HOLD)
	_wears = wears
	_wait = BUCKET_AFTER if _find(wears) != null else -1.0


func _drop_bucket() -> void:
	var model: CharacterModel = _find(_wears)
	_bucket = HatRack.loose(HatRack.BUCKET)
	_view.add_child(_bucket)
	var top: Vector3 = model.crown() - Vector3(0.0, 0.62, 0.0)
	_bucket.scale = Vector3.ONE * CharacterModel.SIZE
	if Juice.reduced_motion:
		_land(model)
		return
	_bucket.position = top + Vector3(0.0, 2.4, 0.0)
	_bucket.rotation.z = 0.5
	var tween: Tween = create_tween().set_parallel()
	(
		tween
		. tween_property(_bucket, "position", top, BUCKET_FALL)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
	)
	tween.tween_property(_bucket, "rotation:z", 0.0, BUCKET_FALL)
	tween.chain().tween_callback(_land.bind(model))


func _land(model: CharacterModel) -> void:
	_bucket.queue_free()
	HatRack.put_bucket(model, maxi(_wears, 0))
	model.squash(1.0)
	model.wobble(0.8)
	Audio.play_sfx(&"thunk_big", 0.05)
	Audio.play_sfx(&"boing", 0.1)


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_drop_bucket()
	for index: int in _models.size():
		var model: CharacterModel = _models[index]
		model.set_mood(_moods[index])
		model.pose(CrewMember.State.STANDING, 0.0, false, false, false, delta)
		model.finish_pose(delta)
