class_name RiverAir
extends Node3D
## Sky, light and fog. Every river has its own time of day: a bright morning on Mellow Creek,
## dusk in the marsh, hot afternoon in the gorge, a cool grey sky over Thunder Falls, low
## winter sun on Icebell Inlet and a spring morning among cherry trees on Corkscrew Run. In a fog
## bank the picture closes in, except for the rower who holds the wisp: they keep seeing the
## stumps, and have to tell the others.

## Distances from the camera where the fog starts and where it is solid.
const CLEAR: Vector2 = Vector2(24.0, 300.0)
const BLIND: Vector2 = Vector2(13.0, 22.5)
const SIGHT: Vector2 = Vector2(17.0, 78.0)
## The fog rolls in this many meters before the first stump can matter.
const LEAD: float = 8.0
const CLOSE_SPEED: float = 0.9
## In a cave (RiverFork): how far one sees without and with the lantern at the bow, the colour of
## the dark and what is left of the sun and of the light of the sky.
const DARK: Vector2 = Vector2(12.5, 21.0)
const LIT: Vector2 = Vector2(17.0, 46.0)
const DARKNESS: Color = Color("0d1020")
const DARK_SUN: float = 0.06
const DARK_FILL: float = 0.2
## Under the open sky a night is deep blue, not black: it hides as much as a cave, and the trees
## and the ice stand before it.
const NIGHT_AIR: Color = Color("2b466b")
const NIGHT_SUN: float = 0.22
const NIGHT_FILL: float = 0.5
## Compatibility adds the sun in display colors on top of the light of the sky: what is lit burns
## out and what is in the shade goes black, and the strength of the sky does nothing there. Less
## sun and an even light in the colors of the sky bring it near Forward+.
const PLAIN_SUN: float = 0.45
const PLAIN_SKY: float = 2.1
const SKY: Shader = preload("res://src/game/sky.gdshader")
## Per river: the sun (color, strength, height, side), the sky (top, horizon, the far hills),
## clouds, how sharp the hills are, light from the sky, haze (color, strength) and the light
## that edges things from behind.
const LIGHTS: Array[Dictionary] = [
	{
		"sun": "fff0cf",
		"power": 1.55,
		"pitch": -44.0,
		"yaw": 58.0,
		"top": "3f9be0",
		"horizon": "d6f0f4",
		"ridge": "5d9a86",
		"clouds": 0.6,
		"peaks": 0.15,
		"fill": 0.85,
		"haze": "c4e6ee",
		"thick": 0.62,
		"rim": "bfe6ff",
		"stars": 0.0,
	},
	{
		"sun": "ffb890",
		"power": 1.7,
		"pitch": -24.0,
		"yaw": 66.0,
		"top": "39406f",
		"horizon": "eaa9a6",
		"ridge": "5a4f7e",
		"clouds": 0.55,
		"peaks": 0.1,
		"fill": 1.7,
		"haze": "9c86b4",
		"thick": 0.8,
		"rim": "ffb9c4",
		"stars": 0.6,
	},
	{
		"sun": "ffd49a",
		"power": 1.75,
		"pitch": -36.0,
		"yaw": -60.0,
		"top": "4f93c4",
		"horizon": "ffe2b8",
		"ridge": "b8674a",
		"clouds": 0.25,
		"peaks": 0.6,
		"fill": 0.8,
		"haze": "f4cfa0",
		"thick": 0.7,
		"rim": "ffe0b0",
		"stars": 0.0,
	},
	{
		"sun": "f3f4f2",
		"power": 1.15,
		"pitch": -50.0,
		"yaw": 52.0,
		"top": "5f7f9c",
		"horizon": "cbdbe4",
		"ridge": "4a6470",
		"clouds": 0.95,
		"peaks": 1.0,
		"fill": 1.0,
		"haze": "b3c9d6",
		"thick": 0.86,
		"rim": "d8ecff",
		"stars": 0.0,
	},
	{
		"sun": "ffdcb0",
		"power": 1.35,
		"pitch": -23.0,
		"yaw": 64.0,
		"top": "4a83c4",
		"horizon": "ffe6d0",
		"ridge": "8ba6c8",
		"clouds": 0.35,
		"peaks": 0.95,
		"fill": 0.78,
		"haze": "cfdcec",
		"thick": 0.72,
		"rim": "ffe9d2",
		"stars": 0.0,
	},
	{
		"sun": "fff0dc",
		"power": 1.5,
		"pitch": -33.0,
		"yaw": -56.0,
		"top": "4fa9c8",
		"horizon": "ffe0e4",
		"ridge": "86a3b4",
		"clouds": 0.45,
		"peaks": 0.5,
		"fill": 0.95,
		"haze": "f2d8e0",
		"thick": 0.66,
		"rim": "ffe4ec",
		"stars": 0.0,
	},
]

## Legs that come later in the day than the rest of their river, because what one remembers of them
## gives light (LegWonders): only what differs.
const LATE: Dictionary[String, Dictionary] = {
	"lanterns":
	{
		"sun": "ff9d86",
		"power": 1.3,
		"top": "1d2450",
		"horizon": "b5708c",
		"ridge": "3d3763",
		"haze": "6f5f94",
		"stars": 1.0,
	},
	"aurora":
	{
		"sun": "b4ccff",
		"power": 1.0,
		"top": "0b1a3c",
		"horizon": "3b6794",
		"ridge": "24416b",
		"clouds": 0.1,
		"fill": 1.75,
		"haze": "41648f",
		"thick": 0.66,
		"rim": "8ff0d0",
		"stars": 1.0,
	},
	"fireworks":
	{
		"sun": "b3a8ff",
		"power": 1.25,
		"top": "0f1745",
		"horizon": "8a5a8c",
		"ridge": "2e2750",
		"clouds": 0.15,
		"fill": 2.9,
		"haze": "584a7c",
		"rim": "ffb890",
		"stars": 1.0,
	},
}

## At full strength the shadows of a night were black holes in the water.
const NIGHT_SHADOW: float = 0.68

var environment: Environment = Environment.new()
var backdrop: FogBackdrop = FogBackdrop.new()

var _sky: ShaderMaterial = ShaderMaterial.new()
var _sun: DirectionalLight3D = DirectionalLight3D.new()
var _river: River
var _fog: float = 0.0
var _sight: float = 0.0
## 0 under the sky, 1 in a cave.
var _gloom: float = 0.0
## How dark the sky of the shaders is by now, and what it is under the open one.
var _told_dark: float = 0.0
var _rim: Color = Color.WHITE
var _glint: Color = Color.WHITE
var _sun_power: float = 1.0
var _fill: float = 1.0
var _level: float = 0.0
var _haze: float = 0.7
var _clear_color: Color = Color.WHITE
var _fog_color: Color = Color.WHITE


func _init() -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	var sky: Sky = Sky.new()
	_sky.shader = SKY
	_sky.set_shader_parameter("foam_map", Look.FOAM)
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.12
	environment.tonemap_white = 6.0
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 1.22
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 1.05
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	environment.ssao_radius = 1.1
	environment.ssao_intensity = 2.2
	environment.ssao_power = 1.4
	environment.ssao_light_affect = 0.12
	world.environment = environment
	add_child(world)
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.4
	_sun.shadow_bias = 0.05
	_sun.shadow_normal_bias = 1.4
	_sun.directional_shadow_fade_start = 0.75
	add_child(_sun)
	add_child(backdrop)


## What a graphics level (Look.Level) switches here.
func apply_quality() -> void:
	var low: bool = Look.level == Look.Level.LOW
	var high: bool = Look.level == Look.Level.HIGH
	environment.ssao_enabled = high
	environment.glow_enabled = not low
	_sun.light_angular_distance = 0.0
	_sun.directional_shadow_mode = (
		DirectionalLight3D.SHADOW_ORTHOGONAL if low else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	)
	_sun.directional_shadow_max_distance = 34.0 if low else 85.0
	_sun.directional_shadow_split_1 = 0.3


func setup(river: River, palette: PackedColorArray) -> void:
	_river = river
	apply_quality()
	var light: Dictionary = light_of(river)
	var pitch: float = light["pitch"]
	var yaw: float = light["yaw"]
	var peaks: float = light["peaks"]
	_sun.rotation_degrees = Vector3(pitch, yaw, 0.0)
	var plain: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var power: float = light["power"]
	var fill: float = light["fill"]
	_sun_power = power * (PLAIN_SUN if plain else 1.0)
	_sun.light_color = _color(light, "sun")
	var stars: float = light["stars"]
	_sun.shadow_opacity = lerpf(1.0, NIGHT_SHADOW, stars)
	_fill = fill * (PLAIN_SKY if plain else 1.0)
	environment.adjustment_contrast = 0.98 if plain else 1.08
	environment.adjustment_saturation = 1.14 if plain else 1.22
	if plain:
		var top: String = light["top"]
		var horizon: String = light["horizon"]
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color(top).lerp(Color(horizon), 0.7)
	_haze = light["thick"]
	_clear_color = _color(light, "haze")
	_fog_color = FogBackdrop.FOG
	_level = 0.0
	# The sun in the picture stands ahead of the boat, low over the water that glitters.
	# What lights the crew comes from the side, or every face would be in the shade.
	var side: float = -signf(yaw) * 0.42
	var ahead: Vector3 = Vector3(side, -sin(deg_to_rad(pitch)) * 0.7 + 0.06, -1.0).normalized()
	_sky.set_shader_parameter("top", _color(light, "top"))
	_sky.set_shader_parameter("horizon", _color(light, "horizon"))
	_sky.set_shader_parameter("ridge", _color(light, "ridge"))
	_sky.set_shader_parameter("land", palette[3].lerp(palette[4], 0.4))
	_sky.set_shader_parameter("sun_color", _color(light, "sun"))
	_sky.set_shader_parameter("sun_way", ahead)
	_sky.set_shader_parameter("clouds", light["clouds"])
	_sky.set_shader_parameter("peaks", peaks)
	_sky.set_shader_parameter("stars", light["stars"])
	_rim = _color(light, "rim")
	_glint = _color(light, "sun")
	_told_dark = 0.0
	RenderingServer.global_shader_parameter_set("rim_tint", _rim)
	RenderingServer.global_shader_parameter_set("glint_tint", _glint)
	RenderingServer.global_shader_parameter_set("glint_way", Vector3(side, 0.52, -1.0).normalized())
	_fog = 0.0
	_sight = 0.0
	_gloom = 0.0
	_apply()


## The time of day of a leg.
static func light_of(river: River) -> Dictionary:
	var light: Dictionary = LIGHTS[clampi(river.river_index, 0, LIGHTS.size() - 1)].duplicate()
	var late: Dictionary = LATE.get(LegWonders.of(river.river_index, river.leg_index), {})
	light.merge(late, true)
	return light


## 0 in clear air, 1 in the middle of a fog bank.
func fog_amount() -> float:
	return maxf(_fog, _gloom)


## Nobody without a light sees far.
func is_blind() -> bool:
	return fog_amount() > 0.3 and (_gloom < 0.3 or _sight < 0.5)


## 1 for the rower who sees through the fog.
func sight() -> float:
	return _sight


## slot: the seat of the player at this screen, -1 for nobody (menu). perched: that player
## stands in the lookout perch and sees like the wisp's rower.
func update(snapshot: LegSnapshot, slot: int, delta: float, perched: bool = false) -> void:
	if _river == null or _is_always_clear():
		return
	var y: float = snapshot.boat_position.y
	var near: bool = false
	for bank: Vector2 in _river.fogs:
		near = near or (y > bank.x - LEAD and y < bank.y)
	var dark: bool = ForkView.is_near_dark(_river, snapshot.boat_position)
	_gloom = move_toward(_gloom, 1.0 if dark else 0.0, delta * CLOSE_SPEED)
	if dark:
		perched = ForkView.holder_of(snapshot) >= 0
	var sees: bool = (snapshot.wisp_seat >= 0 and snapshot.wisp_seat == slot) or perched
	_fog = move_toward(_fog, 1.0 if near else 0.0, delta * CLOSE_SPEED)
	_sight = move_toward(_sight, 1.0 if sees else 0.0, delta * CLOSE_SPEED * 1.6)
	_level = RiverScenery.surface_height(_river, y)
	_apply()


func _is_always_clear() -> bool:
	return _river.fogs.is_empty() and _river.forks.is_empty() and not _river.is_night


## The cave takes the sky away. Everybody sees as little, or as much with the lantern.
func _darken() -> void:
	var dark: float = smoothstep(0.0, 1.0, _gloom)
	var is_night: bool = _river.is_night
	var fill: float = NIGHT_FILL if is_night else DARK_FILL
	_sun.light_energy = _sun_power * lerpf(1.0, NIGHT_SUN if is_night else DARK_SUN, dark)
	environment.ambient_light_energy = _fill * lerpf(1.0, fill, dark)
	if not is_equal_approx(dark, _told_dark):
		# No sun glitters on the water in there, and no sky draws a line along the edges.
		_told_dark = dark
		var shade: float = lerpf(1.0, fill, dark)
		RenderingServer.global_shader_parameter_set("rim_tint", _rim * shade)
		RenderingServer.global_shader_parameter_set("glint_tint", _glint * shade)
	if dark <= 0.0:
		return
	var reach: Vector2 = DARK.lerp(LIT, smoothstep(0.0, 1.0, _sight))
	environment.fog_depth_begin = lerpf(environment.fog_depth_begin, reach.x, dark)
	environment.fog_depth_end = 1.0 / lerpf(1.0 / environment.fog_depth_end, 1.0 / reach.y, dark)
	environment.fog_density = lerpf(environment.fog_density, 1.0, dark)
	environment.fog_light_color = environment.fog_light_color.lerp(
		NIGHT_AIR if is_night else DARKNESS, dark
	)
	environment.fog_sky_affect = maxf(environment.fog_sky_affect, dark)


func _apply() -> void:
	var thick: float = smoothstep(0.0, 1.0, _fog)
	var reach: Vector2 = BLIND.lerp(SIGHT, smoothstep(0.0, 1.0, _sight))
	# Distances shrink evenly for the eye when their inverse is blended.
	environment.fog_depth_begin = 1.0 / lerpf(1.0 / CLEAR.x, 1.0 / reach.x, thick)
	environment.fog_depth_end = 1.0 / lerpf(1.0 / CLEAR.y, 1.0 / reach.y, thick)
	environment.fog_density = lerpf(_haze, 1.0, thick)
	environment.fog_light_color = _clear_color.lerp(_fog_color, thick)
	environment.fog_sky_affect = thick
	environment.fog_depth_curve = lerpf(0.8, 1.0, thick)
	backdrop.update(thick, environment.fog_depth_end, _level)
	_darken()


static func _color(light: Dictionary, key: String) -> Color:
	var hex: String = light[key]
	return Color(hex)
