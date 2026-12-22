class_name Look
extends RefCounted
## How rich the world is drawn, and the materials everything shares. LOW is for weak
## machines: opaque water, no bent light, thin woods. The level is read when a leg is built.

enum Level { LOW, MEDIUM, HIGH }

const WAVES: Texture2D = preload("res://assets/art/water.png")
const FOAM: Texture2D = preload("res://assets/art/foam.png")
const GRAIN: Texture2D = preload("res://assets/art/grain.png")
const LEAVES: Texture2D = preload("res://assets/art/leaves.png")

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


## The level for the setting on this graphics card. Built in graphics get the middle one,
## and what draws without a real card the low one.
static func level_for(wanted: SettingsData.Graphics, card: RenderingDevice.DeviceType) -> Level:
	if wanted != SettingsData.Graphics.AUTO:
		return (int(wanted) - 1) as Level
	if card == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return Level.HIGH
	return Level.MEDIUM if card == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else Level.LOW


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
