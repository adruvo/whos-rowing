extends SceneTree
## Rows the open river (docs/open-river.md) with bots that know every place of the boat and says how
## far they come, what stops them and how much of it is new, without a screen.
## godot --headless --path . -s res://tools/open_probe.gd -- [runs] [players] [stretches] [trace]
## or -- paper [runs]: nobody rows, a stretch takes as long and is won as often as in the
## measured runs, so many evenings pass in a second.
## stretches: where a run is stopped at the latest. The crew takes the way with the big one every
## other time. Every run knows what the runs before it have met, as the captain's save does.

## Measured: how often a good crew wins stretch 1, 2 and so on, and how long one takes.
const WON: Array[float] = [1.0, 1.0, 0.93, 0.93, 0.7, 0.5, 0.3, 0.25]
const MINUTES: float = 3.2

const SHOPPING: Array[String] = ["repair", "tinker", "fisher"]

var _rowed: float = 0.0
var _trace: bool = false


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_trace = args.has("trace")
	if args.has("paper"):
		_on_paper(args[1].to_int() if args.size() > 1 else 40)
		quit(0)
		return
	var runs: int = args[0].to_int() if args.size() > 0 else 10
	var players: int = args[1].to_int() if args.size() > 1 else 4
	_open(runs, players, args[2].to_int() if args.size() > 2 else 14)
	quit(0)


func _open(runs: int, players: int, most: int) -> void:
	var met: PackedInt32Array = PackedInt32Array()
	var far: PackedInt32Array = PackedInt32Array()
	var stops: Dictionary[String, int] = {}
	var total: float = 0.0
	var fresh_at: float = 0.0
	var longest: float = 0.0
	var dry: int = 0
	for number: int in runs:
		var voyage: VoyageSim = OpenWater.voyage(
			players, 900 + number * 13, OpenRun.NO_WEEK, met, 0, KitDefs.FIRST, 255, dry
		)
		voyage.fault.is_on = false
		var pilots: Array[AutoPilot] = []
		for slot: int in players:
			pilots.append(AutoPilot.new(slot, 100 + number * 17, 0.1))
		while voyage.phase != VoyageSim.Phase.ENDED and voyage.open.number <= most:
			var code: int = voyage.open.code()
			var who: int = MixCode.visitor(code)
			var is_new: bool = MixCode.big(code) and not met.has(MixCode.pairing(code))
			is_new = is_new or who >= 0 and not met.has(VisitorDefs.MET_FROM + who)
			if is_new:
				longest = maxf(longest, total - fresh_at)
				fresh_at = total
			_leg(voyage, pilots)
			total += _rowed
			if voyage.open.is_lost:
				var big: int = MixCode.big(code)
				var why: String = LegResult.Outcome.keys()[voyage.last_result.outcome]
				if voyage.last_result.is_success():
					why = "big " + TroubleDefs.IDS[big]
				elif voyage.last_result.outcome == LegResult.Outcome.DELIVERED:
					why = "few"
				stops[why] = Loose.number(stops, why) + 1
			if _trace:
				_say_leg(voyage, code, is_new)
			_yard(voyage)
			for one: int in voyage.open.seen:
				if not met.has(one):
					met.append(one)
			dry = voyage.open.dry
		far.append(voyage.open.behind())
	var list: Array = Array(far)
	list.sort()
	var six: int = list.filter(func(one: int) -> bool: return one >= 6).size()
	var ten: int = list.filter(func(one: int) -> bool: return one >= 10).size()
	print("O %d players, behind them: %s, 6 or more %d, 10 or more %d" % [players, list, six, ten])
	print("O   lost to %s" % str(stops))
	print(
		(
			"O   %.1f h on the water, %d of %d pairings met, longest wait for a new one %.0f min"
			% [total / 3600.0, met.size(), MixCode.pairings().size(), longest / 60.0]
		)
	)


func _on_paper(runs: int) -> void:
	var met: PackedInt32Array = PackedInt32Array()
	var rng: SimRng = SimRng.new(77)
	var twins: Dictionary[String, int] = {}
	var shared: int = 0
	var now: float = 0.0
	var fresh_at: float = 0.0
	var longest: float = 0.0
	var late: int = 0
	var dry: int = 0
	var visitors: int = 0
	var last_guest: float = 0.0
	for number: int in runs:
		var run: OpenRun = OpenRun.start(900 + number * 13, OpenRun.NO_WEEK, met, dry)
		var before: int = 0
		var goes_on: bool = true
		while goes_on:
			run.pick(run.number % 2)
			var code: int = run.code()
			var place: int = MixCode.make(
				Vector2i(MixCode.river(code), MixCode.leg(code)),
				MixCode.rule(code),
				MixCode.big(code),
				-1,
				0,
				1
			)
			var twin: String = "%d %d" % [before, place]
			# The same two stretches one after the other as in one of the ten runs before.
			shared += (
				1 if before and twins.has(twin) and number - twins[twin] in range(1, 11) else 0
			)
			twins[twin] = number
			before = place
			now += MINUTES
			var who: int = MixCode.visitor(code)
			var is_guest: bool = who >= 0 and not met.has(VisitorDefs.MET_FROM + who)
			if is_guest:
				met.append(VisitorDefs.MET_FROM + who)
			visitors += 1 if is_guest else 0
			if is_guest or MixCode.big(code) and not met.has(MixCode.pairing(code)):
				longest = maxf(longest, now - fresh_at if now < 600.0 else 0.0)
				late += 1 if now - fresh_at > 25.0 and now < 600.0 else 0
				fresh_at = now
				if MixCode.big(code) and not met.has(MixCode.pairing(code)):
					met.append(MixCode.pairing(code))
				if now < 600.0:
					last_guest = now if is_guest else last_guest
			goes_on = run.finish(rng.chance(WON[mini(run.number - 1, WON.size() - 1)]))
		dry = run.dry
	print(
		(
			(
				"O paper: %d runs, %.1f h, %d pairings, last new after %.1f h, "
				+ "wait to hour ten %.0f min (%d over 25), %d twins, "
				+ "%d visitors, the last one of ten hours after %.1f h"
			)
			% [
				runs,
				now / 60.0,
				met.size(),
				fresh_at / 60.0,
				longest,
				late,
				shared,
				visitors,
				last_guest / 60.0
			]
		)
	)


func _say_leg(voyage: VoyageSim, code: int, is_new: bool) -> void:
	print(
		(
			"  %2d %-8s %d %-8s %-9s %s %d of %d, hull %.0f, %.0f s%s"
			% [
				MixCode.number(code),
				RiverDefs.IDS[MixCode.river(code)],
				MixCode.leg(code),
				StageDefs.IDS[MixCode.rule(code)],
				TroubleDefs.IDS[MixCode.big(code)],
				"LOST" if voyage.open.is_lost else "won",
				voyage.last_result.delivered,
				voyage.last_result.needed,
				voyage.hull,
				_rowed,
				"" if is_new else " (known)"
			]
		)
	)


func _leg(voyage: VoyageSim, pilots: Array[AutoPilot]) -> void:
	_rowed = 0.0
	var inputs: Array[PlayerInput] = []
	inputs.resize(voyage.player_count)
	while voyage.phase == VoyageSim.Phase.LEG:
		for slot: int in voyage.player_count:
			inputs[slot] = pilots[slot].step(voyage.leg)
		voyage.step(inputs)
		_rowed += BoatSim.DT


func _yard(voyage: VoyageSim) -> void:
	while VoyageState.is_yard(voyage.phase):
		if voyage.phase == VoyageSim.Phase.SHOP:
			for item: String in SHOPPING:
				while voyage.buy(item) == "":
					pass
		for slot: int in voyage.player_count:
			voyage.set_ready(slot)
			voyage.choose_contract(OpenWater.OFFER + str(voyage.open.number % 2), slot)
		voyage.wait(0.0)
		voyage.wait(Crossroads.LAST_WORD)
