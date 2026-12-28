class_name VisitorActor
extends TroubleActor
## Plays a visitor of the open river (TroubleVisitor): one puppet (VisitorKit) in or on the thing it
## travels with (VisitorProps). What they do while they wait, how they thank and how they sulk is
## theirs alone.

const LEAVE: float = 5.0
const COINS: int = 9
## What each of them is heard with when the boat comes near.
const VOICES: Array[StringName] = [
	&"moo",
	&"horn",
	&"troll_chord",
	&"clack",
	&"clack",
	&"growl",
	&"monster",
	&"snore",
	&"clack",
	&"whistle",
	&"snore",
	&"choir",
	&"peep",
	&"quack_giant",
]

var _who: int = 0
var _craft: Node3D = Node3D.new()
var _guest: Puppet
## The part that moves: a receiver, a door, a lamp. Null for most.
var _part: Node3D
var _coins: Array[Node3D] = []
var _cheer: float = 0.0
var _from: Vector3 = Vector3.ZERO


func spot() -> Vector3:
	return _guest.head.global_position


func look() -> Vector3:
	return -_guest.head.global_basis.z.normalized()


func bodies() -> PackedVector3Array:
	return PackedVector3Array([spot(), _craft.global_position + Vector3.UP * 0.5])


func _build() -> void:
	_who = clampi(now.count, 0, VisitorDefs.count() - 1)
	add_child(_craft)
	_craft.scale = Vector3.ONE * VisitorProps.SIZES[_who]
	_craft.add_child(MeshKit.kept(["visitor craft", _who], VisitorProps.build.bind(_who)))
	_guest = VisitorKit.puppet(_who)
	_craft.add_child(_guest)
	_guest.position = VisitorProps.SEATS[_who]
	match _who:
		VisitorDefs.Who.PHONE:
			_part = MeshKit.kept(["visitor receiver"], VisitorProps.receiver)
			_part.position = Vector3(0.0, 1.36, -0.02)
		VisitorDefs.Who.PENGUIN:
			_part = MeshKit.kept(["visitor door"], VisitorProps.door)
			_part.position = Vector3(-0.57, 0.0, -0.42)
			_part.rotation.y = 1.9
		VisitorDefs.Who.LIGHTHOUSE:
			_part = WonderKit.lit(_lamp(), 2.4)
			_part.position = Vector3(0.0, 2.28, 0.1)
			_part.visible = false
		VisitorDefs.Who.BEAR:
			# On its back, with the belly to the sun.
			_guest.rotation = Vector3(1.15, 0.0, 0.0)
			_guest.position = Vector3(0.0, 0.12, 0.45)
		VisitorDefs.Who.SHARK:
			_guest.visible = false
	if _part != null:
		_craft.add_child(_part)
	if VisitorDefs.gift(_who) == VisitorDefs.Gift.COINS:
		for index: int in COINS:
			var coin: Node3D = MeshKit.kept(["visitor coin"], _coin, false)
			add_child(coin)
			coin.visible = false
			_coins.append(coin)


static func _lamp() -> SurfaceTool:
	var tool: SurfaceTool = MeshKit.begin()
	MeshKit.blob(tool, Vector3.ZERO, Vector3.ONE * 0.19, Color("fff1b0"), Basis(), 12, 8)
	return tool


static func _coin(tool: SurfaceTool) -> void:
	MeshKit.prism(tool, Vector3.ZERO, 0.13, 0.13, 0.035, 12, MeshKit.glossy(Color("f2c033"), 0.95))


func hear(beat: Trouble.Beat, _who_of: int, _by: int, _at: Vector2) -> void:
	match beat:
		Trouble.Beat.HERE:
			sounded.emit(VOICES[_who], 0.05)
		Trouble.Beat.HIT:
			_cheer = 1.0
			_guest.kick(-0.3)
		Trouble.Beat.MOVES:
			_guest.kick(0.3)


func _play(delta: float) -> void:
	_cheer = maxf(_cheer - delta * 1.6, 0.0)
	var lift: float = 0.05 * sin(_time * 1.7)
	if now.phase < TroubleRecord.Phase.BEATEN:
		_craft.position = on_water(now.place, lift)
		_from = _craft.position
	else:
		_leave(lift)
	# Everybody looks at the boat that comes.
	var to: Vector3 = stage.middle() - _craft.position
	var yaw: float = atan2(-to.x, -to.z)
	_craft.rotation.y = lerp_angle(_craft.rotation.y, yaw, minf(delta * 2.5, 1.0))
	_craft.rotation.z = 0.05 * sin(_time * 1.3)
	_craft.rotation.x = 0.04 * sin(_time * 1.9)
	if _who != VisitorDefs.Who.BEAR:
		_guest.look_at_point(stage.middle())
	_guest.rest_hands()
	_guest.lean = Vector2.ZERO
	if now.phase == TroubleRecord.Phase.PLEASED or now.phase == TroubleRecord.Phase.BEATEN:
		_be_glad()
	elif now.phase == TroubleRecord.Phase.WON:
		_sulk()
	else:
		_wait(delta)
	_guest.animate(delta)


func _wait(delta: float) -> void:
	var beat: float = sin(_time * 7.0)
	_guest.mood = FaceModel.Mood.HAPPY
	match _who:
		VisitorDefs.Who.MOOSE, VisitorDefs.Who.LIGHTHOUSE:
			_guest.mood = FaceModel.Mood.SLEEPY
			_guest.look_at_point(Vector3.INF)
		VisitorDefs.Who.BEAR:
			_guest.mood = FaceModel.Mood.SLEEPY
			_guest.look_at_point(Vector3.INF)
			_guest.hands[0] = Vector3(-0.18, 0.45, -0.36)
			_guest.hands[1] = Vector3(0.18, 0.45, -0.36)
			if fmod(_time, 2.6) < delta and now.phase == TroubleRecord.Phase.HERE:
				sounded.emit(&"snore", 0.08)
		VisitorDefs.Who.ADMIRAL:
			_guest.hands[1] = Vector3(0.28, 1.02, -0.28)
		VisitorDefs.Who.PIANO:
			_guest.rotation.y = 0.0
			_guest.hands[0] = Vector3(-0.3, 0.32 + 0.05 * beat, -0.42)
			_guest.hands[1] = Vector3(0.3, 0.32 - 0.05 * beat, -0.42)
			if fmod(_time, 1.9) < delta and now.phase == TroubleRecord.Phase.HERE:
				sounded.emit(&"troll_chord", 0.25)
		VisitorDefs.Who.GRANNY:
			_guest.mood = FaceModel.Mood.STRAIN
			_guest.look_at_point(_guest.to_global(Vector3(0.0, 0.3, -0.6)))
			_guest.hands[0] = Vector3(-0.1, 0.46 + 0.03 * beat, -0.42)
			_guest.hands[1] = Vector3(0.1, 0.46 - 0.03 * beat, -0.42)
		VisitorDefs.Who.PHONE:
			_guest.mood = FaceModel.Mood.ANGRY
			var rings: float = 1.0 if fmod(_time, 1.5) < 0.8 else 0.0
			_part.rotation.z = 0.25 * rings * sin(_time * 40.0)
			_part.position.y = 1.36 + 0.03 * rings * absf(sin(_time * 34.0))
			if fmod(_time, 1.5) < delta and now.phase == TroubleRecord.Phase.HERE:
				sounded.emit(&"whistle", 0.02)
		VisitorDefs.Who.SHEEP, VisitorDefs.Who.MACHINE:
			_guest.hands[0] = Vector3(-0.3, 0.55 + 0.1 * beat, -0.4)
			_guest.hands[1] = Vector3(0.3, 0.55 - 0.1 * beat, -0.4)
		VisitorDefs.Who.TORTOISE:
			_guest.mood = FaceModel.Mood.STRAIN
			_guest.hands[0] = Vector3(-0.6, 0.2 + 0.2 * beat, -0.2)
			_guest.hands[1] = Vector3(0.6, 0.2 - 0.2 * beat, -0.2)
		VisitorDefs.Who.DIVA:
			_guest.mood = FaceModel.Mood.CHEER
			_guest.hands[0] = Vector3(-0.62, 0.9 + 0.12 * sin(_time * 1.6), -0.2)
			_guest.hands[1] = Vector3(0.62, 0.9 - 0.12 * sin(_time * 1.6), -0.2)
		VisitorDefs.Who.PENGUIN:
			_guest.mood = FaceModel.Mood.OOPS
			_part.rotation.y = 1.9 + 0.12 * sin(_time * 2.2)
		VisitorDefs.Who.SHARK:
			# Around and around, as they do.
			_craft.position += Vector3(cos(_time * 1.6), 0.0, sin(_time * 1.6)) * 0.6
	if _cheer > 0.0:
		_wave_hands(0.8)


func _wave_hands(high: float) -> void:
	var beat: float = 0.12 * sin(_time * 14.0)
	var up: float = VisitorKit.BUILDS[_who].x + 0.2 * high
	_guest.hands[0] = Vector3(-0.55, up + beat, -0.05)
	_guest.hands[1] = Vector3(0.55, up - beat, -0.05)


func _be_glad() -> void:
	if cue(&"glad", 0.0):
		_guest.kick(-0.5)
		splashed.emit(_craft.position, 0.8)
		sounded.emit(_thanks(), 0.05)
	_guest.mood = FaceModel.Mood.CHEER
	_wave_hands(1.0)
	match _who:
		VisitorDefs.Who.SHARK:
			# It comes up, and it is no shark.
			_guest.visible = true
			_guest.mood = FaceModel.Mood.OOPS
			_guest.position.y = lerpf(-0.62, -0.08, smoothstep(0.0, 0.5, age))
		VisitorDefs.Who.BEAR:
			_guest.mood = FaceModel.Mood.SLEEPY
		VisitorDefs.Who.PHONE:
			_part.position = Vector3(0.62, 1.5 + 0.1 * sin(_time * 5.0), -0.5)
			_part.rotation.z = 1.1
		VisitorDefs.Who.PENGUIN:
			_part.rotation.y = lerpf(1.9, 0.0, smoothstep(0.7, 1.2, age))
		VisitorDefs.Who.LIGHTHOUSE:
			_part.visible = true
			_part.scale = Vector3.ONE * (1.0 + 0.15 * sin(_time * 6.0))
	for index: int in _coins.size():
		var flies: float = clampf((age - 0.07 * float(index)) / 0.9, 0.0, 1.0)
		var coin: Node3D = _coins[index]
		coin.visible = flies > 0.0 and flies < 1.0
		var aim: Vector3 = stage.middle() + Vector3(0.5 * sin(float(index) * 2.4), -0.5, 0.0)
		coin.position = spot().lerp(aim, flies) + Vector3.UP * 5.6 * flies * (1.0 - flies)
		coin.rotation = Vector3(age * 9.0, float(index), 0.0)


func _thanks() -> StringName:
	match _who:
		VisitorDefs.Who.SHARK, VisitorDefs.Who.BIG_DUCK:
			return &"quack_giant"
		VisitorDefs.Who.MACHINE, VisitorDefs.Who.PHONE:
			return &"chain"
		VisitorDefs.Who.BEAR:
			return &"snore"
		VisitorDefs.Who.DIVA:
			return &"choir"
	return &"laugh"


func _sulk() -> void:
	if cue(&"sulk", 0.0):
		_guest.kick(0.5)
		sounded.emit(&"sad" if _who == VisitorDefs.Who.DIVA else &"gulp", 0.1)
	_guest.mood = FaceModel.Mood.ANGRY
	match _who:
		VisitorDefs.Who.DIVA:
			_guest.mood = FaceModel.Mood.DIZZY
			_guest.rotation.z = 1.3 * smoothstep(0.2, 0.9, age)
		VisitorDefs.Who.SHARK:
			_guest.mood = FaceModel.Mood.HAPPY
		VisitorDefs.Who.LIGHTHOUSE, VisitorDefs.Who.BEAR, VisitorDefs.Who.MOOSE:
			_guest.mood = FaceModel.Mood.SLEEPY
		VisitorDefs.Who.SHEEP:
			_guest.mood = FaceModel.Mood.STRAIN
			_guest.lean = Vector2(0.5 + 0.2 * sin(_time * 12.0), 0.0)


## Down the river, slower than the boat.
func _leave(lift: float) -> void:
	outlasts = LEAVE
	var at: Vector2 = Vector2(_from.x, -_from.z)
	at.y += age * 0.8
	_craft.position = on_water(at, lift)
