extends SceneTree
## Does the boat keep moving? Rows the legs of every river and prints how long a river takes, how
## much of it the boat crawls (less than 1.5 m/s down the river over five seconds) and where: at the
## ice, leaning on a bank or a rock, or in open water. For keeping solo play lively:
## godot --headless --path . -s res://tools/lively_probe.gd -- [runs] [players] [river|all]

const TICKS: float = 30.0
const WINDOW: int = 150
## Less way (m) than this within the window is a crawl.
const CRAWL: float = 7.5
const ICE_NEAR: float = 9.0

var _seconds: float = 0.0
var _legs: int = 0
var _late: int = 0
var _sunk: int = 0
var _crawl: int = 0
var _ice: int = 0
var _land: int = 0
var _longest: int = 0
var _slowest: float = 0.0


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = words[0].to_int() if words.size() > 0 else 6
	var players: int = words[1].to_int() if words.size() > 1 else 1
	var only: int = words[2].to_int() if words.size() > 2 and words[2] != "all" else -1
	for river: int in RiverDefs.count():
		if only >= 0 and river != only:
			continue
		for style: int in AutoPilot.Style.values():
			_clear()
			for run: int in runs:
				var voyage: VoyageSim = VoyageSim.create(river, players, 500 + run)
				for leg: int in RiverDefs.leg_count(river):
					_row(river, leg, 500 + run, players, style as AutoPilot.Style)
			_print(river, str(AutoPilot.Style.keys()[style]), runs)
	quit(0)


func _clear() -> void:
	_seconds = 0.0
	_legs = 0
	_late = 0
	_sunk = 0
	_crawl = 0
	_ice = 0
	_land = 0
	_longest = 0
	_slowest = 0.0


func _row(
	river: int, leg_index: int, seed_value: int, players: int, style: AutoPilot.Style
) -> void:
	var voyage: VoyageSim = VoyageSim.create(river, players, seed_value)
	voyage.leg_index = leg_index
	voyage.start_leg()
	var leg: LegSim = voyage.leg
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = []
	for slot: int in players:
		pilots.append(AutoPilot.new(slot, seed_value, 0.15))
		pilots[slot].style = style
		inputs.append(PlayerInput.new())
	var way: PackedFloat32Array = PackedFloat32Array()
	var touched: int = -WINDOW
	var crawl: int = 0
	while not leg.is_done():
		for slot: int in players:
			inputs[slot] = pilots[slot].step(leg)
		leg.step(inputs)
		if leg.phase != LegSim.Phase.RIVER:
			continue
		way.append(leg.boat.position.y)
		var now: int = way.size() - 1
		if leg.boat.touch != Vector2.ZERO:
			touched = now
		if now < WINDOW or way[now] - way[now - WINDOW] >= CRAWL:
			crawl = 0
			continue
		crawl += 1
		_crawl += 1
		_longest = maxi(_longest, crawl)
		if _near_ice(leg):
			_ice += 1
		elif now - touched < WINDOW:
			_land += 1
	_legs += 1
	_late += 1 if leg.outcome == LegResult.Outcome.LATE else 0
	_sunk += 1 if leg.outcome == LegResult.Outcome.SUNK else 0
	_seconds += float(leg.river_ticks) / TICKS
	_slowest = maxf(_slowest, float(leg.river_ticks) / TICKS)


static func _near_ice(leg: LegSim) -> bool:
	for gate: Vector4 in leg.river.floe_gates:
		var ahead: float = gate.x - leg.boat.position.y
		if ahead > -ICE_NEAR * 0.5 and ahead < ICE_NEAR * 2.0:
			return true
	return false


func _print(river: int, style: String, runs: int) -> void:
	var ticks: float = maxf(_seconds * TICKS, 1.0)
	print(
		(
			(
				"river %d %-8s river %4.0f s, leg %4.0f s, slowest leg %3.0f s, crawls %4.1f %%"
				+ " (ice %4.1f, land %4.1f, open %4.1f), longest %4.1f s, late %d sunk %d of %d"
			)
			% [
				river,
				style,
				_seconds / float(runs),
				_seconds / float(maxi(_legs, 1)),
				_slowest,
				100.0 * _crawl / ticks,
				100.0 * _ice / ticks,
				100.0 * _land / ticks,
				100.0 * (_crawl - _ice - _land) / ticks,
				_longest / TICKS,
				_late,
				_sunk,
				_legs
			]
		)
	)
