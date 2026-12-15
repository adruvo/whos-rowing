class_name MenuBackdrop
extends Control
## The menu background is the game itself: a boat with one rower and one rubber duck goes
## down a river forever, played by the AutoPilot. Purely decorative.

const TICKS: int = LegSim.TICKS_PER_SECOND

var _world: WorldView = WorldView.new()
var _leg: LegSim
var _pilot: AutoPilot = AutoPilot.new(0, 5, 0.15)
var _inputs: Array[PlayerInput] = [PlayerInput.new()]
var _ticker: FixedTick = FixedTick.new(TICKS)
var _from: LegSnapshot = LegSnapshot.new()
var _to: LegSnapshot = LegSnapshot.new()
var _shown: LegSnapshot = LegSnapshot.new()
var _run: int = 0
var _no_events: Array[SimEvent] = []
## The river of the next run, built ahead a piece per frame while this one ends.
var _upcoming: River


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)
	# Shade under the menu column so the buttons read on bright sand.
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(Palette.BACKGROUND_DEEP, 0.82))
	gradient.set_color(1, Color(Palette.BACKGROUND_DEEP, 0.0))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 4
	var shade: TextureRect = TextureRect.new()
	shade.texture = texture
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	shade.anchor_right = 0.62
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_world.camera.side = -6.5
	_world.camera.distance = 0.95
	_restart()


func _process(delta: float) -> void:
	for tick: int in _ticker.advance(delta):
		_inputs[0] = _pilot.step(_leg)
		_leg.step(_inputs)
		for event: SimEvent in _leg.events:
			if event.type == SimEvent.Type.STROKE:
				_world.splash_at(_world.blade_position(event.who), 0.3)
			elif event.type == SimEvent.Type.BUMP:
				_world.splash(event.position, 0.6)
		var swap: LegSnapshot = _from
		_from = _to
		_to = swap
		_to.capture(_leg, _no_events, 0)
		if _leg.is_done():
			_restart()
			return
	if _upcoming == null and _leg.progress() > 0.6:
		_upcoming = _river_of(_run + 1)
		_world.prepare_leg(_upcoming)
	_shown.blend(_from, _to, _ticker.alpha())
	_world.render(_shown, delta)


func set_hat(hat: String) -> void:
	_world.setup_boat(_leg.oars.size(), {"sail": 1}, PackedStringArray([hat]))


func _restart() -> void:
	_run += 1
	var river: River = _upcoming if _upcoming != null else _river_of(_run)
	_upcoming = null
	var spec: BoatSpec = BoatSpec.from_upgrades({"sail": 1}, 1)
	var types: PackedInt32Array = [0, 1, 4, 5, 3]
	_leg = LegSim.new(river, spec, 1, types, SimRng.new(_run))
	for index: int in types.size():
		_leg.cargo.place_on_deck(_leg.cargo.crates[index], CargoSim.deck_slot(index))
	_leg.dock_ticks_left = 1
	_leg.step(_inputs)
	# Start a little way down the river, away from the dock.
	for tick: int in TICKS * 6:
		_inputs[0] = _pilot.step(_leg)
		_leg.step(_inputs)
	_world.setup_leg(river)
	set_hat(SaveProfile.hat(Save.data))
	var crate_types: PackedByteArray = PackedByteArray()
	for type: int in types:
		crate_types.append(type)
	_world.setup_crates(crate_types)
	_to.capture(_leg, _no_events, 0)
	_from.copy_from(_to)


static func _river_of(run: int) -> River:
	return RiverGen.generate(0, 1, 40 + run)
