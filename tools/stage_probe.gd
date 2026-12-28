extends SceneTree
## Rows the stages of the season (docs/season.md) with bots and says how often a crew arrives, how
## long it takes and what the big one did, without a screen.
## godot --headless --path . -s res://tools/stage_probe.gd -- [stage ids] [voyages] [players]
## [good|first] [trace]
## good: they know every place of the boat. first: people who have read nothing and buy nothing
## (tools/beginner_pilot.gd). players may be a list: 1,2,4

const SHOPPING: Array[String] = ["repair", "tinker", "fisher"]

const BEGINNER: GDScript = preload("res://tools/beginner_pilot.gd")

var _trace: bool = false
var _is_first: bool = false
var _rowed: float = 0.0
## When the big one had won, in ticks of its leg.
var _lost_at: int = 0


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var ids: PackedStringArray = StageDefs.IDS
	if args.size() > 0 and args[0] != "all":
		ids = args[0].split(",")
	var voyages: int = args[1].to_int() if args.size() > 1 else 6
	var crews: PackedStringArray = (args[2] if args.size() > 2 else "4").split(",")
	_is_first = args.has("first")
	_trace = args.has("trace")
	for players: String in crews:
		for id: String in ids:
			_row(StageDefs.index_of(id), voyages, players.to_int())
	quit(0)


func _row(stage: int, voyages: int, players: int) -> void:
	var arrived: int = 0
	var wishes: int = 0
	var follies: int = 0
	var seconds: float = 0.0
	var ends: Dictionary[String, int] = {}
	for number: int in voyages:
		var voyage: VoyageSim = VoyageSim.on_stage(stage, players, 40 + number * 7)
		voyage.fault.is_on = false
		var end: String = _voyage(voyage, number)
		ends[end] = Loose.number(ends, end) + 1
		arrived += 1 if voyage.seals & StageDefs.ARRIVED else 0
		wishes += 1 if voyage.seals & StageDefs.WISH else 0
		follies += 1 if voyage.seals & StageDefs.FOLLY else 0
		seconds += _rowed
	print(
		(
			"S %d %-8s arrived %d/%d wish %d folly %d, %.0f s, %s"
			% [
				players,
				StageDefs.IDS[stage],
				arrived,
				voyages,
				wishes,
				follies,
				seconds / float(voyages),
				str(ends)
			]
		)
	)


func _voyage(voyage: VoyageSim, number: int) -> String:
	var pilots: Array[AutoPilot] = []
	for slot: int in voyage.player_count:
		if _is_first:
			var one: AutoPilot = BEGINNER.new(slot, 7 + slot + number * 31, 0.3)
			pilots.append(one)
		else:
			pilots.append(AutoPilot.new(slot, 100 + number * 17, 0.1))
	_rowed = 0.0
	var inputs: Array[PlayerInput] = []
	inputs.resize(voyage.player_count)
	while voyage.phase != VoyageSim.Phase.ENDED:
		if voyage.phase == VoyageSim.Phase.LEG:
			for slot: int in voyage.player_count:
				inputs[slot] = pilots[slot].step(voyage.leg)
			voyage.step(inputs)
			_rowed += BoatSim.DT
			_watch(voyage.leg)
			if _trace:
				_tell(voyage.leg)
			continue
		if voyage.phase == VoyageSim.Phase.SHOP and not _is_first:
			for item: String in SHOPPING:
				while voyage.buy(item) == "":
					pass
		for slot: int in voyage.player_count:
			voyage.set_ready(slot)
	var result: LegResult = voyage.last_result
	if voyage.won:
		return "won"
	var leg: String = "leg %d " % (voyage.leg_index - StageDefs.first_leg(voyage.stage) + 1)
	if result.is_success():
		return leg + "big one by %.0f s" % (result.seconds - float(_lost_at) / 30.0)
	if result.outcome != LegResult.Outcome.DELIVERED:
		return leg + LegResult.Outcome.keys()[result.outcome]
	return leg + "%d of %d" % [result.delivered, result.needed]


func _watch(leg: LegSim) -> void:
	for event: SimEvent in leg.events:
		if event.type == SimEvent.Type.TROUBLE and Trouble.beat_of(event.value) == Trouble.Beat.WON:
			if TroubleDefs.is_big(Trouble.kind_of(event.value)):
				_lost_at = leg.river_ticks


func _tell(leg: LegSim) -> void:
	for trouble: Trouble in leg.troubles.active:
		if trouble.now.kind == TroubleDefs.Kind.REGATTA and leg.tick % 450 == 0:
			var ahead: float = trouble.now.place.y - leg.boat.position.y
			print("        the tub is %.0f m ahead at %.0f m" % [ahead, leg.boat.position.y])
	for event: SimEvent in leg.events:
		if event.type != SimEvent.Type.TROUBLE:
			continue
		var kind: int = Trouble.kind_of(event.value)
		if TroubleDefs.is_big(kind):
			print(
				(
					"  %5.1f s %4.0f m %s %s hull %.0f"
					% [
						float(leg.river_ticks) / 30.0,
						leg.boat.position.y,
						TroubleDefs.IDS[kind],
						Trouble.Beat.keys()[Trouble.beat_of(event.value)],
						leg.boat.hull
					]
				)
			)
