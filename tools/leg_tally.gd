extends RefCounted
## Counts what a crew gets to do: the events of the legs, who sat, stood or swam, and how long
## nothing happened that somebody would tell afterwards. Read by tools/crew_probe.gd (bots in one
## process) and by the host of tools/netplay.gd, so a pair can be compared with a crew of four.

const TICKS: float = 30.0
## What people laugh about, shout at or decide together. Strokes and knocks are not among them.
const MOMENTS: Array[int] = [
	SimEvent.Type.SPLASH,
	SimEvent.Type.PULL,
	SimEvent.Type.BONK,
	SimEvent.Type.FALLS,
	SimEvent.Type.DUCKLING,
	SimEvent.Type.CRATE_OVERBOARD,
	SimEvent.Type.CRATE_HOP,
	SimEvent.Type.CRATE_BLAST,
	SimEvent.Type.TIP,
	SimEvent.Type.DEED,
	SimEvent.Type.PRANK,
	SimEvent.Type.TROUBLE,
	SimEvent.Type.CATCH,
	SimEvent.Type.ARM,
	SimEvent.Type.SIGNPOST,
	SimEvent.Type.MILLER,
	SimEvent.Type.ROCK_BREAK,
	SimEvent.Type.KIT,
]

var ticks: int = 0
var counts: Dictionary[String, int] = {}
var states: PackedInt32Array = PackedInt32Array()
var ends: Dictionary[String, int] = {}
var longest: int = 0
var quiet: int = 0

var _since: int = 0
var _seen: int = -1


## Once per tick of a leg, after it.
func read(leg: LegSim) -> void:
	if leg.phase != LegSim.Phase.RIVER:
		_since = 0
		return
	ticks += 1
	_since += 1
	states.resize(CrewMember.State.size())
	for member: CrewMember in leg.crew.members:
		states[member.state] += 1
	for event: SimEvent in leg.events:
		var name: String = _name(event)
		counts[name] = Loose.number(counts, name) + 1
		if MOMENTS.has(event.type):
			longest = maxi(longest, _since)
			_since = 0
	# Longer than a quarter of a minute is a wait.
	quiet += 1 if _since > 15 * int(TICKS) else 0


## For a game that runs by itself, once per frame: reads every tick once. True when the leg is over.
func watch(leg: LegSim) -> bool:
	if leg.tick != _seen:
		_seen = leg.tick
		read(leg)
		if leg.is_done():
			finish(leg.result())
	return leg.is_done()


static func _name(event: SimEvent) -> String:
	var name: String = str(SimEvent.Type.keys()[event.type]).to_lower()
	match event.type:
		SimEvent.Type.TROUBLE:
			name = "t:" + TroubleDefs.IDS[Trouble.kind_of(event.value)]
			name += "/" + str(Trouble.Beat.keys()[Trouble.beat_of(event.value)]).to_lower()
		SimEvent.Type.CATCH:
			name += "/" + str(ThrowSim.End.keys()[ThrowSim.end_of(event.value)]).to_lower()
		SimEvent.Type.BAIL:
			name += "/duck" if event.who >= SimEvent.DUCK else ""
		SimEvent.Type.ARM:
			name += "/" + str(RiverFork.Arm.keys()[event.who]).to_lower()
	return name


func finish(result: LegResult) -> void:
	var end: String = str(LegResult.Outcome.keys()[result.outcome]).to_lower()
	if result.outcome == LegResult.Outcome.DELIVERED:
		end = "won" if result.is_success() else "few"
	ends[end] = Loose.number(ends, end) + 1


func tell(title: String) -> void:
	var minutes: float = maxf(float(ticks) / TICKS / 60.0, 0.01)
	var all: float = 0.0
	for one: int in states:
		all += float(one)
	var shares: PackedStringArray = PackedStringArray()
	for state: int in states.size():
		var word: String = str(CrewMember.State.keys()[state]).to_lower()
		shares.append("%s %.0f%%" % [word, 100.0 * float(states[state]) / maxf(all, 1.0)])
	print(
		(
			"TALLY %s: %.1f min on the river, %s, %s, waits %.0f%%, longest %.0f s"
			% [
				title,
				minutes,
				str(ends),
				", ".join(shares),
				100.0 * float(quiet) / maxf(float(ticks), 1.0),
				float(longest) / TICKS
			]
		)
	)
	var names: Array = counts.keys()
	names.sort()
	var parts: PackedStringArray = PackedStringArray()
	for name: String in names:
		parts.append("%s %.1f" % [name, 10.0 * float(counts[name]) / minutes])
	print("TALLY %s per ten minutes: %s" % [title, ", ".join(parts)])
