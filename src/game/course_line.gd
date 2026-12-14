class_name CourseLine
extends Node3D
## The way the boat is heading, drawn as arrows on the water in front of the bow. They
## turn red from the spot where it would hit something.

const CLEAR: Color = Color("fff9ec")
const DANGER: Color = Color("ff4b33")
const SMOOTHING: float = 5.0
const LIFT: float = 0.16

var course: BoatCourse = BoatCourse.new()

var _arrows: Array[MeshInstance3D] = []
var _paints: Array[StandardMaterial3D] = []
var _turn: float = 0.0
var _alpha: float = 0.0


func _ready() -> void:
	for index: int in BoatCourse.POINTS:
		var tool: SurfaceTool = MeshKit.begin()
		var size: float = lerpf(0.62, 0.4, float(index) / float(BoatCourse.POINTS))
		for side: float in [-1.0, 1.0]:
			MeshKit.quad(
				tool,
				Vector3(0.0, 0.0, -size * 0.75),
				Vector3(side * size, 0.0, size * 0.35),
				Vector3(side * size, 0.0, size * 0.95),
				Vector3(0.0, 0.0, -size * 0.1),
				Color.WHITE,
				Vector3.UP
			)
		var paint: StandardMaterial3D = StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.disable_fog = true
		var arrow: MeshInstance3D = MeshInstance3D.new()
		arrow.mesh = tool.commit()
		arrow.material_override = paint
		arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(arrow)
		_arrows.append(arrow)
		_paints.append(paint)


func follow(river: River, snapshot: LegSnapshot, sight: float, delta: float) -> void:
	var sailing: bool = snapshot.phase == LegSim.Phase.RIVER and snapshot.air_ticks == 0
	_alpha = move_toward(_alpha, 1.0 if sailing else 0.0, delta * 3.0)
	visible = _alpha > 0.01
	if not visible:
		return
	_turn = lerpf(_turn, snapshot.boat_turn, minf(delta * SMOOTHING, 1.0))
	course.predict(
		river, snapshot.boat_position, snapshot.boat_velocity, snapshot.boat_heading, _turn, sight
	)
	for index: int in _arrows.size():
		var point: Vector2 = course.points[index]
		_arrows[index].position = RiverScenery.to_world(river, point, LIFT)
		_arrows[index].rotation.y = -course.headings[index]
		var bad: bool = course.hit >= 0 and index >= course.hit
		var strength: float = 0.95 if bad else lerpf(0.75, 0.25, float(index) / 7.0)
		_paints[index].albedo_color = Color(DANGER if bad else CLEAR, strength * _alpha)
