class_name CharacterModel
extends Node3D
## A round little rower with a big head, or a giant rubber duck for bot seats. The shapes come
## from CrewBody, the face from FaceModel, arms and legs are LimbRigs that bend at elbow and
## knee. Posed by the world view from the sim state: hips stay on the bench, the chest leans and
## turns into the stroke, the head follows a moment later, everything squashes and stretches.

const SHIRTS: PackedColorArray = [
	Color("f0413f"), Color("2fa8e0"), Color("ffb31a"), Color("9b6bf2"), Color("6cc234")
]
## With the color safe palette: hues told apart with every common color blindness (after
## Okabe and Ito), and far apart in lightness as well.
const SAFE_SHIRTS: PackedColorArray = [
	Color("d55e00"), Color("0072b2"), Color("f0e442"), Color("cc79a7"), Color("009e73")
]
const SKINS: PackedColorArray = [
	Color("ffcf9f"), Color("f7c3a0"), Color("8a5432"), Color("ffd9b0"), Color("a8683c")
]
const DUCK_COLOR: Color = CrewBody.DUCK_COLOR
const HEAD: Vector3 = Vector3(0.42, 0.41, 0.4)
const DUCK_HEAD: Vector3 = Vector3(0.42, 0.39, 0.4)
## Middle of the head above the waist.
const HEAD_Y: float = 0.79
const DUCK_HEAD_Y: float = 0.66
const SIZE: float = 1.18
## Boots under the hips of somebody who stands.
const STAND: float = 0.11
## A swimmer dries in this time, and shivers for a part of it.
const DRY_SECONDS: float = 8.0
const TOSS_SECONDS: float = 0.62
## A rock that was too close: belly in, thin and tall, off the bench and away from it with both
## hands in the air for the first part, then all the air goes out, then a cheer.
const FLINCH_SECONDS: float = 1.25
const FLINCH_GASP: float = 0.7
const FLINCH_THIN: float = 0.38
const RELIEF_SECONDS: float = 0.9
const SPRING: float = 190.0
const DAMPING: float = 11.0
## How far a head leans back to look up (rad).
const NECK_UP: float = 0.75
## Half the room between the two hands on an oar.
const GRIP: float = 0.13

## Meshes of arms and legs that were built before.
static var _limbs: Dictionary[String, Array] = {}

var is_duck: bool = false
## Frost in the air: breath shows and whoever has nothing to do shivers.
var cold: bool = false
## The boat falls away under it: lets go of the oar, both hands in the air.
var falling: bool = false

## The head without the face. HatRack puts other hats on it.
var skull: MeshInstance3D
var _body: Node3D
var _chest: Node3D
var _head: Node3D
var _face: FaceModel
var _arms: Array[LimbRig] = []
var _legs: Array[LimbRig] = []
## Where the hands are and want to be, in the space of the chest, and where the elbows point.
var _hands: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]
var _goals: PackedVector3Array = [Vector3.ZERO, Vector3.ZERO]
var _bends: PackedVector3Array = [Vector3.BACK, Vector3.BACK]
var _width: float = 1.0
var _stretch: float = 0.0
var _stretch_speed: float = 0.0
## The head lags behind the chest and swings past it.
var _nod: float = 0.0
var _nod_speed: float = 0.0
var _last_lean: float = 0.0
var _time: float = 0.0
var _mood: FaceModel.Mood = FaceModel.Mood.HAPPY
var _cheer: float = 0.0
var _slip: float = 0.0
var _slip_mood: FaceModel.Mood = FaceModel.Mood.OOPS
var _glare: float = 0.0
var _glare_at: Vector3 = Vector3.ZERO
var _flinch: float = 0.0
var _toss: float = 0.0
var _toss_high: float = 0.0
var _sunk_in: float = 0.0
var _flinch_side: float = 1.0
## 0 as always, 1 with the belly pulled in, and the cheer after it.
var _thin: float = 0.0
var _relief: float = 0.0
var _glance: float = 0.0
## Something on the bank worth a look: how long still, and where.
var _gaze: float = 0.0
var _gaze_at: Vector3 = Vector3.ZERO
var _bucket: Node3D
var _scoop: float = 0.0
var _signal: float = 0.0
var _signal_way: Vector3 = Vector3.UP
## Side to side rocking after a knock, dies away by itself.
var _wobble: float = 0.0
## 1 dripping, 0 dry.
var _wet: float = 0.0
var _extras: CrewExtras


## Shirt (and blade) color of a player slot, color safe when the setting asks for it.
static func shirt_of(slot: int) -> Color:
	var shirts: PackedColorArray = SAFE_SHIRTS if Palette.color_safe else SHIRTS
	return shirts[posmod(slot, shirts.size())]


func build(slot: int, hat: String, duck: bool, mood: RowBot.Mood = RowBot.Mood.LATE) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_arms.clear()
	_legs.clear()
	_bucket = null
	is_duck = duck
	_time = float(slot) * 1.7
	_body = Node3D.new()
	_body.scale = Vector3.ONE * SIZE
	add_child(_body)
	_chest = Node3D.new()
	_chest.position.y = CrewBody.WAIST
	_body.add_child(_chest)
	_head = Node3D.new()
	_head.position.y = DUCK_HEAD_Y if duck else HEAD_Y
	_chest.add_child(_head)
	var shape: Vector3 = Vector3.ONE if duck else CrewBody.build_of(slot)
	_width = shape.x
	var shirt: Color = shirt_of(slot)
	var skin: Color = DUCK_COLOR if duck else SKINS[slot % SKINS.size()]
	if not duck:
		var hips: Callable = func(tool: SurfaceTool) -> void: CrewBody.hips(tool, slot, shirt)
		_add_part(_body, ["hips", slot, shirt], hips, Vector3(shape.x, 1.0, shape.x))
	var torso: Callable = func(tool: SurfaceTool) -> void:
		if duck:
			CrewBody.duck_chest(tool)
		else:
			CrewBody.chest(tool, slot, shirt, skin)
	_add_part(_chest, ["torso"] if duck else ["torso", slot, shirt], torso, shape)
	var made: Callable = func(tool: SurfaceTool) -> void:
		if duck:
			var gloss: Color = MeshKit.glossy(DUCK_COLOR, 0.55)
			MeshKit.blob(tool, Vector3.ZERO, DUCK_HEAD, gloss, Basis(), 24, 16)
			HatModel.add_mood(tool, mood, Vector3(0.0, DUCK_HEAD.y, 0.0))
			return
		HatRack.draw_skull(tool, slot, hat)
	skull = _add_part(_head, ["skull", mood] if duck else ["skull", slot, hat], made, Vector3.ONE)
	_head.scale = Vector3.ONE * shape.z
	_head.position.y *= lerpf(shape.y, 1.0, 0.25)
	_face = FaceModel.new()
	_head.add_child(_face)
	_face.build(
		DUCK_HEAD if duck else HEAD, duck, skin, FaceModel.DARK if duck else CrewHair.hair_of(slot)
	)
	for side: float in [-1.0, 1.0]:
		_add_limbs(slot, side, shirt, skin, shape)
	_extras = CrewExtras.new()
	_head.add_child(_extras)
	_extras.watch(self)
	for index: int in 2:
		_hands[index] = Vector3(0.42 if index == 1 else -0.42, 0.0, -0.05)


func _add_part(parent: Node3D, key: Array, build: Callable, size: Vector3) -> MeshInstance3D:
	var part: MeshInstance3D = MeshKit.kept(key, build)
	part.scale = size
	parent.add_child(part)
	return part


func _add_limbs(slot: int, side: float, shirt: Color, skin: Color, shape: Vector3) -> void:
	var arm: LimbRig = LimbRig.new()
	_chest.add_child(arm)
	var shoulder: Vector3 = CrewBody.SHOULDER * Vector3(side * shape.x, shape.y, 1.0)
	if is_duck:
		shoulder = Vector3(side * 0.38, 0.24, 0.0)
		arm.setup(shoulder, CrewBody.ARM, _kept_limb(["wing", side], CrewBody.duck_arm.bind(side)))
	else:
		var sleeve: Callable = CrewBody.arm.bind(slot, side, shirt, skin)
		arm.setup(shoulder, CrewBody.ARM, _kept_limb(["arm", slot, side, shirt], sleeve))
	_arms.append(arm)
	var leg: LimbRig = LimbRig.new()
	_body.add_child(leg)
	var hip: Vector3 = CrewBody.HIP * Vector3(side * shape.x, 1.0, 1.0)
	if is_duck:
		leg.setup(hip, CrewBody.LEG, _kept_limb(["paddle"], CrewBody.duck_leg))
	else:
		leg.setup(hip, CrewBody.LEG, _kept_limb(["leg", slot], CrewBody.leg.bind(slot)))
	_legs.append(leg)


## The three meshes of an arm or a leg, built once (MeshKit.kept).
static func _kept_limb(key: Array, build: Callable) -> Array[MeshInstance3D]:
	var name_of: String = str(key)
	if not _limbs.has(name_of):
		var made: Array[MeshInstance3D] = build.call()
		var shapes: Array[Mesh] = []
		for part: MeshInstance3D in made:
			shapes.append(part.mesh)
		_limbs[name_of] = shapes
		return made
	var parts: Array[MeshInstance3D] = []
	for shape: Mesh in _limbs[name_of]:
		var part: MeshInstance3D = MeshInstance3D.new()
		part.mesh = shape
		parts.append(part)
	return parts


## Squash and stretch kick, for landings, grabs and bumps. Positive squashes.
func squash(amount: float = 0.35) -> void:
	_stretch_speed -= amount * 14.0


## Rocks the whole body from side to side for a moment, like a toy that was knocked.
func wobble(amount: float) -> void:
	_wobble = clampf(maxf(_wobble, amount), 0.0, 1.0)


func is_wobbling() -> bool:
	return _wobble > 0.02


## Arms up and a big grin for a moment.
func cheer(seconds: float = 0.7) -> void:
	_cheer = maxf(_cheer, seconds)


## A stroke went wrong: show it on the face for a moment.
func blunder(mood: FaceModel.Mood, seconds: float = 1.3) -> void:
	_slip = seconds
	_slip_mood = mood
	_stretch_speed += 3.0


## Somebody else got it wrong: an angry look at the place in the world where they sit.
func glare(at: Vector3, seconds: float = 1.4) -> void:
	_glare = seconds
	_glare_at = at


## Turns to something on the bank and watches it, in a good mood.
func gaze(at: Vector3, seconds: float = 2.4) -> void:
	_gaze = seconds
	_gaze_at = at


## Out of a wave: dripping, and it takes a while to dry.
func soak() -> void:
	_wet = 1.0


## The top of the head in the world, where a gull likes to sit.
func crown() -> Vector3:
	return _head.global_transform * Vector3(0.0, (DUCK_HEAD.y if is_duck else HEAD.y) + 0.14, 0.0)


## Thrown off the bench: up in the air with both arms, let go of the oar, back down with a bump.
func toss(amount: float) -> void:
	if _toss <= 0.0:
		_toss = TOSS_SECONDS
		_toss_high = amount


## Shrinks away from a place in the world with big eyes and looks after it.
func flinch(at: Vector3) -> void:
	_flinch = FLINCH_SECONDS
	_flinch_side = signf((global_transform.affine_inverse() * at).x)
	_glare_at = at


func set_mood(mood: FaceModel.Mood) -> void:
	_mood = mood


func mood() -> FaceModel.Mood:
	return _face.mood()


## How wet the clothes are, 0..1.
func wetness() -> float:
	return _wet


## state is CrewMember.State. stroke -1..1 leans the rower with the oar, moving tells
## if the character walks or swims, carrying lifts the arms, stunned lays it down.
func pose(
	state: int, stroke: float, moving: bool, carrying: bool, stunned: bool, delta: float
) -> void:
	_time += delta
	_cheer = maxf(_cheer - delta, 0.0)
	_slip = maxf(_slip - delta, 0.0)
	_glare = maxf(_glare - delta, 0.0)
	_gaze = maxf(_gaze - delta, 0.0)
	if _toss > 0.0:
		_toss -= delta
		if _toss <= 0.0:
			squash(0.55)
	if _flinch > 0.0:
		var held: bool = _is_gasping()
		_flinch -= delta
		if held and not _is_gasping():
			squash(0.8)
		if _flinch <= 0.0:
			_relief = RELIEF_SECONDS
			cheer(RELIEF_SECONDS)
	_relief = maxf(_relief - delta, 0.0)
	_wobble = move_toward(_wobble, 0.0, delta * 1.6)
	_wet = (
		1.0 if state == CrewMember.State.SWIMMING else move_toward(_wet, 0.0, delta / DRY_SECONDS)
	)
	var feels: FaceModel.Mood = _feeling(stunned)
	_face.set_mood(feels)
	_spring(delta)
	_extras.show_state(feels, stunned, delta)
	var seated: bool = state == CrewMember.State.SEATED
	var walking: bool = moving and state == CrewMember.State.STANDING
	_pose_trunk(state, stroke, moving, stunned, delta)
	_pose_head(feels, stroke if seated else 0.0, stunned, delta)
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		_goals[index] = _hand_goal(state, side, walking, carrying, stunned, feels)
		_bends[index] = Vector3(side * 0.9, -0.35, 0.75)
		if carrying or _cheer > 0.0:
			_bends[index] = Vector3(side, -0.1, 0.1)
		_hands[index] = _hands[index].lerp(_goals[index], minf(delta * 15.0, 1.0))
		_arms[index].solve(_hands[index], _bends[index])
		_pose_leg(index, side, state, walking, stunned)


## Belly in: the rock is right beside.
func _is_gasping() -> bool:
	return _flinch > FLINCH_SECONDS - FLINCH_GASP


## Both hands are off the oar for something more important.
func _lets_go() -> bool:
	return falling or _toss > 0.0 or _is_gasping() or _relief > 0.0


## What the face shows: a mishap first, then anger, joy, and what the boat makes of it.
func _feeling(stunned: bool) -> FaceModel.Mood:
	if stunned:
		return FaceModel.Mood.DIZZY
	if _slip > 0.0 or _mood == FaceModel.Mood.HOLD:
		return _slip_mood if _mood != FaceModel.Mood.HOLD else _mood
	if _mood == FaceModel.Mood.PANIC or _is_gasping() or _toss > 0.0:
		return FaceModel.Mood.PANIC
	if _flinch > 0.0:
		return FaceModel.Mood.OOPS
	if _glare > 0.0:
		return FaceModel.Mood.ANGRY
	if _cheer > 0.0:
		return FaceModel.Mood.CHEER
	if _mood == FaceModel.Mood.HAPPY and _shivers():
		return FaceModel.Mood.COLD
	return _mood


## Dripping wet somebody freezes at once, in frosty air it takes a while and goes again.
func _shivers() -> bool:
	return not is_duck and (_wet > 0.45 or (cold and fmod(_time * 0.11, 1.0) > 0.6))


## Hips on the bench and the chest over them. The weight goes forward for the catch, then
## the legs push and the whole body falls back.
func _pose_trunk(state: int, stroke: float, moving: bool, stunned: bool, delta: float) -> void:
	var wave: float = sin(_time * 12.0)
	var lift: float = 0.0
	var slide: float = 0.0
	var tilt: float = 0.0
	var lean: float = 0.0
	match state:
		CrewMember.State.SEATED:
			lift = -0.2 + maxf(stroke, 0.0) * 0.03
			slide = stroke * 0.085
			lean = lerpf(-0.62, 0.36, clampf(stroke * 0.5 + 0.5, 0.0, 1.0))
		CrewMember.State.STANDING:
			lift = STAND + (absf(wave) * 0.1 if moving else 0.0)
			lean = -0.16 if moving else 0.0
			if stunned:
				tilt = -1.45
				lift = 0.12
		CrewMember.State.SWIMMING:
			lift = -0.95 + sin(_time * 5.0) * 0.06
			lean = -0.42 if moving else -0.05
		CrewMember.State.CLIMBING:
			lift = -0.45 + sin(_time * 20.0) * 0.05
			lean = -0.5
	var shiver: float = 0.0
	if _face.mood() == FaceModel.Mood.COLD:
		shiver = sin(_time * 47.0) * 0.012
		lean -= 0.12
	_sunk_in = lerpf(_sunk_in, lift, minf(delta * 14.0, 1.0))
	var flight: float = sin(clampf(_toss / TOSS_SECONDS, 0.0, 1.0) * PI)
	_body.position.y = _sunk_in + flight * _toss_high + 0.34 * _thin
	_body.position.z = lerpf(_body.position.z, slide * SIZE, minf(delta * 14.0, 1.0))
	_body.position.x = shiver - _flinch_side * 0.3 * _thin
	_body.rotation.x = lerp_angle(_body.rotation.x, tilt, minf(delta * 12.0, 1.0))
	_body.rotation.z = wave * 0.07 if moving and state == CrewMember.State.STANDING else 0.0
	_body.rotation.z += sin(_time * 19.0) * _wobble * 0.32
	_body.rotation.z += flight * 0.35 * sin(_time * 7.0)
	_body.rotation.z += _flinch_side * 0.42 * _thin
	_chest.rotation.x = lerp_angle(_chest.rotation.x, lean, minf(delta * 16.0, 1.0))
	_chest.rotation.y = lerp_angle(_chest.rotation.y, 0.0, minf(delta * 10.0, 1.0))
	_chest.rotation.z = -_body.rotation.z * 0.6


## The head stays upright while the chest leans, lags behind it, and turns to what matters.
func _pose_head(feels: FaceModel.Mood, stroke: float, stunned: bool, delta: float) -> void:
	var step: float = minf(delta, 0.05)
	var lean: float = _chest.rotation.x
	_nod_speed += (lean - _last_lean) * -9.0
	_last_lean = lean
	_nod_speed += (-_nod * 120.0 - _nod_speed * 9.0) * step
	_nod = clampf(_nod + _nod_speed * step, -0.4, 0.4)
	_head.rotation.x = -lean * 0.72 + _nod if not stunned else 0.0
	var turn: float = sin(_time * 0.9) * 0.12
	var look: Vector2 = Vector2.INF
	_glance = maxf(_glance - delta, 0.0)
	if _flinch <= 0.0 and feels == FaceModel.Mood.PANIC:
		turn = sin(_time * 30.0) * 0.1
	elif _glare > 0.0 or _flinch > 0.0:
		var local: Vector3 = _chest.global_transform.affine_inverse() * _glare_at
		turn = clampf(atan2(-local.x, -local.z), -1.15, 1.15)
		look = Vector2(-signf(turn) * 0.8, -0.1)
	elif _gaze > 0.0:
		var spot: Vector3 = _chest.global_transform.affine_inverse() * _gaze_at
		turn = clampf(atan2(-spot.x, -spot.z), -1.5, 1.5)
		look = Vector2(-signf(turn) * 0.7, 0.0)
	elif _glance > 0.0:
		# Rowers see where they have been. Now and then one looks over the shoulder.
		turn = 1.3 if fmod(_time, 2.0) > 1.0 else -1.3
		look = Vector2(-signf(turn), 0.1)
	elif stroke < -0.6 and fmod(_time * 0.37, 1.0) < 0.012:
		_glance = 0.7
	elif feels == FaceModel.Mood.STRAIN:
		look = Vector2(0.0, 0.35)
	_head.rotation.y = lerp_angle(_head.rotation.y, turn, minf(delta * 11.0, 1.0))
	_head.rotation.z = sin(_time * 1.3) * 0.05 + sin(_time * 19.0 - 0.8) * _wobble * 0.3
	_face.animate(delta, look)


## Where a hand wants to be, from the waist, when it does not hold an oar.
func _hand_goal(
	state: int, side: float, walking: bool, carrying: bool, stunned: bool, feels: FaceModel.Mood
) -> Vector3:
	var beat: float = sin(_time * 12.0)
	if _toss > 0.0 or (falling and state == CrewMember.State.SEATED):
		return Vector3(side * (0.55 + 0.12 * beat), 0.95 + 0.1 * beat * side, -0.1)
	if _is_gasping():
		return Vector3(side * 0.4, 1.05 + 0.05 * sin(_time * 40.0), -0.08)
	if stunned:
		return Vector3(side * 0.62, 0.5 + beat * side * 0.08, -0.05)
	match state:
		CrewMember.State.SWIMMING:
			var round_trip: float = _time * 9.0 + (0.0 if side > 0.0 else PI)
			return Vector3(side * 0.42, 0.52 + sin(round_trip) * 0.3, -0.36 - cos(round_trip) * 0.2)
		CrewMember.State.CLIMBING:
			var pull: float = sin(_time * 13.0) * side
			return Vector3(side * 0.24, 0.72 + pull * 0.16, -0.34)
	return _standing_hand(side, walking, carrying, feels)


func _standing_hand(side: float, walking: bool, carrying: bool, feels: FaceModel.Mood) -> Vector3:
	var beat: float = sin(_time * 12.0)
	var at: Vector3 = Vector3(side * 0.42, -0.06 + sin(_time * 2.3) * 0.012, -0.08)
	if carrying:
		at = Vector3(side * 0.34, 1.02, -0.1)
	elif _cheer > 0.0:
		at = Vector3(side * (0.5 + beat * 0.05), 0.98 + absf(beat) * 0.1, -0.02)
	elif feels == FaceModel.Mood.PANIC:
		at = Vector3(side * 0.44, 0.6 + beat * 0.02, -0.24)
	elif feels == FaceModel.Mood.ANGRY:
		# Fists on the hips.
		at = Vector3(side * 0.42, 0.02, 0.0)
	elif feels == FaceModel.Mood.COLD:
		# Hugging itself.
		at = Vector3(side * -0.14, 0.2 + side * 0.03 + sin(_time * 21.0) * 0.012, -0.36)
	elif walking:
		at = Vector3(side * 0.42, 0.0, -beat * side * 0.3)
	return at


func _pose_leg(index: int, side: float, state: int, walking: bool, stunned: bool) -> void:
	var foot: Vector3 = Vector3(side * 0.15 * _width, 0.07 - STAND / SIZE, -0.03)
	var bend: Vector3 = Vector3(side * 0.2, 0.1, -1.0)
	match state:
		CrewMember.State.SEATED:
			# Feet stay against the board while the hips slide, so the knees do the work.
			foot = Vector3(side * 0.17 * _width, -0.03, -0.46 - _body.position.z / SIZE)
			bend = Vector3(side * 0.35, 1.0, -0.2)
		CrewMember.State.STANDING:
			if walking:
				var step: float = sin(_time * 12.0) * side
				foot += Vector3(0.0, maxf(cos(_time * 12.0) * side, 0.0) * 0.12, step * 0.24)
			elif stunned:
				foot.x *= 1.8
		CrewMember.State.SWIMMING:
			foot = Vector3(side * 0.16, 0.0, 0.12 + sin(_time * 11.0) * side * 0.16)
		CrewMember.State.CLIMBING:
			foot = Vector3(side * 0.22, 0.06 + sin(_time * 13.0) * side * 0.1, -0.12)
	_legs[index].solve(
		foot, bend, Basis(Vector3.RIGHT, 0.6 if state == CrewMember.State.SEATED else 0.0)
	)


## Puts both hands on a point in the world (the oar handle). along: the way the shaft runs, so
## the fingers close around it. Call after pose.
func hold(point: Vector3, along: Vector3 = Vector3.ZERO) -> void:
	if _arms.is_empty() or _lets_go():
		return
	var body: Vector3 = _body.global_transform.affine_inverse() * point
	if along != Vector3.ZERO:
		# The shoulders turn toward the hands.
		_chest.rotation.y = clampf(atan2(-body.x, -body.z - 0.35) * 0.55, -0.45, 0.45)
	var into: Transform3D = _chest.global_transform.affine_inverse()
	var local: Vector3 = into * point
	var shaft: Vector3 = Vector3.RIGHT
	if along != Vector3.ZERO:
		shaft = (into.basis * along).normalized()
		shaft = shaft if shaft.x > 0.0 else -shaft
	for index: int in 2:
		var side: float = -1.0 if index == 0 else 1.0
		var target: Vector3 = local + shaft * (side * GRIP)
		var from: Vector3 = target - _arms[index].position
		# Palm on the shaft, knuckles away from the body.
		var y: Vector3 = (-from.normalized()).lerp(Vector3.UP, 0.45)
		y = (y - shaft * y.dot(shaft)).normalized()
		var grip: Basis = Basis(shaft, y, shaft.cross(y))
		_hands[index] = target + y * 0.075
		_arms[index].solve(_hands[index], Vector3(side * 0.85, -0.55, 0.45), grip)


## Turns the head toward a point, as far as a neck allows (and then some). After pose.
func look_toward(point: Vector3) -> void:
	var local: Vector3 = _chest.global_transform.affine_inverse() * point
	var tremble: float = sin(_time * 30.0) * 0.06 if falling else 0.0
	var up: float = atan2(local.y - _head.position.y, Vector2(local.x, local.z).length())
	_head.rotation.y = clampf(atan2(-local.x, -local.z), -2.1, 2.1) + tremble
	_head.rotation.x = clampf(up, -0.3, NECK_UP)


## Throws water over the side with a bucket. Call after pose while it goes on, with false
## when it is over.
func bail(active: bool, delta: float) -> void:
	if not active:
		if _bucket != null:
			_bucket.visible = false
		return
	if _bucket == null:
		_bucket = CrewExtras.make_bucket()
		_body.add_child(_bucket)
	_bucket.visible = true
	_scoop = fmod(_scoop + delta * 1.9, 1.0)
	# Down into the water, up and out to the side.
	var up: float = smoothstep(0.1, 0.55, _scoop) * (1.0 - smoothstep(0.8, 1.0, _scoop))
	_chest.rotation.x = lerpf(-0.85, 0.1, up)
	_body.rotation.y = up * 0.9
	_bucket.position = Vector3(0.0, lerpf(0.12, 0.95, up), -0.62)
	_bucket.rotation = Vector3(-up * 1.5, 0.0, 0.0)
	hold(_body.to_global(_bucket.position + Vector3(0.0, 0.2, 0.0)))


## Sticks one arm out for a moment, in a direction of the world. 0 seconds takes it back.
func signal_way(way: Vector3, seconds: float = 0.9) -> void:
	_signal = seconds
	_signal_way = way
	_stretch_speed += 2.5


## The arm of signal_way. Call last, it wins over the oar.
func finish_pose(delta: float) -> void:
	if _scoop > 0.0 and (_bucket == null or not _bucket.visible):
		_scoop = 0.0
		_body.rotation.y = 0.0
	if _signal <= 0.0 or _arms.is_empty():
		return
	_signal -= delta
	var local: Vector3 = (_chest.global_transform.basis.inverse() * _signal_way).normalized()
	var index: int = 1 if local.x > 0.0 else 0
	var shake: float = sin(_time * 16.0) * 0.12
	var way: Vector3 = (local + Vector3(0.0, 0.25 + shake, 0.0)).normalized()
	_hands[index] = _arms[index].position + way * _arms[index].reach() * 0.95
	_arms[index].solve(_hands[index], Vector3.DOWN)


func _spring(delta: float) -> void:
	var rest: float = minf(delta, 0.05)
	_stretch_speed += (-_stretch * SPRING - _stretch_speed * DAMPING) * rest
	_stretch = clampf(_stretch + _stretch_speed * rest, -0.45, 0.45)
	# Breathing, so nobody stands like a statue while waiting.
	var tall: float = 1.0 + _stretch + sin(_time * 2.3) * 0.018
	_thin = lerpf(_thin, 1.0 if _is_gasping() else 0.0, minf(rest * 16.0, 1.0))
	tall += 0.22 * _thin
	var wide: float = (1.0 - FLINCH_THIN * _thin) / sqrt(1.0 + _stretch)
	_body.scale = Vector3(wide, tall, wide) * SIZE
