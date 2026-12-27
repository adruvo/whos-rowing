class_name Game
extends Control
## The game scene. Runs a voyage as solo player or host (owns the VoyageSim, steps it,
## sends snapshots) or as a crew guest (sends input, shows what the host sends). All on
## screen comes from LegSnapshots and one VoyageState dictionary, the same in all modes.

## Host: the own player of this slot is here and holds the oar again.
signal seat_relieved(slot: int)

const SNAPSHOT_EVERY: int = 2
const EVENT_MEMORY: int = SnapshotCodec.MAX_EVENTS

## The voyage, on the host and in solo games. Null for guests.
var voyage: VoyageSim
## What the panels and the HUD show, see VoyageState. Same keys in all modes.
var state: Dictionary = {}
## Set by tools: slots played by an AutoPilot instead of the keyboard.
var pilots: Dictionary[int, AutoPilot] = {}
var world: WorldView = WorldView.new()
var hud: Hud = Hud.new()
## Quick calls: the wheel, the bubbles and the marks in the world.
var calls: CrewCalls = CrewCalls.new()
var tags: CrewTags = CrewTags.new()
var curtain: LoadCurtain = LoadCurtain.new()
var fault: FaultDesk
## True in the first frames, while _ready builds the scene a part per frame.
var _starting: bool = false

var _ticker: FixedTick = FixedTick.new(LegSim.TICKS_PER_SECOND)
var _inputs: Array[PlayerInput] = []
var _own: OwnInput = OwnInput.new()
var _from: LegSnapshot = LegSnapshot.new()
var _to: LegSnapshot = LegSnapshot.new()
var _shown: LegSnapshot = LegSnapshot.new()
var _blend: float = 1.0
## Seconds since this leg left the dock.
var _sailed: float = 0.0
var _river: River
var _river_key: String = ""
## Host: number of the last leg that was started. A river rowed again is a new leg for everybody.
## Every captain counts on from its own thousand, whoever takes over a running leg keeps its number.
var _starts: int = 0
var _boat_key: String = ""
var _recent: Array[SimEvent] = []
var _event_seq: int = 0
var _feedback: GameFeedback
var _panel: GamePanel
var _panel_phase: int = -1
var _arrival: ArrivalHold = ArrivalHold.new()
var _pause_menu: PauseMenu
var _leaving: bool = false
## Why the crew ended, waiting for the scene change to finish before leaving.
var _end_reason: String = ""
var _input_ticker: FixedTick = FixedTick.new(LegSim.TICKS_PER_SECOND)
var _keeper: VoyageKeeper
var _net: NetSession
## Host: what the guests send. Guest: playback and prediction.
var _desk: CaptainDesk
var _guest: GuestView
var _mode: GameSession.Mode = GameSession.Mode.SOLO
var _voice: VoiceChat
var _news: CrewNews
var _helm: HelmChange
var _hud_feed: HudFeed
var _clock: FrameClock = FrameClock.new()
var _buys_seen: int = -1


## Host: nobody is behind this slot any more.
func empty_seat(slot: int) -> void:
	_desk.empty_seat(slot)


## The scene comes up over a few frames behind the curtain, so none of them takes long.
func _ready() -> void:
	_mode = GameSession.mode
	_net = GameSession.net if _mode != GameSession.Mode.SOLO else null
	add_child(world)
	add_child(curtain)
	curtain.hold([tags, hud, calls])
	if _mode != GameSession.Mode.CLIENT or not GameSession.pending_state.is_empty():
		world.begin_loading()
	_starting = true
	await get_tree().process_frame
	add_child(tags)
	tags.setup(world)
	hud.cue_cap = tags.cue.cap
	add_child(hud)
	add_child(calls)
	await get_tree().process_frame
	while not Audio.prepare_river():
		await get_tree().process_frame
	await get_tree().process_frame
	_starting = false
	_feedback = GameFeedback.new(world, hud)
	_keeper = VoyageKeeper.new(_net != null)
	_feedback.my_slot = my_slot()
	_own.slot = my_slot()
	_feedback.calls = calls
	fault = FaultDesk.new(self, _net)
	_feedback.watch_booth(fault.booth)
	calls.setup(world)
	_hud_feed = HudFeed.new(self)
	calls.called.connect(_on_own_call)
	Platform.backend.lobby().invite_accepted.connect(_on_invite)
	if _net != null:
		if not _net.is_active():
			_end_reason = "NET_LOST"
		_net.closed.connect(_on_net_closed)
		_net.call_received.connect(_on_crew_call)
		_voice = VoiceChat.new()
		add_child(_voice)
		_voice.setup(_net, Platform.backend.voice())
		_news = CrewNews.new(_net, curtain)
		_helm = HelmChange.new(self, _net, _mode == GameSession.Mode.HOST)
	if _mode == GameSession.Mode.CLIENT:
		_guest = GuestView.new()
		_net.voyage_received.connect(show_state)
		_net.snapshot_received.connect(_on_snapshot)
		_net.rejoined.connect(_on_rejoined)
		if not GameSession.pending_state.is_empty():
			show_state(GameSession.pending_state)
			GameSession.pending_state = {}
		return
	if _net != null:
		_starts = _net.term() * 1000
		_desk = CaptainDesk.new(self, _net)
		_net.set_sailing(true)
	_start_voyage()


## A guest has the helm now and rows on in this very scene, see HelmChange. The world stays.
func become_captain(taken: VoyageSim) -> void:
	_net.voyage_received.disconnect(show_state)
	_net.snapshot_received.disconnect(_on_snapshot)
	_net.rejoined.disconnect(_on_rejoined)
	_mode = GameSession.Mode.HOST
	_guest = null
	voyage = taken
	_starts = state_int("start")
	CrewInputs.fit(_inputs, voyage.player_count)
	_inputs[my_slot()].copy_from(_own.input)
	_ticker.reset()
	_recent.clear()
	_event_seq = 0
	if voyage.phase == VoyageSim.Phase.LEG:
		voyage.leg.adopt_input(my_slot(), _own.input)
		_capture_fresh()
	else:
		voyage.leg = voyage.preview_leg()
	_desk = CaptainDesk.new(self, _net)
	publish()


func _process(delta: float) -> void:
	var is_blind: bool = _guest != null and _guest.is_blind()
	curtain.follow(world.is_loading(), is_blind and _panel_phase <= VoyageSim.Phase.LEG, delta)
	if _starting:
		return
	var passed: float = _clock.step(delta, Time.get_ticks_usec(), Engine.time_scale)
	if _guest != null:
		_guest.pass_time(passed)
	if _net != null:
		_net.poll()
		_news.step()
		if _helm.step():
			return
	if not _end_reason.is_empty() and not _leaving and not SceneRouter.is_transitioning:
		Events.toast_requested.emit(LobbyScreen.reason_text(_end_reason, _net))
		leave_to_menu()
		return
	if voyage != null and voyage.phase == VoyageSim.Phase.LEG and not world.is_loading():
		for tick: int in _ticker.advance(delta):
			_tick()
		_blend = _ticker.alpha()
	elif voyage != null:
		var old_leg: LegSim = voyage.leg
		if voyage.wait(delta):
			after_yard(old_leg)
	if _guest != null:
		if not _process_guest(delta):
			_open_due_panel(delta, false)
			return
	elif _river == null or _to.oar_phase.is_empty():
		return
	else:
		_shown.blend(_from, _to, _blend)
	_open_due_panel(delta, _guest == null or _shown.phase == LegSim.Phase.DONE)
	world.stations.helm = _own.input.move.x
	world.render(_shown, delta, my_slot())
	if _shown.phase != LegSim.Phase.DONE:
		_sailed = _sailed + delta if _shown.phase == LegSim.Phase.RIVER else 0.0
	var wild: float = world.wildness(_shown)
	Audio.set_river(wild, delta)
	var at: RiverMood.Place = RiverMood.place_of(_shown.phase == LegSim.Phase.RIVER, _panel != null)
	Audio.music.set_levels(RiverMood.levels(at, _shown.leg, _shown.sync_meter, wild))
	_feedback.watch(_river, _shown, delta)
	fault.step(not _is_blocked(), delta)
	_hud_feed.show(_shown, my_slot(), _sailed, _panel != null, _arrival.is_holding(), _is_calling())
	if _voice != null:
		_voice.place(world, _shown)


## seen: the end of the leg is on screen. A guest without any picture gets the panel too, only
## later: the crew waits for its answer.
func _open_due_panel(delta: float, seen: bool) -> void:
	var due: int = _arrival.due(delta, _arrival.is_holding() and _feedback.take_arrival(), seen)
	if due >= 0:
		_open_panel(due)


## A guest's frame: own input first, so it shows on this very frame, then the playback.
func _process_guest(delta: float) -> bool:
	var ticks: int = _input_ticker.advance(delta)
	if ticks == 0 and _own.is_stroke_waiting(_is_blocked()) and _input_ticker.rush():
		ticks = 1
	_guest.caretaker.is_frozen = _net.is_captain_frozen()
	for tick: int in ticks:
		_own.read(_to, _is_blocked(), calls.is_open())
		var seen: Array[SimEvent] = _guest.row_on(_own.input)
		if _guest.caretaker.is_rowing():
			_to = _guest.caretaker.picture
		if not _net.is_rejoining():
			_net.send_input(_own.input)
			_guest.predictor.step(_net.input_number, _own.input)
			if not _guest.caretaker.is_rowing():
				seen = _guest.predictor.events
		for event: SimEvent in seen:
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
	if not _is_blocked():
		_own.press(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		var solo: bool = _mode == GameSession.Mode.SOLO
		if is_node_ready() and solo and _panel == null and not DevTools.is_automated():
			open_pause.call_deferred()


## One input per player, in slot order. Host and solo.
func inputs() -> Array[PlayerInput]:
	return _inputs


func keeper() -> VoyageKeeper:
	return _keeper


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
	_own.set_source(source, urgent)


func current_panel() -> GamePanel:
	return _panel


func is_pause_open() -> bool:
	return _pause_menu != null


func open_pause() -> void:
	if _pause_menu != null or _leaving or SceneRouter.is_transitioning:
		return
	if _mode == GameSession.Mode.SOLO:
		get_tree().paused = true
	Events.pause_changed.emit(true)
	calls.close_wheel()
	_pause_menu = PauseMenu.new()
	_pause_menu.session = _net
	_pause_menu.voyage = state
	_pause_menu.resumed.connect(_on_resumed)
	_pause_menu.menu_requested.connect(leave_to_menu)
	var below: Control = _panel if _panel != null else hud
	UiOverlay.open(below, _pause_menu, self)


## A player (this one or, on the host, a guest) is done with the result or the shop, or
## wants another voyage.
## for_phase: what the player was looking at, -1 for now.
func command_ready(slot: int = -1, for_phase: int = -1) -> void:
	if voyage == null:
		if not _helm.cast_off_again():
			_net.send_command(NetSession.Command.READY, str(state_int("phase")))
		return
	var old_leg: LegSim = voyage.leg
	voyage.set_ready(my_slot() if slot < 0 else slot, for_phase)
	after_yard(old_leg)


func command_buy(id: String, slot: int = -1) -> void:
	if voyage == null:
		_net.send_command(NetSession.Command.BUY, id)
		return
	if not voyage.buy(id, my_slot() if slot < 0 else slot).is_empty():
		Audio.play_ui(&"ui_error")
	publish()


func command_contract(id: String) -> void:
	if voyage == null:
		_net.send_command(NetSession.Command.CONTRACT, id)
		return
	voyage.choose_contract(id)
	publish()


func leave_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	# A captain who goes leaves the crew to the next one and can come back, like everybody.
	if state_int("phase") == VoyageSim.Phase.ENDED or not GameSession.has_company():
		SaveProfile.set_last_crew(Save.data, {})
	Save.save_game()
	GameSession.leave()
	Platform.backend.lobby().leave()
	Audio.stop_river()
	SceneRouter.go_to_menu()


## Shows the voyage's current leg from its start. For tools that jump between legs.
func play_leg_again() -> void:
	_begin_leg()
	publish()


func play_again() -> void:
	if voyage == null:
		return
	if _net != null:
		# Seats nobody came back to are given up, everybody else may move up.
		_net.set_sailing(false)
		_net.set_sailing(true)
	_start_voyage()


func _is_blocked() -> bool:
	return _pause_menu != null or _panel != null


func _is_calling() -> bool:
	return not _is_blocked() and not _own.is_scripted()


static func leg_limit() -> int:
	return RiverDefs.DEMO_LEGS if Platform.entitlements.is_demo() else 0


func _start_voyage() -> void:
	var limit: int = leg_limit()
	if _desk != null:
		_desk.guests.clear()
	voyage = GameSession.take_resume(limit)
	_keeper.begin(voyage == null)
	if voyage == null:
		voyage = GameSession.new_voyage(limit, Platform.entitlements.is_full_game())
		voyage.remember(SaveProfile.moods(Save.data))
	CrewInputs.fit(_inputs, voyage.player_count)
	if voyage.phase == VoyageSim.Phase.LEG:
		_begin_leg()
	else:
		# A resumed voyage opens in the boatyard, with the next river as backdrop.
		voyage.leg = voyage.preview_leg()
		_starts += 1
		_capture_fresh()
	publish()


func _begin_leg() -> void:
	_starts += 1
	_ticker.reset()
	_recent.clear()
	_event_seq = 0
	_capture_fresh()


func _capture_fresh() -> void:
	_to.capture(voyage.leg, _recent, _event_seq)
	_to.leg = voyage.leg_index
	_from.copy_from(_to)
	_blend = 1.0


func _tick() -> void:
	var leg: LegSim = voyage.leg
	_own.read(_to, _is_blocked(), calls.is_open())
	_inputs[my_slot()].copy_from(_own.input)
	for slot: int in pilots:
		if slot < _inputs.size():
			_inputs[slot].copy_from(pilots[slot].step(leg))
	if _desk != null:
		_desk.guests.pull(_inputs)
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
	if _desk != null:
		_desk.guests.acknowledge(_to)
	for event: SimEvent in leg.events:
		_feedback.handle(event, _to)
	if voyage.phase != VoyageSim.Phase.LEG:
		publish()
	elif _net != null and leg.tick % SNAPSHOT_EVERY == 0:
		_net.send_snapshot(SnapshotCodec.encode(_to))


## Builds the state dictionary from the voyage, applies it here and sends it to guests.
func publish() -> void:
	if voyage == null or voyage.leg == null:
		return
	var looks: Array[Array] = GameSession.crew_looks(
		voyage.player_count, SaveProfile.hat(Save.data)
	)
	var fresh: Dictionary = VoyageState.build(
		voyage, looks[0], looks[1], SaveProfile.paint(Save.data), SaveProfile.pennant(Save.data)
	)
	fresh["start"] = _starts
	fresh["term"] = _net.term() if _net != null else 0
	if _net != null:
		# While no leg runs no other snapshot follows, so this one must not get lost.
		if voyage.phase != VoyageSim.Phase.LEG:
			_net.send_still(SnapshotCodec.encode(_to))
		_net.send_voyage(fresh)
	show_state(fresh)


## Shows a voyage state: rebuilds the river when the leg changed, opens the right panel.
func show_state(fresh: Dictionary) -> void:
	state = fresh
	var key: String = VoyageState.leg_key(state)
	if key != _river_key:
		_river_key = key
		_build_world()
	if _guest != null:
		_guest.remember(state, state_int("players"), leg_limit())
	var boat_parts: Array = VoyageState.boat_parts(state)
	var boat_key: String = str([key, boat_parts])
	if boat_key != _boat_key:
		_boat_key = boat_key
		world.setup_boat.callv(boat_parts)
	world.arrows = state.get("arrows", true) != false
	hud.set_coins(state_int("coins"))
	hud.contract = VoyageState.text(state, "contract")
	_feedback.my_slot = my_slot()
	_feedback.names = VoyageState.strings(state, "names")
	calls.my_slot = my_slot()
	_keeper.update(state)
	if _news != null:
		_news.read(state, my_slot())
	fault.read(state)
	_keeper.conclude(state)
	var phase: int = GamePanels.phase_of(state)
	if phase != _panel_phase:
		var behind: bool = _guest != null and _shown.phase != LegSim.Phase.DONE
		if not _arrival.hold(phase, _panel_phase, _feedback.take_arrival(), behind):
			_open_panel(phase)
		_panel_phase = phase
	elif _panel != null:
		_panel.refresh(state)
	# After the panel: a guest that was late gets the yard and the purchase in one state.
	var bought: String = GamePanels.purchase_news(state, _buys_seen, my_slot())
	_buys_seen = state_int("buys")
	if not bought.is_empty():
		GamePanels.announce(_panel, bought, VoyageState.text(state, "bought"))


func _build_world() -> void:
	_river = RiverGen.generate(state_int("river"), state_int("leg"), state_int("seed"))
	world.setup_leg(_river)
	hud.set_title(RiverDefs.name_key(state_int("river")), state_int("leg"), state_int("legs"))
	_feedback.leg_key = LegWonders.name_key(state_int("river"), state_int("leg"))
	hud.set_marks(_river.marks())
	Audio.music.play(MusicBook.river(state_int("river")))
	if _guest != null:
		_to = LegSnapshot.new()
		_begin_guest_leg()
		if state_int("phase") != VoyageSim.Phase.LEG:
			_on_snapshot(_net.still_bytes)


func _begin_guest_leg() -> void:
	_guest.begin_leg(state_int("leg"), my_slot(), _river, VoyageState.spec(state))


func _on_snapshot(bytes: PackedByteArray) -> void:
	if _river != null and _guest.receive(bytes):
		_to = _guest.newest


func after_yard(old_leg: LegSim) -> void:
	if voyage.phase == VoyageSim.Phase.ENDED and voyage.is_everyone_ready():
		play_again()
		return
	if voyage.phase == VoyageSim.Phase.LEG and voyage.leg != old_leg:
		_begin_leg()
	publish()


func _on_rejoined() -> void:
	if _river != null:
		_guest.begin_again(my_slot())


## This player called something: the others hear it, the ducks too.
func _on_own_call(call: int, point: Vector2) -> void:
	if _net != null:
		_net.send_call(call, point)
	if voyage != null:
		voyage.hear(my_slot(), call)


func _on_crew_call(slot: int, call: int, point: Vector2) -> void:
	if slot == my_slot():
		return
	if voyage != null:
		voyage.hear(slot, call)
	if not GameSession.is_muted(slot):
		calls.show_call(slot, call, point)


func _on_net_closed(reason: String) -> void:
	if reason != "NET_LOST":
		SaveProfile.set_last_crew(Save.data, {})
	_end_reason = reason


## A friend's invite was accepted while this game runs: leave it and go there.
func _on_invite(id: String) -> void:
	PlatformLobby.pending_invite = id
	leave_to_menu()


func _open_panel(phase: int) -> void:
	_panel_phase = phase
	_arrival.clear()
	if _panel != null:
		UiOverlay.close(_panel)
		_panel = null
	calls.close_wheel()
	_panel = GamePanels.make(self, phase, _keeper.new_hats, _keeper.is_best)
	if _panel != null:
		hud.set_banner("")
		UiOverlay.open(hud, _panel, self)
		if _pause_menu != null:
			move_child(_pause_menu, -1)


func _on_resumed() -> void:
	_pause_menu = null
	get_tree().paused = false
	Events.pause_changed.emit(false)


func state_int(key: String) -> int:
	return VoyageState.number(state, key)
