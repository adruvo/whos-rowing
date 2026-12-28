class_name TroubleActor
extends Node3D
## Plays one trouble (TroubleRecord) on the screen: who it is, how it looks at you and what became
## of it. Knows no rules: it reads the record of every picture and hears of the events. The actor
## itself stands in the origin of the world, its puppets move.

## Something fell into the water: where in the world, and how big the splash is.
signal splashed(at: Vector3, size: float)
## Splinters fly.
signal chipped(at: Vector3, size: float)
signal sounded(id: StringName, vary: float)

const GRAVITY: float = 15.0
## On the low graphics level a figure so far from the boat (m) moves every second frame.
const FAR: float = 24.0

var now: TroubleRecord
var stage: TroubleStage
## Seconds since the phase began, and how long it stays after its record has gone.
var age: float = 0.0
var outlasts: float = 0.0
## The river has it in sight but it has not begun: it waits where it lives (TroubleDefs.HAS_PLACE).
var is_waiting: bool = false
## The boat went by without it: it sleeps.
var is_asleep: bool = false

var _time: float = 0.0
var _cues: Dictionary[StringName, bool] = {}
var _lantern: TroubleLantern = TroubleLantern.new()
var _saved: float = 0.0


func begin(record: TroubleRecord, new_stage: TroubleStage) -> void:
	stage = new_stage
	now = record.copy()
	_time = randf() * 5.0
	_build()
	dress()
	add_child(_lantern)
	if Look.level == Look.Level.LOW:
		for node: Node in find_children("*", "GeometryInstance3D", true, false):
			(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A new picture. A change of the phase starts its clock again.
func play(record: TroubleRecord, delta: float) -> void:
	if record.phase != now.phase:
		age = 0.0
		_cues.clear()
	elif not is_asleep:
		age += delta
	var is_new_mood: bool = record.mood != now.mood
	now = record.copy()
	if is_new_mood:
		dress()
	_saved += delta
	if _saved < delta * 1.5 and _may_rest():
		return
	_time += _saved
	_play(_saved)
	_saved = 0.0
	_lantern.follow(spot(), stage.river.fog_at(now.place.y) >= 0 and not now.is_aboard, delta)


func _may_rest() -> bool:
	return (
		Look.level == Look.Level.LOW
		and not now.is_aboard
		and absf(now.place.y - stage.picture.boat_position.y) > FAR
	)


## Something happened to it (Trouble.Beat). who, by: as in Trouble.who_of and by_of.
func hear(_beat: Trouble.Beat, _who: int, _by: int, _at: Vector2) -> void:
	pass


## Where one looks for it: a cue or a photograph points there.
func spot() -> Vector3:
	return place()


## The way its face looks, for a photograph of it. ZERO: any side of it will do.
func look() -> Vector3:
	return Vector3.ZERO


## The middles of what a camera has to look around: heads and bellies half a meter wide.
func bodies() -> PackedVector3Array:
	return PackedVector3Array([spot()])


func _build() -> void:
	pass


## Puts on what it wears because of how it ended the last time (record.mood).
func dress() -> void:
	pass


func _play(_delta: float) -> void:
	pass


## The place of the record in the world, so much over the deck or the water.
func place(lift: float = 0.0) -> Vector3:
	return on_deck(now.place, lift) if now.is_aboard else on_water(now.place, lift)


func on_deck(at: Vector2, lift: float = 0.0) -> Vector3:
	return stage.boat_root.to_global(Vector3(at.x, BoatModel.DECK_Y + lift, -at.y))


func on_water(at: Vector2, lift: float = 0.0) -> Vector3:
	return RiverScenery.to_world(stage.river, at, lift + WaterShape.height(stage.river, at))


## True once per phase and name, when its clock has come so far.
func cue(id: StringName, at: float) -> bool:
	if age < at or _cues.has(id):
		return false
	_cues[id] = true
	return true


## The way something flies that was thrown: from, how fast, after so many seconds.
static func flight(from: Vector3, speed: Vector3, seconds: float) -> Vector3:
	return from + speed * seconds + Vector3.DOWN * GRAVITY * 0.5 * seconds * seconds


## The turn about Y of somebody who looks along a way of the boat (rad, TroubleRecord.way).
func facing(way: float) -> float:
	return stage.boat_root.rotation.y - way


## A crate to hold, null for none.
func make_crate(id: int) -> CrateModel:
	if id < 0 or id >= stage.types.size():
		return null
	var crate: CrateModel = CrateModel.new()
	crate.build(stage.types[id])
	add_child(crate)
	return crate
