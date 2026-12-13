class_name Game
extends Control
## The game scene. Runs a voyage as solo player or host (owns the VoyageSim, steps it at a
## fixed rate, sends snapshots) or as a crew guest (sends input, shows what the host
## sends). Everything on screen is drawn from LegSnapshots and one state dictionary, so
## all three modes share the same view code.

const SNAPSHOT_EVERY: int = 2
const EVENT_MEMORY: int = SnapshotCodec.MAX_EVENTS

## The voyage, on the host and in solo games. Null for guests.
var voyage: VoyageSim
## What the panels and the HUD show: phase, coins, upgrades, result. Same keys in all modes.
var state: Dictionary = {}
## Set by tools: slots played by an AutoPilot instead of the keyboard.
var pilots: Dictionary[int, AutoPilot] = {}
var world: WorldView = WorldView.new()
var hud: Hud = Hud.new()

var _ticker: FixedTick = FixedTick.new(LegSim.TICKS_PER_SECOND)
var _inputs: Array[PlayerInput] = []
var _my_input: PlayerInput = PlayerInput.new()
var _from: LegSnapshot = LegSnapshot.new()
var _to: LegSnapshot = LegSnapshot.new()
var _shown: LegSnapshot = LegSnapshot.new()
var _blend: float = 1.0
var _river: River
var _river_key: String = ""
var _boat_key: String = ""
var _recent: Array[SimEvent] = []
var _event_seq: int = 0
var _seen_seq: int = 0
var _feedback: GameFeedback
var _panel: GamePanel
var _panel_phase: int = -1
var _pause_menu: PauseMenu
var _leaving: bool = false
var _input_source: Callable = Callable()
var _input_urgent: Callable = Callable()
var _input_ticker: FixedTick = FixedTick.new(LegSim.TICKS_PER_SECOND)
var _recorded: bool = false
var _new_hats: PackedStringArray = PackedStringArray()
var _net: NetSession
## Host: the numbered inputs of every guest. Guest: playback and prediction.
var _queues: Dictionary[int, InputQueue] = {}
var _guest: GuestView
var _mode: GameSession.Mode = GameSession.Mode.SOLO


func _ready() -> void:
	add_child(world)
	add_child(hud)
	_feedback = GameFeedback.new(world, hud)
	_mode = GameSession.mode
	_net = GameSession.net if _mode != GameSession.Mode.SOLO else null
	_feedback.allow_hit_stop = _mode == GameSession.Mode.SOLO
	_feedback.my_slot = my_slot()
	Audio.music.play(MusicBook.GAME)
	if _net != null:
		_net.closed.connect(_on_net_closed)
	if _mode == GameSession.Mode.CLIENT:
		_guest = GuestView.new()
		_net.voyage_received.connect(_apply_state)
		_net.snapshot_received.connect(_on_snapshot)
		hud.set_banner(tr("NET_WAITING_HOST"))
		if not GameSession.pending_state.is_empty():
			_apply_state(GameSession.pending_state)
			GameSession.pending_state = {}
		return
	if _net != null:
		_net.input_received.connect(_on_remote_input)
		_net.command_received.connect(_on_remote_command)
		_net.roster_changed.connect(publish)
		_net.lock()
	_start_voyage()


func _process(delta: float) -> void:
	if _net != null:
		_net.poll()
	if voyage != null and voyage.phase == VoyageSim.Phase.LEG:
		for tick: int in _ticker.advance(delta):
			_tick()
		_blend = _ticker.alpha()
	if _guest != null:
		if not _process_guest(delta):
			return
	elif _river == null or _to.oar_phase.is_empty():
		return
	else:
		_shown.blend(_from, _to, _blend)
	world.render(_shown, delta)
	var wild: float = world.wildness(_shown)
	Audio.set_river(wild, delta)
	var rowing: bool = _shown.phase == LegSim.Phase.RIVER and _panel == null
	Audio.music.set_levels(RiverMood.levels(rowing, _shown.sync_meter, wild))
	_update_hud()


## A guest's frame: own input first, so it shows on this very frame, then the playback.
func _process_guest(delta: float) -> bool:
	var ticks: int = _input_ticker.advance(delta)
	if ticks == 0 and _is_stroke_waiting() and _input_ticker.rush():
		ticks = 1
	for tick: int in ticks:
		_read_local_input()
		_net.send_input(_my_input)
		_guest.predictor.step(_net.input_number, _my_input)
		for event: SimEvent in _guest.predictor.events:
			_feedback.handle(event, _shown)
	if _river == null or not _guest.show(_shown, delta, _input_ticker.alpha()):
		return false
	for event: SimEvent in _guest.take_events():
		_feedback.handle(event, _shown)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and _pause_menu == null:
		get_viewport().set_input_as_handled()
		open_pause()
		return
	if _pause_menu != null or _panel != null:
		return
	if event.is_action_pressed(&"interact"):
		_my_input.press_interact()
	elif event.is_action_pressed(&"grab"):
		_my_input.press_grab()
	elif event.is_action_pressed(&"honk"):
		_my_input.press_honk()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		var solo: bool = _mode == GameSession.Mode.SOLO
		if is_node_ready() and solo and _panel == null and not DevTools.is_automated():
			open_pause.call_deferred()


func my_slot() -> int:
	return GameSession.my_slot()


func snapshot() -> LegSnapshot:
	return _to


## The snapshot on screen, blended between the last two.
func shown() -> LegSnapshot:
	return _shown


## Playback and prediction of a guest, null on the host and in solo games.
func guest_view() -> GuestView:
	return _guest


func river() -> River:
	return _river


## Replaces the keyboard for this player: called every input tick with the latest
## snapshot, returns the input to use. urgent tells each frame whether a button went down
## since the last call. For scripted playtests.
func set_input_source(source: Callable, urgent: Callable = Callable()) -> void:
	_input_source = source
	_input_urgent = urgent


func current_panel() -> GamePanel:
	return _panel


func is_pause_open() -> bool:
	return _pause_menu != null


## Bytes sent and received by the network session, for the bandwidth report.
func net_bytes() -> Vector2i:
	return Vector2i(_net.bytes_sent, _net.bytes_received) if _net != null else Vector2i.ZERO


func open_pause() -> void:
	if _pause_menu != null or _leaving or SceneRouter.is_transitioning:
		return
	if _mode == GameSession.Mode.SOLO:
		get_tree().paused = true
	Events.pause_changed.emit(true)
	_pause_menu = PauseMenu.new()
	_pause_menu.resumed.connect(_on_resumed)
	_pause_menu.menu_requested.connect(leave_to_menu)
	var below: Control = _panel if _panel != null else hud
	UiOverlay.open(below, _pause_menu, self)


## A player (this one or, on the host, a guest) is done with the result or the shop.
func command_ready(slot: int = -1) -> void:
	if voyage == null:
		_net.send_command(NetSession.Command.READY)
		return
	var old_leg: int = voyage.leg_index
	voyage.set_ready(my_slot() if slot < 0 else slot)
	if voyage.phase == VoyageSim.Phase.LEG and voyage.leg_index != old_leg:
		_begin_leg()
	publish()


func command_buy(id: String) -> void:
	if voyage == null:
		_net.send_command(NetSession.Command.BUY, id)
		return
	if not voyage.buy(id).is_empty():
		Audio.play_ui(&"ui_error")
	publish()


func leave_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	if state.get("phase", -1) != VoyageSim.Phase.ENDED and _mode == GameSession.Mode.SOLO:
		_save_voyage()
	Save.save_game()
	GameSession.leave()
	Audio.stop_river()
	SceneRouter.go_to_menu()


## Shows the voyage's current leg from its start. For tools that jump between legs.
func play_leg_again() -> void:
	_begin_leg()
	publish()


func play_again() -> void:
	if voyage == null:
		return
	_recorded = false
	_start_voyage()


func _start_voyage() -> void:
	var players: int = GameSession.player_count()
	var limit: int = RiverDefs.DEMO_LEGS if Platform.entitlements.is_demo() else 0
	voyage = null
	if _mode == GameSession.Mode.SOLO and not GameSession.resume.is_empty():
		voyage = VoyageSim.from_dict(GameSession.resume, 1, limit)
		GameSession.resume = {}
	if voyage == null:
		var seed_value: int = GameSession.seed_value
		if seed_value == 0:
			seed_value = int(Time.get_unix_time_from_system()) ^ (Time.get_ticks_usec() << 8)
		voyage = VoyageSim.new(GameSession.river_index, players, seed_value & 0x7FFFFFFF, limit)
		SaveProfile.set_voyage(Save.data, {})
	_inputs.clear()
	for slot: int in players:
		_inputs.append(PlayerInput.new())
	if voyage.phase == VoyageSim.Phase.LEG:
		_begin_leg()
	else:
		# A resumed voyage opens in the boatyard, with the next river as backdrop.
		voyage.leg = _preview_leg()
		_capture_fresh()
	publish()


## The leg after the saved one, only to have something to draw behind the shop.
func _preview_leg() -> LegSim:
	var river: River = RiverGen.generate(voyage.river_index, voyage.leg_index, voyage.seed_value)
	var spec: BoatSpec = BoatSpec.from_upgrades(voyage.upgrades, voyage.player_count)
	return LegSim.new(river, spec, voyage.player_count, PackedInt32Array(), SimRng.new(1))


func _begin_leg() -> void:
	_ticker.reset()
	_recent.clear()
	_event_seq = 0
	_seen_seq = 0
	_capture_fresh()


func _capture_fresh() -> void:
	_to.capture(voyage.leg, _recent, _event_seq)
	_to.leg = voyage.leg_index
	_from.copy_from(_to)
	_blend = 1.0


func _tick() -> void:
	var leg: LegSim = voyage.leg
	_read_local_input()
	_inputs[my_slot()].copy_from(_my_input)
	for slot: int in pilots:
		if slot < _inputs.size():
			_inputs[slot].copy_from(pilots[slot].step(leg))
	for slot: int in _queues:
		if slot < _inputs.size():
			_inputs[slot].copy_from(_queues[slot].pop())
	voyage.step(_inputs)
	var swap: LegSnapshot = _from
	_from = _to
	_to = swap
	for event: SimEvent in leg.events:
		_event_seq += 1
		_recent.append(event)
	while _recent.size() > EVENT_MEMORY:
		_recent.pop_front()
	_to.capture(leg, _recent, _event_seq)
	_to.leg = voyage.leg_index
	for slot: int in _queues:
		if slot < _to.player_ack.size():
			_to.player_ack[slot] = _queues[slot].acked
	for event: SimEvent in leg.events:
		_feedback.handle(event, _to)
	_seen_seq = _event_seq
	if _net != null and leg.tick % SNAPSHOT_EVERY == 0:
		_net.send_snapshot(SnapshotCodec.encode(_to))
	if voyage.phase != VoyageSim.Phase.LEG:
		if _net != null:
			_net.send_snapshot(SnapshotCodec.encode(_to))
		publish()


## True when an oar button went down since the last input tick. A guest then does not wait
## for the next tick, its own oar moves on this frame.
func _is_stroke_waiting() -> bool:
	if _input_source.is_valid():
		var waiting: bool = _input_urgent.is_valid() and _input_urgent.call()
		return waiting
	if _pause_menu != null or _panel != null:
		return false
	var limit: float = OarSim.HOLD_THRESHOLD
	if _my_input.row <= limit and Input.get_action_strength(&"action_primary") > limit:
		return true
	return _my_input.back <= limit and Input.get_action_strength(&"action_secondary") > limit


func _read_local_input() -> void:
	if _input_source.is_valid():
		var scripted: PlayerInput = _input_source.call(_to)
		_my_input.copy_from(scripted)
		return
	var blocked: bool = _pause_menu != null or _panel != null
	_my_input.row = 0.0 if blocked else Input.get_action_strength(&"action_primary")
	_my_input.back = 0.0 if blocked else Input.get_action_strength(&"action_secondary")
	_my_input.move = (
		Vector2.ZERO
		if blocked
		else Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	)


## Builds the state dictionary from the voyage, applies it here and sends it to guests.
func publish() -> void:
	if voyage == null:
		return
	var leg: LegSim = voyage.leg
	var hats: Array = []
	for slot: int in voyage.player_count:
		hats.append(_hat_of(slot))
	var fresh: Dictionary = {
		"phase": int(voyage.phase),
		"river": voyage.river_index,
		"seed": voyage.seed_value,
		"leg": voyage.leg_index,
		"legs": voyage.leg_total,
		"players": voyage.player_count,
		"coins": voyage.coins,
		"hull": roundi(voyage.hull_now()),
		"hull_max": roundi(voyage.hull_max()),
		"upgrades": voyage.upgrades.duplicate(),
		"ready": Array(voyage.ready),
		"result": voyage.last_result.to_dict(),
		"won": voyage.won,
		"demo": voyage.demo_capped,
		"earned": voyage.earned,
		"delivered": voyage.delivered,
		"swims": voyage.swims,
		"synced": voyage.synced,
		"hats": hats,
		"seats": Array(leg.seat_owner),
		"tick": leg.tick,
	}
	if _net != null:
		_net.send_voyage(fresh)
	if voyage.phase != VoyageSim.Phase.LEG:
		_save_voyage()
	_apply_state(fresh)


func _hat_of(slot: int) -> String:
	if _net != null and slot < _net.roster.size():
		var raw: Variant = _net.roster[slot].get("hat", 0)
		if raw is int:
			var index: int = raw
			return HatDefs.IDS[clampi(index, 0, HatDefs.count() - 1)]
	return SaveProfile.hat(Save.data)


## Shows a voyage state: rebuilds the river when the leg changed, opens the right panel.
func _apply_state(fresh: Dictionary) -> void:
	state = fresh
	var key: String = "%d/%d/%d" % [state_int("river"), state_int("leg"), state_int("seed")]
	if key != _river_key:
		_river_key = key
		_build_world()
	var boat_key: String = (
		"%s/%s/%s/%s"
		% [key, str(state.get("upgrades")), str(state.get("seats")), str(state.get("hats"))]
	)
	if boat_key != _boat_key:
		_boat_key = boat_key
		_build_boat()
	hud.set_coins(state_int("coins"))
	_feedback.my_slot = my_slot()
	var phase: int = state_int("phase")
	if phase == VoyageSim.Phase.ENDED:
		_record_voyage()
	if phase != _panel_phase:
		_open_panel(phase)
	elif _panel is ResultPanel:
		var result_panel: ResultPanel = _panel
		result_panel.refresh(state)
	elif _panel is ShopPanel:
		var shop_panel: ShopPanel = _panel
		shop_panel.refresh(state)


func _build_world() -> void:
	_river = RiverGen.generate(state_int("river"), state_int("leg"), state_int("seed"))
	world.setup_leg(_river)
	hud.set_title(RiverDefs.name_key(state_int("river")), state_int("leg"), state_int("legs"))
	var marks: PackedFloat32Array = PackedFloat32Array()
	var span: float = maxf(_river.finish_y() - River.DOCK_Y, 1.0)
	for y: float in _river.bridges + _river.falls:
		marks.append((y - River.DOCK_Y) / span)
	hud.set_marks(marks)
	if _mode == GameSession.Mode.CLIENT:
		var horn: bool = _upgrades().get("horn", 0) != 0
		_to = LegSnapshot.new()
		_guest.begin_leg(state_int("leg"), my_slot(), _river, horn)


func _build_boat() -> void:
	var seats: PackedInt32Array = PackedInt32Array()
	var raw_seats: Variant = state.get("seats", [])
	if raw_seats is Array:
		var list: Array = raw_seats
		for seat: Variant in list:
			if seat is int:
				var owner_slot: int = seat
				seats.append(owner_slot)
	var hats: PackedStringArray = PackedStringArray()
	var raw_hats: Variant = state.get("hats", [])
	if raw_hats is Array:
		var list: Array = raw_hats
		for hat: Variant in list:
			hats.append(str(hat))
	world.setup_boat(seats, _upgrades(), hats)


func _upgrades() -> Dictionary:
	var raw: Variant = state.get("upgrades", {})
	if raw is Dictionary:
		var upgrades: Dictionary = raw
		return upgrades
	return {}


func _on_snapshot(bytes: PackedByteArray) -> void:
	if _river != null and _guest.receive(bytes):
		_to = _guest.newest


func _on_remote_input(slot: int, number: int, input: PlayerInput) -> void:
	if slot > 0 and slot < _inputs.size():
		if not _queues.has(slot):
			_queues[slot] = InputQueue.new()
		_queues[slot].push(number, input)


func _on_remote_command(slot: int, command: int, argument: String) -> void:
	if command == NetSession.Command.READY:
		command_ready(slot)
	elif command == NetSession.Command.BUY:
		command_buy(argument)


func _on_net_closed(reason: String) -> void:
	Events.toast_requested.emit(reason)
	leave_to_menu()


func _update_hud() -> void:
	if world.crate_count() != _shown.crate_type.size():
		world.setup_crates(_shown.crate_type)
	var span: float = maxf(_river.finish_y() - River.DOCK_Y, 1.0)
	var me: int = my_slot()
	var seated: bool = (
		me < _shown.player_state.size() and _shown.player_state[me] == CrewMember.State.SEATED
	)
	hud.update_leg(_shown, (_shown.boat_position.y - River.DOCK_Y) / span, me if seated else -1)
	GameHints.apply(hud, _shown, me)


func _open_panel(phase: int) -> void:
	_panel_phase = phase
	if _panel != null:
		UiOverlay.close(_panel)
		_panel = null
	match phase:
		VoyageSim.Phase.RESULT:
			var result: ResultPanel = ResultPanel.new()
			result.setup(state)
			result.continue_pressed.connect(command_ready)
			_panel = result
			Audio.play_sfx(&"fanfare")
		VoyageSim.Phase.SHOP:
			var shop: ShopPanel = ShopPanel.new()
			shop.setup(state)
			shop.buy_pressed.connect(command_buy)
			shop.continue_pressed.connect(command_ready)
			_panel = shop
		VoyageSim.Phase.ENDED:
			var end: EndPanel = EndPanel.new()
			end.setup(state, _new_hats, voyage != null)
			end.again_pressed.connect(play_again)
			end.menu_pressed.connect(leave_to_menu)
			_panel = end
			var won: bool = state.get("won", false) == true
			Audio.music.sting(MusicBook.WON if won else MusicBook.LOST)
	if _panel != null:
		hud.set_banner("")
		UiOverlay.open(hud, _panel, self)
		if _pause_menu != null:
			move_child(_pause_menu, -1)


## Lifetime stats, hats and the leaderboard-free best score, once per voyage.
func _record_voyage() -> void:
	if _recorded:
		return
	_recorded = true
	var full: bool = Platform.entitlements.is_full_game()
	var before: PackedStringArray = HatDefs.unlocked(SaveProfile.stats(Save.data), full)
	var won: bool = state.get("won", false) == true and not state.get("demo", false) == true
	var best: bool = SaveProfile.record_voyage(
		Save.data,
		state_int("earned"),
		state_int("delivered"),
		state_int("swims"),
		state_int("synced"),
		won
	)
	_new_hats = PackedStringArray()
	for hat: String in HatDefs.unlocked(SaveProfile.stats(Save.data), full):
		if not before.has(hat):
			_new_hats.append(hat)
	SaveProfile.set_voyage(Save.data, {})
	Save.save_game()
	if best:
		Events.toast_requested.emit("TOAST_NEW_BEST")


## Keeps a solo voyage resumable from the boatyard.
func _save_voyage() -> void:
	if _mode != GameSession.Mode.SOLO or voyage == null:
		return
	var in_yard: bool = (
		voyage.phase == VoyageSim.Phase.RESULT or voyage.phase == VoyageSim.Phase.SHOP
	)
	SaveProfile.set_voyage(Save.data, voyage.to_dict() if in_yard else {})
	Save.save_game()


func _on_resumed() -> void:
	_pause_menu = null
	get_tree().paused = false
	Events.pause_changed.emit(false)


## A number of the voyage state, 0 when missing.
func state_int(key: String) -> int:
	var raw: Variant = state.get(key, 0)
	if raw is int or raw is float:
		var number: float = raw
		return int(number)
	return 0
