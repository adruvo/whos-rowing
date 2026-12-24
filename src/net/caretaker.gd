class_name Caretaker
extends RefCounted
## Rows on at a guest's own screen while nothing comes from the captain: a short hole in the line, a
## frozen machine, or a captain whose game is gone until somebody else has the helm. It goes on by
## the same rules from the last picture. The own oar is the player's, the others are rowed by
## pilots, and nothing can go wrong meanwhile: the hull keeps, no crate is lost, the finish waits.
##
## Whoever takes the helm goes on with exactly this leg. For everybody else the first picture that
## arrives counts, and what differs fades out instead of jumping.

## Rows on for so long, then the picture comes to rest within SLOW ticks.
const LIMIT: int = 12 * LegSim.TICKS_PER_SECOND
## The same for a captain who is there but stands still: its boat stands still too.
const LIMIT_FROZEN: int = 3 * LegSim.TICKS_PER_SECOND / 2
const SLOW: int = 30
## Share of a difference that is gone after a second, as a rate.
const EASE: float = 2.6
## Farther off than this nobody believes a glide.
const TOO_FAR: float = 25.0
const FINISH_ROOM: float = 5.0

## The voyage as this machine knows it. Null without a usable state.
var voyage: VoyageSim
## The last pictures of it.
var picture: LegSnapshot = LegSnapshot.new()
## Who rows for the others.
var pilots: Dictionary[int, AutoPilot] = {}
## The captain's machine still answers, only its game does not.
var is_frozen: bool = false

var _state: Dictionary = {}
var _key: String = ""
var _players: int = 0
var _limit: int = 0
var _slot: int = 0
var _is_rowing: bool = false
var _ticks: int = 0
var _pace: float = 1.0
var _part: float = 0.0
var _from: LegSnapshot = LegSnapshot.new()
var _inputs: Array[PlayerInput] = []
var _last: PlayerInput = PlayerInput.new()
## Where the boat was drawn last, and how far the drawn one still is from the true one.
var _drawn: Vector3 = Vector3.ZERO
var _slip: Vector3 = Vector3.ZERO


## Everything that takes time happens here, at the start of a leg.
func prepare(state: Dictionary, players: int, limit: int, slot: int) -> void:
	_state = state
	_players = players
	_limit = limit
	_slot = slot
	var key: String = (
		VoyageState.leg_key(state) + str([players, VoyageState.number(state, "phase")])
	)
	if _is_rowing or (voyage != null and key == _key):
		return
	_key = key
	voyage = null
	if VoyageState.number(state, "phase") == VoyageSim.Phase.LEG:
		voyage = VoyageSim.handed_over(
			VoyageState.dictionary(state, "save"), players, limit, true, null
		)


func is_rowing() -> bool:
	return _is_rowing


## The leg goes on from here. at: the tick that is on screen. Returns false when it cannot.
func start(newest: LegSnapshot, shown: LegSnapshot, at: float) -> bool:
	if voyage == null or voyage.leg == null or newest.leg != voyage.leg_index:
		return false
	if newest.phase == LegSim.Phase.DONE or newest.player_state.size() > _players:
		return false
	var leg: LegSim = voyage.leg
	if newest.player_state.size() != leg.player_count():
		return false
	var last: LegSnapshot = LegSnapshot.new()
	last.copy_from(newest)
	# The own hands are ahead of the captain's last word.
	if _slot < shown.player_state.size() and _slot < last.player_state.size():
		last.player_state[_slot] = shown.player_state[_slot]
		last.player_position[_slot] = shown.player_position[_slot]
		last.player_facing[_slot] = shown.player_facing[_slot]
		last.oar_phase[_slot] = shown.oar_phase[_slot]
		last.oar_progress[_slot] = shown.oar_progress[_slot]
		last.oar_direction[_slot] = shown.oar_direction[_slot]
	if not LegResume.apply(leg, last):
		return false
	# Nobody makes trouble while nobody can answer. Whoever takes the helm lets them go on.
	leg.troubles.is_paused = true
	pilots.clear()
	_inputs.clear()
	CrewInputs.fit(_inputs, _players)
	for slot: int in _players:
		if newest.player_state[slot] == CrewMember.State.AWAY:
			voyage.set_away(slot, true)
		elif slot != _slot:
			pilots[slot] = AutoPilot.new(slot, 3 + slot)
	leg.adopt_input(_slot, _last)
	_is_rowing = true
	_ticks = 0
	_pace = 1.0
	_part = 0.0
	picture.capture(leg, [], 0)
	for tick: int in clampi(roundi(at) - newest.tick, 1, 12):
		_step(_last)
	return true


## The own input of every tick, also while nobody needs this: it begins with the last one.
func watch(input: PlayerInput) -> void:
	_last.copy_from(input)


## One input tick. Returns what happened on it.
func step(input: PlayerInput) -> Array[SimEvent]:
	_ticks += 1
	var rest: int = (LIMIT_FROZEN if is_frozen else LIMIT) - _ticks
	_pace = clampf(_pace + (0.06 if rest > 0 else -1.0 / float(SLOW)), 0.0, 1.0)
	_part += _pace
	if _part < 1.0:
		return []
	_part -= 1.0
	return _step(input)


## The moment on screen. alpha: the share of the next input tick that has passed.
func show(shown: LegSnapshot, alpha: float) -> void:
	shown.blend(_from, picture, _part + _pace * alpha)


## The boat is drawn from another source from now on: it starts where it was drawn before.
func ease_from(shown: LegSnapshot) -> void:
	_slip = _drawn - _pose(shown)
	_slip.z = wrapf(_slip.z, -PI, PI)
	if Vector2(_slip.x, _slip.y).length() > TOO_FAR:
		_slip = Vector3.ZERO
	_move(shown)


## Call for every picture that is drawn: what is left of the difference fades out.
func ease_back(shown: LegSnapshot, delta: float) -> void:
	_slip *= exp(-EASE * delta)
	_move(shown)


func stop() -> void:
	if not _is_rowing:
		return
	_is_rowing = false
	is_frozen = false
	voyage = null
	prepare(_state, _players, _limit, _slot)


## This player has the helm: the leg is the real one from now on. Null when there is none.
func hand_over() -> VoyageSim:
	var mine: VoyageSim = voyage if _is_rowing else null
	if mine != null:
		mine.leg.troubles.is_paused = false
	_is_rowing = false
	voyage = null
	return mine


func _step(input: PlayerInput) -> Array[SimEvent]:
	var leg: LegSim = voyage.leg
	_last.copy_from(input)
	if leg.boat.position.y > leg.river.finish_y() - FINISH_ROOM:
		_from.copy_from(picture)
		return []
	_inputs[_slot].copy_from(input)
	for slot: int in pilots:
		_inputs[slot].copy_from(pilots[slot].step(leg))
	var hull: float = leg.boat.hull
	var dock_ticks: int = leg.dock_ticks_left
	var zones: PackedInt32Array = PackedInt32Array()
	var places: PackedVector2Array = PackedVector2Array()
	for crate: CrateState in leg.cargo.crates:
		zones.append(crate.zone)
		places.append(crate.position)
	leg.step(_inputs)
	var is_over: bool = leg.is_done()
	if is_over:
		# Sunk or too late: that is for the captain to say, not for a stand-in.
		leg.phase = LegSim.Phase.RIVER
		leg.outcome = LegResult.Outcome.NONE
		leg.river_ticks = mini(leg.river_ticks, leg.par_ticks())
	leg.boat.hull = hull
	leg.dock_ticks_left = maxi(dock_ticks, 2)
	for crate: CrateState in leg.cargo.crates:
		_keep(leg, crate, zones[crate.id] as CrateState.Zone, places[crate.id])
	var swap: LegSnapshot = _from
	_from = picture
	picture = swap
	picture.capture(leg, [], 0)
	picture.leg = voyage.leg_index
	return [] if is_over else leg.events


func _keep(leg: LegSim, crate: CrateState, was: CrateState.Zone, place: Vector2) -> void:
	if was == CrateState.Zone.DECK and crate.zone == CrateState.Zone.WATER:
		if not leg.cargo.place_on_deck(crate, place * 0.9):
			crate.zone = CrateState.Zone.WATER
	elif was == CrateState.Zone.WATER and crate.zone == CrateState.Zone.LOST:
		crate.zone = CrateState.Zone.WATER
		crate.position = place


func _move(shown: LegSnapshot) -> void:
	shown.boat_position += Vector2(_slip.x, _slip.y)
	shown.boat_heading += _slip.z
	_drawn = _pose(shown)


func _pose(shown: LegSnapshot) -> Vector3:
	return Vector3(shown.boat_position.x, shown.boat_position.y, shown.boat_heading)
