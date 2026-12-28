class_name CustomsActor
extends TroubleActor
## The inspector of the river customs (TroubleCustoms). He writes in his book, turns around, lifts
## the
## telescope and stares. The lamp over him is green while everybody may move and red while nobody
## may.

const SIZE: float = 1.3
const GREEN: Color = Color("4fd67a")
const AMBER: Color = Color("ffc23d")
const RED: Color = Color("ff4a3d")
const AWAY: float = 4.0

var _launch: Node3D
var _man: Puppet
var _scope: Node3D
var _book: Node3D
var _lamp: MeshInstance3D
var _glass: StandardMaterial3D = StandardMaterial3D.new()
var _crate: CrateModel
var _turn: float = 0.0
var _shock: float = 0.0


func spot() -> Vector3:
	return _launch.global_position + Vector3.UP * 1.9


func bodies() -> PackedVector3Array:
	return PackedVector3Array(
		[_man.to_global(Vector3(0.0, 1.2, 0.0)), _man.to_global(Vector3(0.0, 0.4, 0.0))]
	)


func _build() -> void:
	_launch = Node3D.new()
	_launch.scale = Vector3.ONE * SIZE
	add_child(_launch)
	_launch.add_child(MeshKit.kept(["customs launch"], CustomsKit.launch))
	_man = CustomsKit.inspector()
	_man.position = Vector3(0.0, CustomsKit.DECK, 0.1)
	_launch.add_child(_man)
	_scope = MeshKit.kept(["customs telescope"], CustomsKit.telescope)
	_launch.add_child(_scope)
	_book = MeshKit.kept(["customs book"], CustomsKit.book)
	_launch.add_child(_book)
	_lamp = MeshInstance3D.new()
	var bulb: SphereMesh = SphereMesh.new()
	bulb.radius = 0.34
	bulb.height = 0.68
	bulb.radial_segments = 16
	bulb.rings = 8
	_lamp.mesh = bulb
	_glass.emission_enabled = true
	_glass.disable_fog = true
	_lamp.material_override = _glass
	_lamp.position = Vector3(0.0, 2.6, 1.15)
	_launch.add_child(_lamp)


func hear(beat: Trouble.Beat, _who: int, _by: int, _at: Vector2) -> void:
	match beat:
		Trouble.Beat.HERE:
			sounded.emit(&"haddock_horn", 0.0)
		Trouble.Beat.MOVES:
			sounded.emit(&"whistle", 0.0)
		Trouble.Beat.SLIP:
			_shock = 1.0
			_man.kick(0.5)
		Trouble.Beat.HELP:
			_man.kick(-0.3)
			sounded.emit(&"relief", 0.05)


func _play(delta: float) -> void:
	_shock = move_toward(_shock, 0.0, delta * 0.8)
	var at: Vector3 = on_water(now.place)
	if now.is_over():
		at += Vector3(now.side(), 0.0, -1.2) * age * AWAY
		at.y = on_water(Vector2(at.x, now.place.y)).y
	_launch.position = at
	_launch.rotation = Vector3(0.03 * sin(_time * 1.9), -now.way, 0.04 * sin(_time * 1.6))
	var stares: bool = now.phase == TroubleRecord.Phase.BUSY
	_turn = move_toward(_turn, 1.0 if stares else 0.0, delta * 2.6)
	var shine: Color = GREEN
	if stares:
		shine = RED if now.progress >= 1.0 else AMBER
	_glass.albedo_color = shine
	_glass.emission = shine
	_glass.emission_energy_multiplier = 0.8
	# He stands with his back to them while he writes.
	var to: Vector3 = stage.middle() - _man.global_position
	var there: float = atan2(-to.x, -to.z) - _launch.rotation.y
	_man.rotation.y = lerp_angle(0.35 * sin(_time * 0.7), there, smoothstep(0.0, 1.0, _turn))
	if now.phase == TroubleRecord.Phase.WON:
		_take_it_away()
	elif _turn > 0.35:
		_stare()
	else:
		_write()
	_man.animate(delta)


func _write() -> void:
	_scope.visible = false
	_book.visible = true
	_man.mood = FaceModel.Mood.HAPPY if now.is_over() else FaceModel.Mood.HOLD
	_man.look_at_point(_man.to_global(Vector3(0.0, 0.7, -1.0)))
	_man.hands[0] = Vector3(-0.16, 0.72, -0.42)
	_man.hands[1] = Vector3(0.1 + 0.05 * sin(_time * 9.0), 0.86, -0.4)
	_book.global_transform = (
		_man.global_transform * Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(-0.02, 0.76, -0.46))
	)


func _stare() -> void:
	_book.visible = false
	_scope.visible = true
	_man.mood = FaceModel.Mood.ANGRY if _shock > 0.0 else FaceModel.Mood.STRAIN
	_man.look_at_point(stage.middle())
	var eye: Vector3 = Vector3(0.12, CustomsKit.HEAD_Y + 0.04, -0.33)
	_man.hands[0] = Vector3(-0.02, CustomsKit.HEAD_Y - 0.1, -0.62)
	_man.hands[1] = Vector3(0.18, CustomsKit.HEAD_Y - 0.08, -0.42)
	if _shock > 0.4:
		# One finger up: that was one.
		_man.hands[0] = Vector3(-0.42, CustomsKit.HEAD_Y + 0.4, -0.2)
	_scope.global_transform = _man.global_transform * Transform3D(Basis(Vector3.RIGHT, 0.12), eye)


func _take_it_away() -> void:
	outlasts = 3.0
	_scope.visible = false
	_book.visible = false
	_man.mood = FaceModel.Mood.CHEER
	_man.hands[0] = Vector3(-0.34, 0.95, -0.42)
	_man.hands[1] = Vector3(0.34, 0.95, -0.42)
	if _crate == null and now.goods >= 0:
		_crate = make_crate(now.goods)
	if _crate != null:
		_crate.global_transform = (
			_man.global_transform
			* Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.85), Vector3(0.0, 0.75, -0.72))
		)
