class_name RiverGuests
extends Node3D
## Everybody on the river who is not in the crew: the lost ducklings, the gull that drops in and
## the scenes on the banks (BankActs, part of the scenery). Turns the heads of the crew to them.

## Below this turn and speed of the river nothing is going on, and a gull dares to come (rad/s).
const CALM_TURN: float = 0.35
const CALM_WATER: float = 0.4

var ducklings: DucklingRow = DucklingRow.new()
var gull: GullGuest = GullGuest.new()
var deeds: DeedView = DeedView.new()
var troubles: TroubleView = TroubleView.new()
## The islands, the piers and who waits there.
var forks: ForkView = ForkView.new()
## The own harbour behind the dock.
var harbour: HarbourCrowd = HarbourCrowd.new()

var _river: River
var _acts: BankActs
var _wonder: LegWonder
var _effects: RiverEffects
var _crew: Array[CharacterModel] = []


func _ready() -> void:
	add_child(ducklings)
	add_child(gull)
	add_child(deeds)
	add_child(troubles)
	add_child(forks)
	add_child(harbour)
	deeds.splashed.connect(_on_splashed)
	troubles.splashed.connect(_on_trouble_splashed)
	troubles.chipped.connect(_on_chipped)
	troubles.sounded.connect(Audio.play_sfx)


func build(river: River, scenery: RiverScenery, effects: RiverEffects) -> void:
	_river = river
	_effects = effects
	_acts = scenery.acts
	_wonder = scenery.wonder
	ducklings.build(river)
	deeds.build(river)
	troubles.build(river)
	forks.build(river)
	# Only where a voyage begins: the docks after it are somewhere down the river.
	var living: PackedInt32Array = PackedInt32Array()
	if river.leg_index == StageDefs.first_leg(river.stage):
		living = Harbour.residents(SaveProfile.season(Save.data))
	harbour.build(river, scenery, living)
	gull.reset()
	_acts.splashed.connect(_on_splashed)
	_acts.noticed.connect(_on_noticed)
	_acts.sounded.connect(Audio.play_sfx)
	_wonder.splashed.connect(_on_splashed)
	_wonder.noticed.connect(_on_noticed)
	_wonder.sounded.connect(Audio.play_sfx)


func update(
	snapshot: LegSnapshot, boat: Vector3, crew: Array[CharacterModel], wild: float, delta: float
) -> void:
	if _river == null:
		return
	_crew = crew
	ducklings.update(snapshot, delta)
	deeds.update(snapshot, delta)
	troubles.update(snapshot, delta)
	forks.update(snapshot, troubles.stage.boat_root, delta)
	harbour.update(snapshot.boat_position.y, delta)
	if is_instance_valid(_acts):
		_acts.update(snapshot, boat, delta)
	if is_instance_valid(_wonder):
		_wonder.update(snapshot, boat, delta)
	var calm: bool = snapshot.phase == LegSim.Phase.RIVER and wild < CALM_WATER
	calm = calm and absf(snapshot.boat_turn) < CALM_TURN and snapshot.wisp_seat < 0
	gull.update(crew, calm, delta)
	if snapshot.phase == LegSim.Phase.DONE or not snapshot.troubles.is_empty():
		gull.startle()


## Something knocked, splashed or shouted.
func startle() -> void:
	gull.startle()


func _on_splashed(at: Vector2, size: float) -> void:
	_effects.splash(RiverScenery.to_world(_river, at, 0.1), size)


func _on_trouble_splashed(at: Vector3, size: float) -> void:
	_effects.splash(at, size)


func _on_chipped(at: Vector3, size: float) -> void:
	_effects.chips(at, size)


func _on_noticed(at: Vector3) -> void:
	for model: CharacterModel in _crew:
		model.gaze(at, 3.2)
