extends SceneTree
## Measures the islands and the piers (docs/forks.md), without a screen.
## godot --headless --path . -s res://tools/fork_probe.gd -- <what> [voyages] [players] [rivers]
## what: map (the arms of every river and how much two voyages share), coins | left | right |
## nobody (voyages with crews that choose like that), mute (coins, but no parcel is thrown).
## worth: what a crew that has just sailed expects of the arms, and which it takes.
## trace:mill:left follows an arm, or trace:pier:left the piers, tick by tick.

const SHOPPING: Array[String] = ["high_rails", "repair", "hull_plates", "grippy_deck"]
const CELL: float = 10.0

var _voyages: int = 10
var _players: int = 4
var _rivers: PackedStringArray = RiverDefs.IDS
var _throws: bool = true
## Where the boat is, for the counts of knocks.
var _where: String = ""
## The arm to follow, -1 for none, NONE for the piers.
var _trace: int = -1
## Sums by name, printed at the end of a river.
var _sums: Dictionary[String, float] = {}


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var what: String = args[0] if args.size() > 0 else "map"
	_voyages = args[1].to_int() if args.size() > 1 else _voyages
	_players = args[2].to_int() if args.size() > 2 else _players
	if args.size() > 3:
		_rivers = args[3].split(",")
	if what.begins_with("trace:"):
		_trace = maxi(RiverFork.IDS.find(what.get_slice(":", 1)), 0)
		what = what.get_slice(":", 2)
	if what == "mute":
		_throws = false
		what = "coins"
	for id: String in _rivers:
		var river: int = RiverDefs.index_of(id)
		if what == "map":
			_map(river)
			continue
		if what == "worth":
			_worth(river)
			continue
		_sums.clear()
		var tastes: Array[String] = ["coins", "left", "right", "nobody"]
		for index: int in _voyages:
			_voyage(river, 5000 + index * 41, tastes.find(what) as ArmPilot.Taste)
		_print(id + " " + what)
	quit(0)


func _add(id: String, value: float = 1.0) -> void:
	_sums[id] = _of(id) + value


func _of(id: String) -> float:
	return _sums[id] if _sums.has(id) else 0.0


## What a leg is made of, a word for every ten metres.
static func words(river: River) -> PackedStringArray:
	var list: PackedStringArray = PackedStringArray()
	var y: float = River.DOCK_Y + CELL
	while y < river.finish_y():
		var word: String = str(river.kind_at(y))
		var fork: RiverFork = river.fork_at(y)
		if fork != null:
			word = "arms %d %d" % [fork.left, fork.right]
		for pier: Vector4 in river.piers:
			if absf(pier.y - y) < 15.0:
				word = "pier"
		for trouble: Vector4 in river.troubles:
			if trouble.z >= y - 20.0 and trouble.z < y + CELL:
				word = "trouble %d %d" % [roundi(trouble.x), roundi(trouble.y)]
		list.append(word)
		y += CELL
	return list


## The share of two legs that is the same thing at the same place.
static func shared(a: PackedStringArray, b: PackedStringArray) -> float:
	var same: int = 0
	for index: int in mini(a.size(), b.size()):
		same += 1 if a[index] == b[index] else 0
	return float(same) / float(maxi(maxi(a.size(), b.size()), 1))


## Full decks and hulls between a third and whole.
func _worth(river: int) -> void:
	_sums.clear()
	for index: int in _voyages:
		var voyage: VoyageSim = VoyageSim.new(river, _players, 5000 + index * 41)
		for part: int in RiverDefs.LEGS_PER_RIVER:
			voyage.leg_index = part
			voyage.start_leg()
			var leg: LegSim = voyage.leg
			for crate: CrateState in leg.cargo.crates:
				# Somewhat less than was loaded, as on a real leg.
				if crate.arm == 0 and (crate.id + part) % 4 != 0:
					crate.zone = CrateState.Zone.DECK
			leg.boat.hull = (
				leg.spec.hull_max * (0.35 + 0.65 * float((index * 7 + part * 3) % 10) / 9.0)
			)
			for fork: RiverFork in leg.river.forks:
				var left: float = ArmPilot.worth(leg, fork, -1)
				var right: float = ArmPilot.worth(leg, fork, 1)
				_count(RiverFork.IDS[fork.left], left, left > right)
				_count(RiverFork.IDS[fork.right], right, right >= left)
	print(RiverDefs.IDS[river])
	for id: String in RiverFork.IDS:
		var seen: float = _of(id)
		if seen > 0.0:
			var mean: float = _of(id + " worth") / seen
			print(
				(
					"    %s: %d, worth %.0f, taken %.0f%%"
					% [id, seen, mean, 100.0 * _of(id + " yes") / seen]
				)
			)


func _count(id: String, worth: float, is_taken: bool) -> void:
	_add(id)
	_add(id + " worth", worth)
	_add(id + " yes", 1.0 if is_taken else 0.0)


func _map(river: int) -> void:
	var pairs: Dictionary[String, int] = {}
	var shares: Array[float] = []
	var lost: int = 0
	var piers: int = 0
	for leg: int in RiverDefs.LEGS_PER_RIVER:
		var before: PackedStringArray = PackedStringArray()
		for index: int in _voyages:
			var made: River = RiverGen.generate(river, leg, 5000 + index * 41)
			var now: PackedStringArray = words(made)
			if index > 0:
				shares.append(shared(before, now))
			before = now
			piers += made.piers.size()
			lost += RiverDefs.fork_count(river, leg) - made.forks.size()
			for fork: RiverFork in made.forks:
				var key: Array[int] = [fork.left, fork.right]
				key.sort()
				var id: String = "%s+%s" % [RiverFork.IDS[key[0]], RiverFork.IDS[key[1]]]
				pairs[id] = (pairs[id] if pairs.has(id) else 0) + 1
				if index == 0:
					print(
						(
							"  leg %d: %s at %.0f to %.0f of %.0f, half %.1f"
							% [
								leg + 1,
								id,
								fork.start,
								fork.end,
								made.length,
								made.half_width_at((fork.start + fork.end) * 0.5)
							]
						)
					)
	shares.sort()
	var total: float = 0.0
	for share: float in shares:
		total += share
	print(
		(
			"%s: two voyages share %.0f%% (worst %.0f%%), %.1f piers a leg, %d islands missing, %s"
			% [
				RiverDefs.IDS[river],
				100.0 * total / float(maxi(shares.size(), 1)),
				100.0 * shares[shares.size() - 1],
				float(piers) / float(_voyages * RiverDefs.LEGS_PER_RIVER),
				lost,
				str(pairs)
			]
		)
	)


func _voyage(river: int, seed_value: int, taste: ArmPilot.Taste) -> void:
	var voyage: VoyageSim = VoyageSim.new(river, _players, seed_value)
	voyage.fault.is_on = false
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = []
	for slot: int in _players:
		pilots.append(AutoPilot.new(slot, seed_value, 0.12))
		pilots[slot].arms.taste = taste
		pilots[slot].arms.throws = _throws
		inputs.append(PlayerInput.new())
	var arm: RiverFork.Arm = RiverFork.Arm.NONE
	var hull: float = 0.0
	var entered: int = 0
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
		var aboard: int = leg.cargo.aboard_count()
		voyage.step(inputs)
		if _trace >= 0 and leg.phase == LegSim.Phase.RIVER:
			_follow(leg)
		var here: RiverFork.Arm = leg.river.arm_at(leg.boat.position)
		var is_near: bool = leg.river.is_forked(leg.boat.position.y, RiverFork.LEAD)
		_where = RiverFork.IDS[here] if here != 0 else ("before or after" if is_near else "river")
		for event: SimEvent in leg.events:
			_note(event)
		var now: RiverFork.Arm = leg.river.arm_at(leg.boat.position)
		if now != RiverFork.Arm.NONE and arm != RiverFork.Arm.NONE:
			_add(RiverFork.IDS[now] + " crates", leg.cargo.aboard_count() - aboard)
		if now != arm:
			if arm != RiverFork.Arm.NONE:
				_add(RiverFork.IDS[arm] + " hull", hull - leg.boat.hull)
				_add(RiverFork.IDS[arm] + " seconds", float(leg.river_ticks - entered) / 30.0)
			arm = now
			hull = leg.boat.hull
			entered = leg.river_ticks
			if arm != RiverFork.Arm.NONE:
				var fork: RiverFork = leg.river.fork_at(leg.boat.position.y)
				_add(RiverFork.IDS[arm] + " taken")
				_add(RiverFork.IDS[fork.left] + " offered")
				_add(RiverFork.IDS[fork.right] + " offered")
		if leg.is_done():
			arm = RiverFork.Arm.NONE
			_add("legs")
			_add("mail coins", voyage.last_result.mail_pay)
			_add("coins", voyage.last_result.total())
			_add("tries", leg.mail.tries)
			for crate: CrateState in leg.cargo.crates:
				if crate.arm > 0 and crate.is_aboard():
					_add("finds home")
			_add(_name(LegResult.Outcome.keys(), leg.outcome))
	_add("won", 1.0 if voyage.won else 0.0)


func _follow(leg: LegSim) -> void:
	var at: Vector2 = leg.boat.position
	var line: String = (
		"%d leg %d %.1v v %.1v lane %.1f hull %.0f"
		% [
			leg.tick,
			leg.river.leg_index,
			at,
			leg.boat.velocity,
			leg.river.lane_x_at(at.y),
			leg.boat.hull
		]
	)
	var is_there: bool = _trace > 0 and leg.river.arm_at(at) == _trace
	if _trace == 0:
		var next: int = leg.mail.next_pier(leg.river, at.y - 6.0)
		is_there = next >= 0 and leg.river.piers[next].y - at.y < 30.0
		if is_there:
			line += (
				" pier %v crate %d"
				% [leg.river.piers[next], leg.mail.crate_for(leg.river, next, leg.cargo)]
			)
	if not is_there:
		return
	for event: SimEvent in leg.events:
		var quiet: bool = event.type in [SimEvent.Type.STROKE, SimEvent.Type.SYNC]
		if not quiet:
			print("   %s %d %.1f" % [SimEvent.Type.keys()[event.type], event.who, event.value])
	if leg.tick % 15 != 0:
		return
	for member: CrewMember in leg.crew.members:
		line += " | %d %.1v h%d c%d" % [member.state, member.position, member.held, member.charge]
	for crate: CrateState in leg.cargo.crates:
		if crate.zone == CrateState.Zone.MOORED and absf(crate.position.y - at.y) < 12.0:
			line += " moored %.1v" % leg.boat.to_local(crate.position)
	print(line)


func _note(event: SimEvent) -> void:
	match event.type:
		SimEvent.Type.THROW when event.who < ThrowRecord.PIER:
			_add("thrown")
		SimEvent.Type.CATCH when event.who < ThrowRecord.PIER:
			_add("end " + _name(ThrowSim.End.keys(), ThrowSim.end_of(event.value)))
		SimEvent.Type.CATCH:
			_add("back " + _name(ThrowSim.End.keys(), ThrowSim.end_of(event.value)))
		SimEvent.Type.BUMP:
			_add("bump " + _where)
		SimEvent.Type.SIGNPOST:
			_add("signposts")
		SimEvent.Type.MILLER:
			_add("miller by the crew" if event.value > 0.0 else "miller by himself")


static func _name(names: Array, index: int) -> String:
	return str(names[index])


func _print(title: String) -> void:
	print(
		(
			"%s: won %d of %d, %.0f coins a leg (%.0f mail)"
			% [
				title,
				_of("won"),
				_voyages,
				_of("coins") / maxf(_of("legs"), 1.0),
				_of("mail coins") / maxf(_of("legs"), 1.0)
			]
		)
	)
	for id: String in RiverFork.IDS:
		var taken: float = _of(id + " taken")
		if _of(id + " offered") > 0.0:
			print(
				(
					"    %s: taken %d of %d (%.0f%%), %.0f s, hull -%.0f, crates %+.1f"
					% [
						id,
						taken,
						_of(id + " offered"),
						100.0 * taken / _of(id + " offered"),
						_of(id + " seconds") / maxf(taken, 1.0),
						_of(id + " hull") / maxf(taken, 1.0),
						_of(id + " crates") / maxf(taken, 1.0)
					]
				)
			)
	var names: Array = _sums.keys()
	names.sort()
	var rest: PackedStringArray = PackedStringArray()
	for id: String in names:
		if not (id.get_slice(" ", 0) in RiverFork.IDS):
			rest.append("%s %d" % [id, roundi(_sums[id])])
	print("    " + ", ".join(rest))
