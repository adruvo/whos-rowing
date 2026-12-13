class_name CrewCalls
extends Control
## Talking without a microphone: the call wheel, quick calls on the move keys while
## seated, pointing at a spot, and the bubbles over whoever called.

## This player called something. point is INF when it points nowhere.
signal called(call: int, point: Vector2)

const SWIM_LOOK: float = 24.0
## Seated rowers do not walk, so the move keys shout.
const SEAT_KEYS: Dictionary[StringName, int] = {
	&"move_left": CallDefs.Call.LEFT,
	&"move_right": CallDefs.Call.RIGHT,
	&"move_up": CallDefs.Call.ROW,
	&"move_down": CallDefs.Call.STOP,
}
const DUCK_PITCH: float = 1.5

var my_slot: int = 0

var _world: WorldView
var _wheel: CallWheel = CallWheel.new()
var _bubbles: Array[CallBubble] = []
var _snapshot: LegSnapshot = LegSnapshot.new()
var _quiet_until: int = 0


func _init() -> void:
	name = "CrewCalls"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for index: int in BoatSpec.MAX_SEATS + 2:
		var bubble: CallBubble = CallBubble.new()
		add_child(bubble)
		_bubbles.append(bubble)
	add_child(_wheel)


func setup(world: WorldView) -> void:
	_world = world


func is_open() -> bool:
	return _wheel.visible


func close_wheel() -> void:
	_wheel.close()


## Per frame. enabled is false under a panel and for scripted input.
func update(snapshot: LegSnapshot, enabled: bool) -> void:
	_snapshot = snapshot
	if enabled:
		_read_keys()
	elif is_open():
		close_wheel()
	var delta: float = get_process_delta_time()
	for bubble: CallBubble in _bubbles:
		if bubble.visible:
			bubble.follow(_head_of(bubble.who), size, delta)


## Calls as this player. Returns false when it was too soon after the last one.
func call_out(call: int, point: Vector2 = Vector2.INF) -> bool:
	var now: int = Time.get_ticks_msec()
	if now < _quiet_until:
		return false
	_quiet_until = now + CallDefs.COOLDOWN_MSEC
	if call == CallDefs.Call.LOOK and not point.is_finite():
		point = _interesting_spot()
	show_call(my_slot, call, point)
	called.emit(call, point)
	return true


## Somebody called: a bubble, a whistle, and the mark when it points somewhere.
func show_call(slot: int, call: int, point: Vector2 = Vector2.INF) -> void:
	if not CallDefs.is_valid(call):
		return
	var color: Color = CharacterModel.SHIRTS[slot % CharacterModel.SHIRTS.size()]
	_bubble_for(slot).say(slot, call, color)
	Audio.play_pitched(CallDefs.WHISTLES[call], 1.0 + 0.12 * float(slot % 4))
	_world.wave_at(slot, call)
	if point.is_finite():
		_world.mark_spot(slot, point, color)


## A duck with the wisp says where to go.
func show_duck(seat: int, call: int) -> void:
	_bubble_for(seat + SimEvent.DUCK).say(
		seat + SimEvent.DUCK, call, CharacterModel.DUCK_COLOR.darkened(0.15)
	)
	Audio.play_pitched(CallDefs.WHISTLES[call], DUCK_PITCH)
	Audio.play_sfx(&"quack_short", 0.1)


func _read_keys() -> void:
	if Input.is_action_just_pressed(&"call_wheel") and not is_open():
		_wheel.open()
	if is_open():
		_wheel.track()
		if not Input.is_action_pressed(&"call_wheel"):
			var picked: int = _wheel.picked
			close_wheel()
			if picked >= 0:
				call_out(picked)
		return
	if Input.is_action_just_pressed(&"call_point"):
		call_out(CallDefs.Call.LOOK, _world.spot_under(get_viewport().get_mouse_position()))
	var seated: bool = (
		my_slot < _snapshot.player_state.size()
		and _snapshot.player_state[my_slot] == CrewMember.State.SEATED
	)
	if not seated or _snapshot.phase != LegSim.Phase.RIVER:
		return
	for action: StringName in SEAT_KEYS:
		if Input.is_action_just_pressed(action):
			call_out(SEAT_KEYS[action])
			return


## Without a mouse a pointer finds its own target: a swimmer, lost cargo, the way ahead.
func _interesting_spot() -> Vector2:
	for slot: int in _snapshot.player_state.size():
		if slot != my_slot and _snapshot.player_state[slot] == CrewMember.State.SWIMMING:
			return _snapshot.player_world(slot)
	var best: Vector2 = Vector2.INF
	for id: int in _snapshot.crate_zone.size():
		if _snapshot.crate_zone[id] != CrateState.Zone.WATER:
			continue
		var at: Vector2 = _snapshot.crate_world(id)
		var away: float = at.distance_to(_snapshot.boat_position)
		if away < SWIM_LOOK and away < best.distance_to(_snapshot.boat_position):
			best = at
	if best.is_finite():
		return best
	return _snapshot.boat_position + _snapshot.boat_forward() * 14.0


## Screen position over the head of a speaker.
func _head_of(who: int) -> Vector2:
	if who >= SimEvent.DUCK:
		var seat: Vector2 = BoatSpec.seat_position(who - SimEvent.DUCK)
		return _world.project(_snapshot.local_to_world(seat), 2.6)
	if who < _snapshot.player_state.size():
		var lift: float = 1.6 if _snapshot.player_state[who] == CrewMember.State.SWIMMING else 2.7
		return _world.project(_snapshot.player_world(who), lift)
	return size * 0.5


## The bubble this speaker already has, else a free one, else the first.
func _bubble_for(who: int) -> CallBubble:
	var free: CallBubble = _bubbles[0]
	for bubble: CallBubble in _bubbles:
		if bubble.is_active() and bubble.who == who:
			return bubble
		if not bubble.is_active():
			free = bubble
	return free
