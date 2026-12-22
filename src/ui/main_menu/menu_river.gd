class_name MenuRiver
extends MenuLive
## The menu background is the game itself: a boat with one rower and one rubber duck goes
## down a river forever, played by the AutoPilot. Purely decorative. MenuBackdrop loads it on a
## thread, because it needs nearly every script and shader of the game.

const TICKS: int = LegSim.TICKS_PER_SECOND
## Frames in a row without a new shader that the river must be drawn before it is shown.
const QUIET_FRAMES: int = 8
## It is shown after this many seconds even on a machine that keeps compiling.
const COVER_LONGEST: float = 4.0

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
var _covered: float = 0.0
var _compiled: int = -1
var _quiet: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)
	_world.camera.side = -6.5
	_world.camera.distance = 0.95
	_restart()
	BootClock.mark("river planned")


func _process(delta: float) -> void:
	for tick: int in _ticker.advance(delta):
		_inputs[0] = _pilot.step(_leg)
		_leg.step(_inputs)
		for event: SimEvent in _leg.events:
			if event.type == SimEvent.Type.STROKE:
				_world.stroke(event.who, event.value > 0.0)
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
	if not is_shown:
		_wait_for_shaders(delta)


## The first pictures of a river compile shaders: it is shown when a few came without a new one.
func _wait_for_shaders(delta: float) -> void:
	_covered += delta
	var compiled: int = (
		RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW
		)
		+ RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION
		)
	)
	var calm: bool = compiled == _compiled and not _world.is_loading()
	_quiet = _quiet + 1 if calm else 0
	_compiled = compiled
	is_shown = _quiet >= QUIET_FRAMES or _covered > COVER_LONGEST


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
