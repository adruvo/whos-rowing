class_name CrewHands
extends RefCounted
## What a character does with both hands besides one oar: bucket, pump, pole, tiller,
## cargo and two oars at once (docs/stations.md). Big poses that read from the river camera. All
## of it is laid over CharacterModel.pose, so call it after that, once per frame.

const SCOOP_PACE: float = 1.9

var _model: CharacterModel
var _body: Node3D
var _chest: Node3D
var _arms: Array[LimbRig]
var _bucket: Node3D
var _scoop: float = 0.0
var _is_turned: bool = false


func _init(model: CharacterModel, body: Node3D, chest: Node3D, arms: Array[LimbRig]) -> void:
	_model = model
	_body = body
	_chest = chest
	_arms = arms


## Throws water over the side with a bucket while it goes on.
func bail(delta: float) -> void:
	if _bucket == null:
		_bucket = CrewExtras.make_bucket()
		_body.add_child(_bucket)
	_bucket.visible = true
	_scoop = fmod(_scoop + delta * SCOOP_PACE, 1.0)
	# Down into the water, up and out to the side.
	var up: float = smoothstep(0.1, 0.55, _scoop) * (1.0 - smoothstep(0.8, 1.0, _scoop))
	_chest.rotation.x = lerpf(-0.85, 0.1, up)
	_body.rotation.y = up * 0.9
	_is_turned = true
	_bucket.position = Vector3(0.0, lerpf(0.12, 0.95, up), -0.62)
	_bucket.rotation = Vector3(-up * 1.5, 0.0, 0.0)
	_model.hold(_body.to_global(_bucket.position + Vector3(0.0, 0.2, 0.0)))


## Nothing of the kind: the bucket is put away.
func rest() -> void:
	if _bucket != null:
		_bucket.visible = false
	if _is_turned:
		_is_turned = false
		_scoop = 0.0
		_body.rotation.y = 0.0


## Both hands on something, the back bent by so much (rad, below 0 to the front) and to the side.
func grip(point: Vector3, along: Vector3, bend: float, aside: float = 0.0) -> void:
	_chest.rotation.x = bend
	_chest.rotation.z = aside
	_body.rotation.z = aside * 0.5
	_model.hold(point, along)
	_chest.rotation.y = 0.0


## One hand for each of two things: the handles of both oars, or two crates.
func spread(left: Vector3, right: Vector3, bend: float = INF) -> void:
	if _arms.size() < 2 or _model.is_tossed():
		return
	if bend != INF:
		_chest.rotation.x = bend
	var into: Transform3D = _chest.global_transform.affine_inverse()
	for index: int in 2:
		var at: Vector3 = into * (left if index == 0 else right)
		var side: float = -1.0 if index == 0 else 1.0
		_arms[index].solve(at + Vector3(0.0, 0.06, 0.0), Vector3(side * 0.9, -0.4, 0.4))
