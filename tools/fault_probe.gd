extends SceneTree
## Whose fault was it, in numbers (docs/whose-fault.md): rows the legs of every river with crews of
## bots that do their errands, and the same legs again with everybody at the oar. Prints how many
## legs have errands, how many of those get done, what they cost in crates, how long the river court
## takes and how big its packets are.
## godot --headless --path . -s res://tools/fault_probe.gd -- [runs] [players or 0 for 2 to 4]
##     [errands]   only these, one a leg, for those the draw brings too rarely: fisher,overboard

const STEP: float = 1.0 / 30.0

var _legs: int = 0
var _with: int = 0
var _given: PackedInt32Array = PackedInt32Array()
var _done: PackedInt32Array = PackedInt32Array()
## Crates that the same leg brought home more without the errand, shared among its holders.
var _cost: PackedFloat32Array = PackedFloat32Array()
var _legs_done: int = 0
var _crates: int = 0
var _plain: int = 0
var _loaded: int = 0
var _sunk: int = 0
var _plain_sunk: int = 0
var _courts: int = 0
var _pictures: int = 0
var _seconds: PackedFloat32Array = PackedFloat32Array()
var _bytes: int = 0
var _worn: Dictionary[int, int] = {}
var _forced: PackedInt32Array = PackedInt32Array()
var _turn: int = 0


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = maxi(words[0].to_int() if words.size() > 0 else 2, 1)
	var only: int = words[1].to_int() if words.size() > 1 else 0
	for id: String in words[2].split(",") if words.size() > 2 else PackedStringArray():
		_forced.append(ErrandDefs.IDS.find(id))
	_given.resize(ErrandDefs.count())
	_done.resize(ErrandDefs.count())
	_cost.resize(ErrandDefs.count())
	for players: int in [only] if only > 0 else [2, 3, 4]:
		_clear()
		for river: int in RiverDefs.count():
			for run: int in runs:
				_row_river(river, players, 700 + run)
		_print(players)
	for errand: int in ErrandDefs.count():
		print(
			(
				"  %-13s given %3d done %3d, crates lost %.2f a leg"
				% [
					ErrandDefs.IDS[errand],
					_given[errand],
					_done[errand],
					_cost[errand] / maxf(_given[errand], 1.0)
				]
			)
		)
	print("PROBE OK")
	quit()


func _clear() -> void:
	_legs = 0
	_with = 0
	_legs_done = 0
	_crates = 0
	_plain = 0
	_loaded = 0
	_sunk = 0
	_plain_sunk = 0
	_courts = 0
	_pictures = 0
	_seconds.clear()
	_bytes = 0
	_worn.clear()


func _row_river(river: int, players: int, seed_value: int) -> void:
	var voyage: VoyageSim = VoyageSim.create(river, players, seed_value)
	voyage.fault.secret = seed_value * 7919 + river * 31 + players
	var plain: VoyageSim = VoyageSim.create(river, players, seed_value)
	plain.fault.is_on = false
	for leg: int in range(1, voyage.leg_total):
		for one: VoyageSim in [voyage, plain]:
			one.phase = VoyageSim.Phase.LEG
			one.leg_index = leg
			one.hull = -1.0
			one.start_leg()
		_force(voyage)
		_row(voyage, seed_value)
		_row(plain, seed_value)
		_legs += 1
		var errands: ErrandSim = voyage.fault.errands
		_with += 1 if not errands.holders().is_empty() else 0
		var any: bool = false
		for slot: int in errands.holders():
			_given[errands.errands[slot]] += 1
			_done[errands.errands[slot]] += 1 if errands.is_done(slot) else 0
			any = any or errands.is_done(slot)
		var less: int = plain.last_result.delivered - voyage.last_result.delivered
		for slot: int in errands.holders():
			_cost[errands.errands[slot]] += float(less) / float(errands.holders().size())
		_legs_done += 1 if any else 0
		_loaded += voyage.last_result.loaded
		_crates += voyage.last_result.delivered
		_plain += plain.last_result.delivered
		_sunk += 0 if voyage.last_result.is_success() else 1
		_plain_sunk += 0 if plain.last_result.is_success() else 1
		_hold_court(voyage, seed_value + leg)


## The next of the wanted errands that this leg has room for, and nothing else.
func _force(voyage: VoyageSim) -> void:
	if _forced.is_empty():
		return
	var errands: ErrandSim = voyage.fault.errands
	errands.errands.fill(ErrandSim.NONE)
	for attempt: int in _forced.size():
		_turn += 1
		var errand: int = _forced[_turn % _forced.size()]
		if ErrandSim.fits(errand, voyage.leg, voyage.player_count):
			errands.give(_turn % voyage.player_count, errand)
			return


func _row(voyage: VoyageSim, seed_value: int) -> void:
	var pilots: Array[ErrandPilot] = []
	var inputs: Array[PlayerInput] = []
	for slot: int in voyage.player_count:
		var pilot: ErrandPilot = ErrandPilot.new(slot, seed_value, 0.12)
		pilot.take(voyage.fault.errands.errands[slot])
		pilot.say = func(call: int) -> void: voyage.hear(slot, call)
		pilots.append(pilot)
		inputs.append(PlayerInput.new())
	while voyage.phase == VoyageSim.Phase.LEG:
		for slot: int in voyage.player_count:
			pilots[slot].is_done = voyage.fault.errands.is_done(slot)
			inputs[slot] = pilots[slot].step(voyage.leg)
		voyage.step(inputs)


## Everybody points after two to seven seconds, as people who talk to each other do.
func _hold_court(voyage: VoyageSim, seed_value: int) -> void:
	if not voyage.fault.is_sitting():
		return
	_courts += 1
	_pictures += voyage.fault.court.pictures.size()
	var dice: SimRng = SimRng.new(seed_value)
	var when: PackedFloat32Array = PackedFloat32Array()
	for slot: int in voyage.player_count:
		when.append(dice.range_float(2.0, 7.0))
	var clock: float = 0.0
	while voyage.fault.is_sitting():
		var state: Dictionary = voyage.fault.court.to_state()
		_bytes = maxi(_bytes, var_to_bytes(state).size())
		for slot: int in voyage.player_count:
			if when[slot] > 0.0 and clock >= when[slot]:
				when[slot] = -1.0
				voyage.fault.court.point(slot, ErrandPilot.suspect_of(state, slot, dice))
		voyage.wait(STEP)
		clock += STEP
	_seconds.append(clock)
	var worn: int = voyage.fault.bucket
	_worn[worn] = _worn.get(worn, 0) + 1


func _print(players: int) -> void:
	var total: float = 0.0
	var longest: float = 0.0
	for seconds: float in _seconds:
		total += seconds
		longest = maxf(longest, seconds)
	print(
		(
			"%d players, %d legs: errands in %.0f %%, one done in %.0f %% of those"
			% [players, _legs, 100.0 * _with / _legs, 100.0 * _legs_done / maxi(_with, 1)]
		)
	)
	print(
		(
			"  crates %d of %d, without errands %d (cost %.1f %%), sunk or late %d against %d"
			% [
				_crates,
				_loaded,
				_plain,
				100.0 * (_plain - _crates) / maxf(_plain, 1.0),
				_sunk,
				_plain_sunk
			]
		)
	)
	print(
		(
			"  court after %.0f %% of legs, %.1f pictures, %.1f s, longest %.1f s, state %d bytes"
			% [
				100.0 * _courts / _legs,
				float(_pictures) / maxi(_courts, 1),
				total / maxi(_seconds.size(), 1),
				longest,
				_bytes
			]
		)
	)
	print("  bucket by slot: %s, letter %d bytes" % [_worn, SecretLetter.SIZE])
