class_name Look
extends RefCounted
## How rich the world is drawn, and the materials everything shares. LOW is for weak
## machines: opaque water, no bent light, thin woods. The level is read when a leg is built.

enum Level { LOW, MEDIUM, HIGH }

const WAVES: Texture2D = preload("res://assets/art/water.png")
const FOAM: Texture2D = preload("res://assets/art/foam.png")
const GRAIN: Texture2D = preload("res://assets/art/grain.png")
const LEAVES: Texture2D = preload("res://assets/art/leaves.png")

const LOW_SCALE: float = 0.75
const DECK_SCALE: float = 1.0

static var level: Level = Level.HIGH

static var _low_shaders: Dictionary[Shader, Shader] = {}
static var _made: Array[WeakRef] = []
static var _paints: Dictionary[Shader, ShaderMaterial] = {}


## A material with the version of a shader for the current level.
static func paint(shader: Shader) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader if level != Level.LOW else _low(shader)
	return track(material, shader)


## Lets a copy of a material follow later changes of the level.
static func track(material: ShaderMaterial, shader: Shader) -> ShaderMaterial:
	material.set_meta(&"look", shader)
	if _made.size() > 200:
		_made = _made.filter(func(made: WeakRef) -> bool: return made.get_ref() != null)
	_made.append(weakref(material))
	return material


## One material per shader for things that differ only in their vertices.
static func shared(shader: Shader) -> ShaderMaterial:
	if not _paints.has(shader):
		_paints[shader] = paint(shader)
	return _paints[shader]


## The level for the setting on this graphics card. Only a card of its own gets the high one:
## built in graphics and what draws without a real card (or without Vulkan) are drawn plain.
static func level_for(wanted: SettingsData.Graphics, card: RenderingDevice.DeviceType) -> Level:
	if wanted != SettingsData.Graphics.AUTO:
		return (int(wanted) - 1) as Level
	return Level.HIGH if card == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU else Level.LOW


## How big the 3D picture is drawn, against the window. The Steam Deck is stronger than other
## built in graphics and its screen is small: LOW stays sharp there.
static func scale_for(new_level: Level, deck: bool) -> float:
	if new_level != Level.LOW:
		return 1.0
	return DECK_SCALE if deck else LOW_SCALE


## A Steam Deck, from the variable Steam sets there or the name of its graphics chip.
static func is_deck(variable: String, card_name: String) -> bool:
	var chip: String = card_name.to_lower()
	return variable == "1" or chip.contains("vangogh") or chip.contains("amd custom gpu 04")


## Every material changes at once. How dense the woods are is read when a leg is built.
static func set_level(new_level: Level) -> void:
	if level == new_level:
		return
	level = new_level
	for made: WeakRef in _made:
		var material: ShaderMaterial = made.get_ref()
		if material != null:
			var shader: Shader = material.get_meta(&"look")
			material.shader = shader if level != Level.LOW else _low(shader)


static func is_low() -> bool:
	return level == Level.LOW


## The same shader with LOW defined.
static func _low(shader: Shader) -> Shader:
	if not shader.code.contains("//QUALITY"):
		return shader
	if not _low_shaders.has(shader):
		var plain: Shader = Shader.new()
		plain.code = shader.code.replace("//QUALITY", "#define LOW")
		_low_shaders[shader] = plain
	return _low_shaders[shader]
