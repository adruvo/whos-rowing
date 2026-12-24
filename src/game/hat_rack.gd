class_name HatRack
extends RefCounted
## Who wears whose hat (Pranks): a stolen hat leaves its head and sits on top of whatever the thief
## wears already. Also the bucket on a duck that was found guilty.

## The next hat of a tower sits so much higher.
const STEP: float = 0.27
const BUCKET: String = "bucket"

var _hats: PackedStringArray = PackedStringArray()
## Per player what is on the head now, "" for bare: the last one that was built.
var _shown: PackedStringArray = PackedStringArray()
var _towers: Array[Node3D] = []
var _under: PackedInt32Array = PackedInt32Array()


## A new crew sits in the boat, each in the own hat.
func begin(hats: PackedStringArray) -> void:
	_hats = hats
	_shown.clear()
	_towers.clear()
	for slot: int in hats.size():
		_shown.append(str(slot))
		_towers.append(null)


## Makes the meshes one theft needs, a player at a time behind the curtain, so that no frame of
## the river waits for them.
static func prepare(slot: int, hat: String) -> void:
	_bare_skull(slot).free()
	if _is_hat(hat):
		loose(hat).free()


## wearers: LegSnapshot.player_hat. under: slots with a crate on the head, their hats are in it.
## flight: so long a hat is in the air (PrankShow) before it lands on the next head (s).
func show(
	wearers: PackedByteArray,
	crew: Array[CharacterModel],
	under: PackedInt32Array = PackedInt32Array(),
	flight: float = 0.0
) -> void:
	for slot: int in mini(mini(crew.size(), _shown.size()), wearers.size()):
		var worn: PackedInt32Array = PackedInt32Array()
		if wearers[slot] == slot and not under.has(slot):
			worn.append(slot)
		for owner: int in mini(wearers.size(), _hats.size()):
			if under.has(slot):
				break
			if owner != slot and wearers[owner] == slot and _is_hat(_hats[owner]):
				worn.append(owner)
		var key: String = ",".join(Array(worn).map(func(owner: int) -> String: return str(owner)))
		if key == _shown[slot]:
			continue
		var lands: bool = worn.size() > tall(slot) and not _under.has(slot)
		_shown[slot] = key
		if flight > 0.0 and lands:
			var landing: Tween = crew[slot].create_tween()
			landing.tween_interval(flight)
			landing.tween_callback(_land.bind(slot, crew[slot], worn, key))
		else:
			_dress(slot, crew[slot], worn)
	_under = under


## Whose head is in a crate now.
static func in_crates(snapshot: LegSnapshot) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for slot: int in snapshot.player_state.size():
		var sits: bool = snapshot.player_state[slot] == CrewMember.State.SEATED
		if sits and snapshot.player_held[slot] >= 0:
			found.append(slot)
	return found


## The own hat of somebody, "" for a bare head.
func hat_of(slot: int) -> String:
	return _hats[slot] if slot < _hats.size() and _is_hat(_hats[slot]) else ""


## How many hats somebody has on their head.
func tall(slot: int) -> int:
	return _shown[slot].split(",", false).size() if slot < _shown.size() else 0


## Nothing lands on a head that has changed again meanwhile.
func _land(slot: int, model: CharacterModel, worn: PackedInt32Array, key: String) -> void:
	if slot < _shown.size() and _shown[slot] == key:
		_dress(slot, model, worn)


func _dress(slot: int, model: CharacterModel, worn: PackedInt32Array) -> void:
	if _towers[slot] != null:
		_towers[slot].queue_free()
	var own: bool = worn.has(slot)
	var skull: MeshInstance3D = _skull(slot, _hats[slot]) if own else _bare_skull(slot)
	model.skull.mesh = skull.mesh
	skull.free()
	var tower: Node3D = Node3D.new()
	_towers[slot] = tower
	model.skull.get_parent().add_child(tower)
	var level: int = 1 if own and _is_hat(_hats[slot]) else 0
	for owner: int in worn:
		if owner == slot:
			continue
		var hat: MeshInstance3D = loose(_hats[owner])
		hat.position.y = STEP * float(level)
		# Nobody puts a stolen hat on straight.
		hat.rotation.z = 0.14 if level % 2 == 0 else -0.17
		tower.add_child(hat)
		level += 1
	if not worn.is_empty():
		model.squash(0.4)


## The bucket on a head: over the hat of a rower, a duck has none. slot: whose head it is.
static func put_bucket(model: CharacterModel, slot: int) -> void:
	if not model.is_duck:
		var skull: MeshInstance3D = _skull(slot, BUCKET)
		model.skull.mesh = skull.mesh
		skull.free()
		return
	var bucket: MeshInstance3D = loose(BUCKET)
	bucket.name = "Bucket"
	bucket.position.y = CharacterModel.DUCK_HEAD.y - CharacterModel.HEAD.y + 0.02
	model.skull.get_parent().add_child(bucket)


static func take_bucket(duck: CharacterModel) -> void:
	var bucket: Node = duck.skull.get_parent().get_node_or_null("Bucket")
	if bucket != null:
		bucket.name = "OldBucket"
		bucket.queue_free()


## The head of a rower with a hat on it, or without one.
static func draw_skull(tool: SurfaceTool, slot: int, hat: String) -> void:
	var skins: PackedColorArray = CharacterModel.SKINS
	CrewBody.head(tool, slot, skins[slot % skins.size()], CharacterModel.HEAD, hat)
	if _is_hat(hat):
		HatModel.add(tool, hat, Vector3(0.0, CharacterModel.HEAD.y - 0.06, 0.0))


static func _is_hat(hat: String) -> bool:
	return not hat.is_empty() and hat != "none"


static func _bare_skull(slot: int) -> MeshInstance3D:
	return _skull(slot, "none")


## The same mesh CharacterModel builds, by the same key.
static func _skull(slot: int, hat: String) -> MeshInstance3D:
	return MeshKit.kept(["skull", slot, hat], HatRack.draw_skull.bind(slot, hat))


## A hat without a head, as it sits on one.
static func loose(hat: String) -> MeshInstance3D:
	var top: Vector3 = Vector3(0.0, CharacterModel.HEAD.y - 0.06, 0.0)
	return MeshKit.kept(
		["loose hat", hat], func(tool: SurfaceTool) -> void: HatModel.add(tool, hat, top)
	)
