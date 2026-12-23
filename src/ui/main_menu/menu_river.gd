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
const CRATES: PackedInt32Array = [0, 1, 4, 5, 3]

var _world: WorldView = WorldView.new()
var _leg: LegSim
var _pilot: AutoPilot
var _inputs: Array[PlayerInput] = [PlayerInput.new()]
var _ticker: FixedTick = FixedTick.new(TICKS)
var _from: LegSnapshot = LegSnapshot.new()
var _to: LegSnapshot = LegSnapshot.new()
var _shown: LegSnapshot = LegSnapshot.new()
var _run: int = 0
var _no_events: Array[SimEvent] = []
## The next run: its scenery is built a piece per frame and its first seconds are rowed on a
## thread, while this run ends or while the menu shows its picture.
var _upcoming: River
var _next_leg: LegSim
var _next_pilot: AutoPilot
var _task: int = -1
var _covered: float = 0.0
var _compiled: int = -1
var _quiet: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)
	_world.camera.side = -6.5
	_world.camera.distance = 0.95
	_look_ahead()
	_world.setup_leg(_upcoming)
	set_hat(SaveProfile.hat(Save.data))


func _exit_tree() -> void:
	_finish_plan()


func _process(delta: float) -> void:
	if _leg == null:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		_start_run()
		BootClock.mark("river planned")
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
			if _upcoming == null:
				_look_ahead()
			_world.setup_leg(_upcoming)
			set_hat(SaveProfile.hat(Save.data))
			_start_run()
			return
	if _upcoming == null and _leg.progress() > 0.6:
		_look_ahead()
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
	_world.setup_boat(_spec().seat_count, {"sail": 1}, PackedStringArray([hat]))


func _look_ahead() -> void:
	_run += 1
	_upcoming = _river_of(_run)
	_task = WorkerThreadPool.add_task(_plan.bind(_upcoming, _run), true, "menu river")


## Runs on a thread: only rules, no nodes. Starts a little way down the river, away from the dock.
func _plan(river: River, run: int) -> void:
	var leg: LegSim = LegSim.new(river, _spec(), 1, CRATES, SimRng.new(run))
	for index: int in CRATES.size():
		leg.cargo.place_on_deck(leg.cargo.crates[index], CargoSim.deck_slot(index))
	leg.dock_ticks_left = 1
	var pilot: AutoPilot = AutoPilot.new(0, 5, 0.15)
	var inputs: Array[PlayerInput] = [PlayerInput.new()]
	leg.step(inputs)
	for tick: int in TICKS * 6:
		inputs[0] = pilot.step(leg)
		leg.step(inputs)
	_next_leg = leg
	_next_pilot = pilot


func _finish_plan() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _start_run() -> void:
	_finish_plan()
	_leg = _next_leg
	_pilot = _next_pilot
	_upcoming = null
	var crate_types: PackedByteArray = PackedByteArray()
	for type: int in CRATES:
		crate_types.append(type)
	_world.setup_crates(crate_types)
	_to.capture(_leg, _no_events, 0)
	_from.copy_from(_to)


static func _spec() -> BoatSpec:
	return BoatSpec.from_upgrades({"sail": 1}, 1)


static func _river_of(run: int) -> River:
	return RiverGen.generate(0, 1, 40 + run)
