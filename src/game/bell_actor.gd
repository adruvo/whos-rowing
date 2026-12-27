class_name BellActor
extends TroubleActor
## The ice bells (TroubleBell): one hangs in a frame of ice beside every door of floes. The one that
## rings keeps its door shut, and goes still when the pole has opened it.

const HIGH: float = 4.6
const ICE: Color = Color("a9dcf0")
const BRASS: Color = Color("e2b04a")

## (y of the door, the bell that swings)
var _bells: Dictionary[int, Node3D] = {}
var _swing: float = 0.0
var _beat: float = 0.0


func spot() -> Vector3:
	var bell: Node3D = _bells.get(_key(now.place.y))
	return bell.global_position if bell != null else place()


func _build() -> void:
	for gate: Vector4 in stage.river.floe_gates:
		var frame: Node3D = MeshKit.kept(["bell frame"], BellActor.frame)
		add_child(frame)
		var side: float = -1.0 if gate.y > 0.0 else 1.0
		var x: float = (
			stage.river.center_at(gate.x) + side * (stage.river.half_width_at(gate.x) + 0.2)
		)
		frame.position = RiverScenery.to_world(stage.river, Vector2(x, gate.x + 1.0), -0.1)
		var bell: Node3D = MeshKit.kept(["bell"], BellActor.bell)
		frame.add_child(bell)
		bell.position.y = HIGH - 0.35
		_bells[_key(gate.x)] = bell


static func _key(y: float) -> int:
	return roundi(y)


func hear(beat: Trouble.Beat, _who: int, by: int, _at: Vector2) -> void:
	if beat == Trouble.Beat.HERE:
		_swing = 1.0
		_beat = 0.0
	elif beat == Trouble.Beat.HIT and by >= 0:
		sounded.emit(&"thunk_big", 0.12)
		chipped.emit(on_water(now.place, 0.4), 0.8)
	elif beat == Trouble.Beat.MOVES:
		sounded.emit(&"splash_big", 0.1)
		chipped.emit(on_water(now.place, 0.4), 1.4)
		splashed.emit(on_water(now.place), 1.2)


func _play(delta: float) -> void:
	var is_ringing: bool = now.phase == TroubleRecord.Phase.HERE
	_swing = move_toward(_swing, 1.0 if is_ringing else 0.0, delta * 0.7)
	_beat -= delta
	if is_ringing and _beat <= 0.0:
		_beat = 1.6
		sounded.emit(&"church", 0.03)
	for key: int in _bells:
		var wide: float = _swing if key == _key(now.place.y) else 0.0
		_bells[key].rotation.x = 0.7 * wide * sin(_time * 3.9)


## Two legs of ice, a beam and a cap of snow.
static func frame(tool: SurfaceTool) -> void:
	for side: float in [-1.0, 1.0]:
		var lean: Basis = Basis(Vector3.BACK, side * 0.1)
		MeshKit.prism_along(
			tool, Vector3(side * 1.05, -0.8, 0.0), lean, Vector2(0.24, 0.16), HIGH + 0.9, ICE
		)
		MeshKit.blob(tool, Vector3(side * 1.05, 0.0, 0.0), Vector3(0.6, 0.3, 0.6), Color("eef8fb"))
	MeshKit.box(tool, Vector3(0.0, HIGH, 0.0), Vector3(1.7, 0.24, 0.26), ICE.darkened(0.12))
	MeshKit.blob(tool, Vector3(0.0, HIGH + 0.18, 0.0), Vector3(0.95, 0.16, 0.26), Color("eef8fb"))


## It hangs from its origin.
static func bell(tool: SurfaceTool) -> void:
	var brass: Color = MeshKit.glossy(BRASS, 0.9)
	CrewBody.lathe(
		tool,
		Vector3(0.0, -1.5, 0.0),
		[
			Vector2(0.0, 0.72),
			Vector2(0.12, 0.7),
			Vector2(0.35, 0.52),
			Vector2(0.95, 0.42),
			Vector2(1.2, 0.3),
			Vector2(1.32, 0.0)
		],
		[brass.darkened(0.15), brass, brass, brass.lightened(0.1)],
		1.0,
		Basis.IDENTITY,
		20
	)
	MeshKit.prism(tool, Vector3(0.0, -0.22, 0.0), 0.07, 0.07, 0.24, 8, Color("59636f"))
	MeshKit.blob(tool, Vector3(0.0, -1.55, 0.0), Vector3(0.17, 0.2, 0.17), Color("59636f"))
