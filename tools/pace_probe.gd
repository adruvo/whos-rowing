extends SceneTree
## How the time of a leg passes: seconds at the dock, seconds pinned to a bank, and how long
## nothing worth looking at happens on the river. For tuning the pace:
## godot --headless --path . -s res://tools/pace_probe.gd -- [runs] [river|all] [players] [legs]

## A boat that touches a bank and stays within this many meters is pinned.
const HOLD: float = 2.0
## Pins shorter than this (s) are a touch, not a stop.
const TOUCH: float = 1.0
## A crew in sync is cheered every so many strokes, like in GameFeedback.
const CHEER_STREAK: int = 5
const TICKS: float = 30.0
## A scene on the bank begins so far (m) before the boat, like in BankActs.
const LEAD: float = 7.0

var _docks: PackedFloat32Array = PackedFloat32Array()
var _pins: PackedFloat32Array = PackedFloat32Array()
var _quiet: PackedFloat32Array = PackedFloat32Array()
var _river_seconds: float = 0.0


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = words[0].to_int() if words.size() > 0 else 6
	var only: int = words[1].to_int() if words.size() > 1 and words[1] != "all" else -1
	var players: int = words[2].to_int() if words.size() > 2 else 1
	var legs: int = words[3].to_int() if words.size() > 3 else 2
	for style: int in AutoPilot.Style.values():
		_docks.clear()
		_pins.clear()
		_quiet.clear()
		_river_seconds = 0.0
		for river: int in RiverDefs.count():
			if only < 0 or river == only:
				for leg: int in legs:
					for run: int in runs:
						_row(river, leg, 500 + run, players, style as AutoPilot.Style)
		_print(str(AutoPilot.Style.keys()[style]))
	quit(0)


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
	var pinned_at: Vector2 = Vector2.INF
	var pinned: int = 0
	var last: int = 0
	var near: NearMiss = NearMiss.new()
	var shot: LegSnapshot = LegSnapshot.new()
	var none: Array[SimEvent] = []
	while not leg.is_done():
		for slot: int in players:
			inputs[slot] = pilots[slot].step(leg)
		leg.step(inputs)
		if leg.phase == LegSim.Phase.DOCK:
			if leg.tick == 1:
				_docks.append(0.0)
			_docks[_docks.size() - 1] = leg.tick / TICKS
			continue
		if _at_bank(leg):
			if pinned_at == Vector2.INF:
				pinned_at = leg.boat.position
			pinned += 1
		elif pinned_at != Vector2.INF and leg.boat.position.distance_to(pinned_at) > HOLD * 0.5:
			pinned_at = Vector2.INF
		else:
			pinned += 1 if pinned_at != Vector2.INF else 0
		var moved: bool = (
			pinned_at == Vector2.INF or leg.boat.position.distance_to(pinned_at) > HOLD
		)
		if moved:
			if pinned / TICKS > TOUCH:
				_pins.append(pinned / TICKS)
			pinned = 0
			pinned_at = Vector2.INF
		shot.capture(leg, none, 0)
		var seen: bool = near.watch(leg.river, shot, BoatSim.DT) != Vector2.INF
		for event: SimEvent in leg.events:
			seen = seen or _is_worth_a_look(event)
			if event.type == SimEvent.Type.BUMP:
				near.bumped()
		if seen or _passes_something(leg):
			_quiet.append((leg.river_ticks - last) / TICKS)
			last = leg.river_ticks
	_quiet.append((leg.river_ticks - last) / TICKS)
	_river_seconds += leg.river_ticks / TICKS


static func _at_bank(leg: LegSim) -> bool:
	for along: float in BoatSim.HULL_OFFSETS:
		var point: Vector2 = leg.boat.position + leg.boat.forward() * along
		var half: float = leg.river.half_width_at(point.y) - BoatSim.HULL_RADIUS - 0.06
		if absf(point.x - leg.river.center_at(point.y)) > half:
			return true
	return false


## Not the strokes and the small words that come all the time.
static func _is_worth_a_look(event: SimEvent) -> bool:
	match event.type:
		SimEvent.Type.BUMP:
			return event.value > 1.2
		SimEvent.Type.SYNC:
			return roundi(event.value) % CHEER_STREAK == 0
		SimEvent.Type.STROKE, SimEvent.Type.SLIP, SimEvent.Type.CRATE_DROP, SimEvent.Type.CRAB:
			return false
	return true


## A bridge, the landmark of the leg or a scene on the bank goes by.
static func _passes_something(leg: LegSim) -> bool:
	var y: float = leg.boat.position.y
	var step: float = maxf(leg.boat.velocity.y, 0.0) * BoatSim.DT
	for bridge: float in leg.river.bridges:
		if y >= bridge and y - step < bridge:
			return true
	for act: Vector3 in ActPlan.of(leg.river):
		if y >= act.y - LEAD and y - step < act.y - LEAD:
			return true
	var mark: float = BankLife.landmark_place(leg.river).y - 10.0
	return y >= mark and y - step < mark


func _print(style: String) -> void:
	var text: String = "%-9s dock %.1f s" % [style, _mean(_docks)]
	var total: float = 0.0
	for pin: float in _pins:
		total += pin
	text += (
		", pinned %d times, mean %.1f s, p90 %.1f s, worst %.1f s, %.0f %% of the time"
		% [
			_pins.size(),
			_mean(_pins),
			_at(_pins, 0.9),
			_at(_pins, 1.0),
			100.0 * total / maxf(_river_seconds, 1.0)
		]
	)
	var long: float = 0.0
	for gap: float in _quiet:
		long += gap if gap > 15.0 else 0.0
	text += (
		"; quiet p50 %.1f s, p90 %.1f s, worst %.1f s, %.0f %% of the time in gaps over 15 s"
		% [
			_at(_quiet, 0.5),
			_at(_quiet, 0.9),
			_at(_quiet, 1.0),
			100.0 * long / maxf(_river_seconds, 1.0)
		]
	)
	print(text)


static func _mean(values: PackedFloat32Array) -> float:
	var total: float = 0.0
	for value: float in values:
		total += value
	return total / maxf(float(values.size()), 1.0)


static func _at(values: PackedFloat32Array, part: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted: PackedFloat32Array = values.duplicate()
	sorted.sort()
	return sorted[mini(int(part * float(sorted.size())), sorted.size() - 1)]
