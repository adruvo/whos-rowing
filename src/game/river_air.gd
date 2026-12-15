class_name RiverAir
extends Node3D
## Sky, light and fog. Every river has its own time of day: a bright morning on Mellow Creek,
## dusk in the marsh, hot afternoon in the gorge, a cool grey sky over Thunder Falls, low
## winter sun on Icebell Inlet and golden autumn evening on Corkscrew Run. Inside a fog bank
## the picture closes in, except for the rower who holds the wisp: they keep seeing the stumps, and
## have to tell the others.

## Distances from the camera where the fog starts and where it is solid.
const CLEAR: Vector2 = Vector2(55.0, 330.0)
const BLIND: Vector2 = Vector2(13.0, 22.5)
const SIGHT: Vector2 = Vector2(17.0, 78.0)
const CLEAR_DENSITY: float = 0.55
## The fog rolls in this many meters before the first stump can matter.
const LEAD: float = 8.0
const CLOSE_SPEED: float = 0.9
## Per river: sun, sun strength, sun height, ambient light, its strength, fog, contrast.
const LIGHTS: Array[Dictionary] = [
	{"sun": "ffedc4", "power": 0.72, "pitch": -48.0, "ambient": "dfe6f5", "fill": 0.4},
	{"sun": "ffc7a0", "power": 0.42, "pitch": -34.0, "ambient": "a9b4e6", "fill": 0.5},
	{"sun": "ffdcab", "power": 0.74, "pitch": -40.0, "ambient": "e6dcea", "fill": 0.4},
	{"sun": "eef2f6", "power": 0.62, "pitch": -54.0, "ambient": "c6d6ea", "fill": 0.46},
	{"sun": "f5f7ff", "power": 0.66, "pitch": -30.0, "ambient": "d6e3f4", "fill": 0.5},
	{"sun": "ffcf8a", "power": 0.8, "pitch": -30.0, "ambient": "f0dcc6", "fill": 0.42},
]

var environment: Environment = Environment.new()
var backdrop: FogBackdrop = FogBackdrop.new()

var _sky: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
var _sun: DirectionalLight3D = DirectionalLight3D.new()
var _river: River
var _fog: float = 0.0
var _sight: float = 0.0
var _level: float = 0.0
var _clear_color: Color = Color.WHITE
var _fog_color: Color = Color.WHITE


func _init() -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	var sky: Sky = Sky.new()
	sky.sky_material = _sky
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_curve = 1.0
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.06
	environment.adjustment_saturation = 1.05
	world.environment = environment
	add_child(world)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 60.0
	add_child(_sun)
	add_child(backdrop)


func setup(river: River, palette: PackedColorArray) -> void:
	_river = river
	var light: Dictionary = LIGHTS[clampi(river.river_index, 0, LIGHTS.size() - 1)]
	var pitch: float = light["pitch"]
	_sun.rotation_degrees = Vector3(pitch, 38.0, 0.0)
	_sun.light_energy = light["power"]
	_sun.light_color = _color(light, "sun")
	environment.ambient_light_color = _color(light, "ambient")
	environment.ambient_light_energy = light["fill"]
	var sky: Color = palette[8]
	_clear_color = sky.lerp(Color.WHITE, 0.15)
	_fog_color = FogBackdrop.FOG
	_level = 0.0
	_sky.sky_top_color = sky.darkened(0.25)
	_sky.sky_horizon_color = sky.lerp(Color.WHITE, 0.4)
	_sky.ground_bottom_color = palette[0]
	_sky.ground_horizon_color = sky.lerp(Color.WHITE, 0.3)
	_fog = 0.0
	_sight = 0.0
	_apply()


## 0 in clear air, 1 in the middle of a fog bank.
func fog_amount() -> float:
	return _fog


## 1 for the rower who sees through the fog.
func sight() -> float:
	return _sight


## slot: the seat of the player at this screen, -1 for nobody (menu). perched: that player
## stands in the lookout perch and sees like the wisp's rower.
func update(snapshot: LegSnapshot, slot: int, delta: float, perched: bool = false) -> void:
	if _river == null or _river.fogs.is_empty():
		return
	var y: float = snapshot.boat_position.y
	var near: bool = false
	for bank: Vector2 in _river.fogs:
		near = near or (y > bank.x - LEAD and y < bank.y)
	var sees: bool = (snapshot.wisp_seat >= 0 and snapshot.wisp_seat == slot) or perched
	_fog = move_toward(_fog, 1.0 if near else 0.0, delta * CLOSE_SPEED)
	_sight = move_toward(_sight, 1.0 if sees else 0.0, delta * CLOSE_SPEED * 1.6)
	_level = RiverScenery.surface_height(_river, y)
	_apply()


func _apply() -> void:
	var thick: float = smoothstep(0.0, 1.0, _fog)
	var reach: Vector2 = BLIND.lerp(SIGHT, smoothstep(0.0, 1.0, _sight))
	# Distances shrink evenly for the eye when their inverse is blended.
	environment.fog_depth_begin = 1.0 / lerpf(1.0 / CLEAR.x, 1.0 / reach.x, thick)
	environment.fog_depth_end = 1.0 / lerpf(1.0 / CLEAR.y, 1.0 / reach.y, thick)
	environment.fog_density = lerpf(CLEAR_DENSITY, 1.0, thick)
	environment.fog_light_color = _clear_color.lerp(_fog_color, thick)
	environment.fog_sky_affect = thick
	backdrop.update(thick, environment.fog_depth_end, _level)


static func _color(light: Dictionary, key: String) -> Color:
	var hex: String = light[key]
	return Color(hex)
