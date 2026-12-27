extends SceneTree
## Measures what the troubles of the rivers do to a crew (docs/trouble.md), without a screen.
## godot --headless --path . -s res://tools/trouble_probe.gd -- <what> [voyages] [players] [river
## ids] what: rows (which troubles come where, no rowing), well | crates | never (voyages with
## crews that answer like that).

const SHOPPING: Array[String] = ["high_rails", "repair", "hull_plates", "grippy_deck"]
const TICKS: float = 30.0

var _voyages: int = 10
var _players: int = 4
var _rivers: PackedStringArray = RiverDefs.IDS
## Nobody comes: what a crew loses anyway.
var _is_quiet: bool = false
## A kind to follow tick by tick, 0 for none.
var _trace: int = 0


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var what: String = args[0] if args.size() > 0 else "rows"
	_voyages = args[1].to_int() if args.size() > 1 else _voyages
	_players = args[2].to_int() if args.size() > 2 else _players
	if args.size() > 3:
		_rivers = args[3].split(",")
	_is_quiet = what == "quiet"
	if what.begins_with("trace:"):
		_trace = TroubleDefs.IDS.find(what.get_slice(":", 1))
		what = what.get_slice(":", 2)
	for id: String in _rivers:
		var river: int = RiverDefs.index_of(id)
		if what == "rows":
			_rows(river)
		else:
			var answers: Array[String] = ["well", "crates", "never", "quiet"]
			_row(river, mini(answers.find(what), 2) as TroublePilot.Answer)
	quit(0)


## The rows of events of all legs: how many of them are the same, and how much river lies between
## two things to decide.
func _rows(river: int) -> void:
	var seen: Dictionary[String, int] = {}
	var pairs: Dictionary[String, bool] = {}
	var twins: int = 0
	var kinds: Dictionary[String, int] = {}
	var farthest: float = 0.0
	var where: String = ""
	var total: int = 0
	for voyage: int in _voyages:
		for leg: int in RiverDefs.LEGS_PER_RIVER:
			var made: River = RiverGen.generate(river, leg, 3000 + voyage * 37)
			var row: PackedStringArray = PackedStringArray()
			for place: Vector4 in made.troubles:
				var id: String = TroubleDefs.IDS[roundi(place.x)]
				kinds[id] = _so_far(kinds, id) + 1
				row.append(id + str(roundi(place.y)))
				total += 1
			for index: int in row.size() - 1:
				pairs[row[index].left(-1) + "+" + row[index + 1].left(-1)] = true
			var gap: Vector2 = widest_gap(made)
			if gap.x > farthest:
				farthest = gap.x
				where = "leg %d seed %d at %d:" % [leg, made.seed_value, roundi(gap.y)]
				for place: Vector4 in made.troubles:
					where += " %s%d" % [TroubleDefs.IDS[roundi(place.x)], roundi(place.z)]
				where += " falls %s end %d" % [str(made.falls), roundi(made.finish_y())]
			var key: String = " ".join(row)
			twins += _so_far(seen, key)
			seen[key] = _so_far(seen, key) + 1
			if voyage < 2:
				print("  %s %d: %s" % [RiverDefs.IDS[river], leg + 1, key])
	print(
		(
			"%s: %.1f a leg, %d rows the same of %d, %d pairs, widest gap %.0f m (%s), %s"
			% [
				RiverDefs.IDS[river],
				float(total) / float(_voyages * RiverDefs.LEGS_PER_RIVER),
				twins,
				_voyages * RiverDefs.LEGS_PER_RIVER,
				pairs.size(),
				farthest,
				where,
				str(kinds)
			]
		)
	)


## The longest stretch of a river without a decision, and where it begins (m).
static func widest_gap(river: River) -> Vector2:
	var places: Array[float] = [River.DOCK_Y, river.finish_y()]
	for y: float in river.falls + river.bridges:
		places.append(y)
	for deed: Vector3 in river.deeds:
		places.append(deed.z)
	for gate: Vector4 in river.floe_gates:
		places.append(gate.x)
	for whirl: Vector4 in river.whirls:
		places.append(whirl.y)
	for fog: Vector2 in river.fogs:
		var y: float = fog.x
		while y < fog.y:
			places.append(y)
			y += RiverGen.GATE_STEP
	for trouble: Vector4 in river.troubles:
		places.append(trouble.z)
	for fork: RiverFork in river.forks:
		var y: float = fork.start - RiverFork.READ
		while y < fork.end:
			places.append(y)
			y += RiverGen.GATE_STEP
	for pier: Vector4 in river.piers:
		places.append(pier.y)
	places.sort()
	var widest: Vector2 = Vector2.ZERO
	for index: int in places.size() - 1:
		var gap: float = places[index + 1] - places[index]
		if gap > widest.x:
			widest = Vector2(gap, places[index])
	return widest


func _row(river: int, answer: TroublePilot.Answer) -> void:
	var sums: Dictionary[String, float] = {}
	var ends: Dictionary[String, int] = {}
	var idle: Array[float] = []
	for index: int in _voyages:
		_voyage(river, 3000 + index * 37, answer, sums, ends, idle)
	idle.sort()
	var legs: float = maxf(_of(sums, "legs"), 1.0)
	print(
		(
			(
				"%s %s: won %d/%d, sunk %d late %d, crates %d of %d (%d%% lost), %.0f s a leg, "
				+ "off the oar %.1f a leg, longest quiet %.0f s (95%% %.0f), hull lost %.0f a leg"
			)
			% [
				RiverDefs.IDS[river],
				TroublePilot.Answer.keys()[answer],
				_of(sums, "won"),
				_voyages,
				_of(sums, "sunk"),
				_of(sums, "late"),
				_of(sums, "delivered"),
				_of(sums, "loaded"),
				roundi(100.0 - 100.0 * _of(sums, "delivered") / maxf(_of(sums, "loaded"), 1.0)),
				_of(sums, "seconds") / legs,
				_of(sums, "stood") / legs,
				idle[idle.size() - 1],
				idle[idle.size() * 95 / 100],
				_of(sums, "hull") / legs,
			]
		)
	)
	print("    slowest tick %.1f ms" % _of(sums, "slowest"))
	var names: Array = ends.keys()
	names.sort()
	for id: String in names:
		print("    %s %d" % [id, ends[id]])


func _voyage(
	river: int,
	seed_value: int,
	answer: TroublePilot.Answer,
	sums: Dictionary[String, float],
	ends: Dictionary[String, int],
	idle: Array[float]
) -> void:
	var voyage: VoyageSim = VoyageSim.new(river, _players, seed_value)
	voyage.fault.is_on = false
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = []
	for slot: int in _players:
		pilots.append(AutoPilot.new(slot, seed_value, 0.12))
		pilots[slot].trouble.answer = answer
		inputs.append(PlayerInput.new())
	var quiet: int = 0
	var guard: int = 0
	while voyage.phase != VoyageSim.Phase.ENDED and guard < 90000:
		guard += 1
		if voyage.phase != VoyageSim.Phase.LEG:
			for id: String in SHOPPING:
				voyage.buy(id)
			for slot: int in _players:
				voyage.set_ready(slot)
			continue
		var leg: LegSim = voyage.leg
		for slot: int in _players:
			inputs[slot] = pilots[slot].step(leg)
		leg.troubles.is_paused = _is_quiet
		var ends_before: int = leg.troubles.diary.size()
		var aboard: int = leg.cargo.aboard_count()
		var hull: float = leg.boat.hull
		var there: Trouble = leg.troubles.active[0] if not leg.troubles.active.is_empty() else null
		var began: int = Time.get_ticks_usec()
		voyage.step(inputs)
		sums["slowest"] = maxf(_of(sums, "slowest"), float(Time.get_ticks_usec() - began) / 1000.0)
		# Every crate that goes, and who was there meanwhile.
		if leg.phase == LegSim.Phase.RIVER and leg.cargo.aboard_count() < aboard:
			var cost: String = (
				"crates gone, %s"
				% (TroubleDefs.IDS[there.now.kind] if there != null else "only the river")
			)
			ends[cost] = _so_far(ends, cost) + aboard - leg.cargo.aboard_count()
		if _trace > 0 and leg.tick % 15 == 0:
			_follow(leg)
		quiet = 0 if leg.phase != LegSim.Phase.RIVER or _has_decision(leg) else quiet + 1
		if quiet == 0 or voyage.phase != VoyageSim.Phase.LEG:
			quiet = 0
		else:
			if quiet == 1:
				idle.append(0.0)
			idle[idle.size() - 1] = float(quiet) / TICKS
		for event: SimEvent in leg.events:
			if event.type == SimEvent.Type.STAND:
				sums["stood"] = _of(sums, "stood") + 1.0
		for index: int in range(ends_before, leg.troubles.diary.size()):
			var entry: int = leg.troubles.diary[index]
			var id: String = (
				"%s %s" % [TroubleDefs.IDS[entry / 16], TroubleRecord.Phase.keys()[entry % 16]]
			)
			ends[id] = _so_far(ends, id) + 1
			var hurt: String = "%s hull" % TroubleDefs.IDS[entry / 16]
			ends[hurt] = _so_far(ends, hurt) + roundi(hull - leg.boat.hull)
		if voyage.phase != VoyageSim.Phase.LEG:
			_count(voyage, leg, sums, ends)
	sums["won"] = _of(sums, "won") + (1.0 if voyage.won else 0.0)


func _count(
	voyage: VoyageSim, leg: LegSim, sums: Dictionary[String, float], ends: Dictionary[String, int]
) -> void:
	var result: LegResult = voyage.last_result
	sums["legs"] = _of(sums, "legs") + 1.0
	sums["loaded"] = _of(sums, "loaded") + float(result.loaded)
	sums["delivered"] = _of(sums, "delivered") + float(result.delivered)
	sums["seconds"] = _of(sums, "seconds") + result.seconds
	sums["hull"] = _of(sums, "hull") + leg.hull_lost
	if result.is_success():
		return
	var way: String = "sunk" if result.outcome == LegResult.Outcome.SUNK else "late"
	sums[way] = _of(sums, way) + 1.0
	var last: int = leg.troubles.diary.size() - 1
	var id: String = TroubleDefs.IDS[leg.troubles.diary[last] / 16] if last >= 0 else "nobody"
	ends["LOST after " + id] = _so_far(ends, "LOST after " + id) + 1


func _follow(leg: LegSim) -> void:
	for trouble: Trouble in leg.troubles.active:
		var now: TroubleRecord = trouble.now
		if now.kind != _trace:
			continue
		var crew: PackedStringArray = PackedStringArray()
		for member: CrewMember in leg.crew.members:
			crew.append("%d:%.1v" % [member.state, member.position])
		print(
			(
				"%d leg %d %s who %d goods %d count %d part %.2f at %.1v way %.1f boat %.1v v %.1v %s"
				% [
					leg.tick,
					leg.river.leg_index,
					TroubleRecord.Phase.keys()[now.phase],
					now.who,
					now.goods,
					now.count,
					now.progress,
					now.place,
					now.way,
					leg.boat.position,
					leg.boat.velocity,
					" ".join(crew)
				]
			)
		)


## Somebody has to decide something right now, or will in a moment.
static func _has_decision(leg: LegSim) -> bool:
	if leg.troubles.is_busy() or leg.deeds.hanging or leg.is_foggy():
		return true
	var y: float = leg.boat.position.y
	var river: River = leg.river
	for place: float in river.falls + river.bridges:
		if absf(place - y) < 12.0:
			return true
	for deed: Vector3 in river.deeds:
		if absf(deed.z - y) < 12.0:
			return true
	for gate: Vector4 in river.floe_gates:
		if absf(gate.x - y) < 14.0:
			return true
	for whirl: Vector4 in river.whirls:
		if absf(whirl.y - y) < 12.0:
			return true
	for pier: Vector4 in river.piers:
		if pier.y > y - 6.0 and pier.y < y + 26.0:
			return true
	return river.fork_at(y) != null or river.fork_ahead(y, RiverFork.READ) != null


static func _of(sums: Dictionary[String, float], key: String) -> float:
	return sums[key] if sums.has(key) else 0.0


static func _so_far(counts: Dictionary[String, int], key: String) -> int:
	return counts[key] if counts.has(key) else 0
