class_name LegLoader
extends RefCounted
## Builds a leg's scenery ahead in pieces of a few milliseconds, one per frame: the next leg
## behind the result panel, the first leg of a voyage behind the curtain. A new boat and crew
## come after it, also a piece per frame, so no frame of the game takes long.

## Building behind the curtain takes at least and at most so long per frame (ms).
const SHORTEST: float = 9.0
const LONGEST: float = 40.0

## The scenery being built, hidden until WorldView takes it.
var scenery: RiverScenery
## River, leg and seed of the leg built ahead after a result.
var key: Vector3i = Vector3i(-1, -1, -1)

var _steps: Array[Callable] = []
var _crew: Array[Callable] = []
## What the last frame spent on building (ms).
var _spent: float = 0.0


## Starts building the scenery of a river under parent, unless that one is under way.
func start(river: River, parent: Node3D) -> void:
	if has_for(river):
		return
	if scenery != null:
		scenery.queue_free()
	scenery = RiverScenery.new()
	scenery.visible = false
	parent.add_child(scenery)
	_steps = scenery.steps(river)


## The scenery of this river is built or being built.
func has_for(river: River) -> bool:
	return scenery != null and scenery.is_built_for(river)


func is_ready_for(river: River) -> bool:
	return has_for(river) and _steps.is_empty()


## The pieces that build a boat and its crew. They replace pieces not run yet.
func queue_crew(parts: Array[Callable]) -> void:
	_crew = parts


func has_work() -> bool:
	return not _steps.is_empty() or not _crew.is_empty()


func is_building_crew() -> bool:
	return not _crew.is_empty()


## Runs the next piece: the scenery first, then the crew.
func step() -> void:
	var piece: Callable = _steps.pop_front() if not _steps.is_empty() else _crew.pop_front()
	piece.call()


## Runs pieces until the time is up, for a view that nobody sees yet.
func run(milliseconds: float) -> void:
	var until: int = Time.get_ticks_usec() + int(milliseconds * 1000.0)
	while has_work():
		step()
		if Time.get_ticks_usec() >= until:
			return


## A view that nobody sees yet: takes as long as the rest of the frame took. A fast computer
## keeps its frames short; on a busy one every frame waits for others anyway, so fewer and fuller
## ones are done sooner. delta: how long the last frame was (s).
func run_behind_curtain(delta: float) -> void:
	var rest: float = delta * 1000.0 - _spent
	var from: int = Time.get_ticks_usec()
	run(clampf(rest, SHORTEST, LONGEST))
	_spent = float(Time.get_ticks_usec() - from) / 1000.0


## Finishes the scenery at once and hands it over.
func take() -> RiverScenery:
	for piece: Callable in _steps:
		piece.call()
	_steps.clear()
	var built: RiverScenery = scenery
	scenery = null
	return built
