class_name LobbyScreen
extends Control
## Play with friends: host a crew, join one, invite, pick a hat and a voyage, cast off.
## Hosting works through the platform lobby (Steam, open to friends) when there is one,
## and always by direct address over ENet.

const GUEST_HAT: String = "bucket"
const START_WIDTH: float = 1000.0
const CREW_WIDTH: float = 1560.0

var river: int = 0
## Platform lobby id to join as soon as the screen opens (accepted invite).
var invite: String = ""
## The crew to go back to (SaveProfile.last_crew or TAKE_HELM), joined as soon as the screen opens.
var rejoin: Dictionary = {}
var port: int = EnetTransport.usual_port

var _session: NetSession = NetSession.new()
var _transport: NetTransport
var _lobby: PlatformLobby
var _panel: PanelContainer
var _start_box: VBoxContainer
var _hints: HintBar
var _crew_box: VBoxContainer
## The right half of the crew: hat, river and boat, or the captain's pick.
var _voyage_box: VBoxContainer
var _address: LineEdit
var _status: Label
var _crew: CrewList
var _door: CrewDoor
var _hat: OptionCycle
var _voyage: OptionCycle
var _choice: VoyageChoice
## Guests: the voyage the captain picked.
var _plan_box: VBoxContainer
var _plan_line: Label
var _plan_info: Label
var _cast_off: Button
var _host_button: Button
var _hat_ids: PackedStringArray = PackedStringArray()
var _resume: Dictionary = {}
var _closing: bool = false
var _starting: bool = false
var _address_row: HBoxContainer
var _by_address: Button
var _more: Button
## Steam did not open a lobby: the next try goes over the home network.
var _steam_failed: bool = false
## This guest had a seat in the crew it is joining.
var _was_aboard: bool = false
## Looks for the captain of a crew by direct address, null when there is nothing to look for.
var _search: CrewSearch


func _ready() -> void:
	name = "LobbyScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lobby = Platform.backend.lobby()
	_hat_ids = HatDefs.unlocked(SaveProfile.stats(Save.data), Platform.entitlements.is_full_game())
	_session.identity = SaveProfile.crew_id(Save.data)
	_session.version = str(ProjectSettings.get_setting("application/config/version", ""))
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_DEEP, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(START_WIDTH, 0.0)
	center.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)
	var title: Label = Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "LOBBY_TITLE"
	column.add_child(title)
	_status = Label.new()
	_status.theme_type_variation = &"DimLabel"
	_status.text = "LOBBY_INTRO" if _has_platform() else "LOBBY_INTRO_NO_STEAM"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	_build_start(column)
	_build_crew(column)
	var back: Button = _button(column, "COMMON_BACK", false)
	back.name = "Back"
	back.pressed.connect(close)
	_hints = HintBar.new(true)
	column.add_child(_hints)
	Events.game_closing.connect(_session.close)
	_session.roster_changed.connect(_refresh)
	_session.closed.connect(_on_closed)
	_session.rejoining.connect(func() -> void: _status.text = "NET_REJOINING")
	_session.helm_taken.connect(_on_helm_taken)
	_session.voyage_received.connect(_on_voyage)
	_session.plan_changed.connect(_show_plan)
	_lobby.created.connect(_on_lobby_created)
	_lobby.joined.connect(_on_lobby_joined)
	_show_crew(false)
	UiOverlay.focus(_host_button)
	Juice.fade_in(self, 0.16)
	if not invite.is_empty():
		_join_lobby(invite)
	elif rejoin == SaveProfile.TAKE_HELM:
		rejoin = {}
		_on_host()
	elif not rejoin.is_empty():
		_rejoin_crew()


func _process(_delta: float) -> void:
	_session.poll()
	var found: EnetTransport = _search.step(Time.get_ticks_msec()) if _search != null else null
	if found != null:
		_search = null
		_transport = found
		_join()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _address.is_editing():
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		close()


func session() -> NetSession:
	return _session


## The translation key of the line under the title.
func status_text() -> String:
	return _status.text


## An invite was accepted while this screen is open: out of this crew, into that one.
func follow_invite(id: String) -> void:
	if _starting or _closing:
		return
	_session.close()
	_lobby.leave()
	_show_crew(false)
	_join_lobby(id)


## What to tell the player about the end of a session.
static func reason_text(reason: String, net: NetSession) -> String:
	if reason != "NET_VERSION" or net == null:
		return reason
	return TranslationServer.translate(reason).format(
		{"theirs": net.close_detail, "yours": net.version}
	)


func host_direct() -> bool:
	_transport = EnetTransport.new("127.0.0.1", port)
	return _host()


func join_direct(address: String) -> bool:
	_transport = EnetTransport.new(address.strip_edges(), port)
	return _join()


## The lines a guest reads about the captain's pick, for tools and tests.
func plan_text() -> String:
	return "%s\n%s" % [_plan_line.text, _plan_info.text] if _plan_box.visible else ""


## Starts the voyage for everyone. Host only.
func cast_off() -> void:
	if not _session.is_host() or _starting:
		return
	_starting = true
	var saved: Dictionary = _resume if _voyage.visible and _voyage.index == 0 else {}
	GameSession.start_host(_session, _choice.river(), saved)
	_choice.apply()
	SceneRouter.go_to_game()


func close() -> void:
	if _closing or _starting:
		return
	_closing = true
	_session.close()
	_lobby.leave()
	UiOverlay.close(self)


func _build_start(column: VBoxContainer) -> void:
	_start_box = VBoxContainer.new()
	_start_box.add_theme_constant_override("separation", 12)
	column.add_child(_start_box)
	_host_button = _button(_start_box, "LOBBY_HOST", true)
	_host_button.name = "Host"
	_host_button.pressed.connect(_on_host)
	var row: HBoxContainer = HBoxContainer.new()
	_start_box.add_child(row)
	_address_row = row
	row.visible = not _has_platform()
	_by_address = _small_button(_start_box, "LOBBY_BY_ADDRESS")
	_by_address.name = "ByAddress"
	_by_address.visible = _has_platform()
	_by_address.pressed.connect(_on_by_address)
	_address = LineEdit.new()
	_address.name = "Address"
	_address.text_submitted.connect(func(_text: String) -> void: _on_join())
	_address.placeholder_text = "LOBBY_ADDRESS"
	_address.custom_minimum_size = Vector2(0.0, 72.0)
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_address)
	var join: Button = Button.new()
	join.name = "Join"
	join.text = "LOBBY_JOIN"
	join.custom_minimum_size = Vector2(260.0, 72.0)
	join.pressed.connect(_on_join)
	row.add_child(join)
	# A pad found no way from the address field to its button.
	_address.focus_neighbor_right = _address.get_path_to(join)
	join.focus_neighbor_left = join.get_path_to(_address)


func _build_crew(column: VBoxContainer) -> void:
	_crew_box = VBoxContainer.new()
	_crew_box.add_theme_constant_override("separation", 10)
	column.add_child(_crew_box)
	# The crew left, the voyage right: in one column a captain with every paint and pennant
	# had the button to cast off below the edge of the screen.
	var columns: HBoxContainer = HBoxContainer.new()
	columns.name = "Columns"
	columns.add_theme_constant_override("separation", 48)
	_crew_box.add_child(columns)
	var left: VBoxContainer = _crew_column(columns)
	_voyage_box = _crew_column(columns)
	_crew = CrewList.new()
	left.add_child(_crew)
	_crew.setup(_session)
	_crew.kick_requested.connect(_on_kick)
	_build_plan()
	var names: PackedStringArray = PackedStringArray()
	for id: String in _hat_ids:
		names.append(HatDefs.name_key(id))
	_hat = _option("MENU_HAT", names, _hat_ids.find(SaveProfile.hat(Save.data)))
	_hat.name = "Hat"
	_hat.selected.connect(_on_hat)
	_build_voyage_options()
	_door = CrewDoor.new()
	_door.compact = true
	left.add_child(_door)
	_more = _small_button(left, "LOBBY_MORE")
	_more.name = "More"
	_more.pressed.connect(_on_more)
	_cast_off = _button(_crew_box, "LOBBY_CAST_OFF", true)
	_cast_off.name = "CastOff"
	_cast_off.pressed.connect(cast_off)
	_cast_off.focus_neighbor_left = _cast_off.get_path_to(_more)  # A pad found no way there.


func _crew_column(columns: HBoxContainer) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.custom_minimum_size = Vector2(700.0, 0.0)
	columns.add_child(column)
	return column


## Which voyage: the one this crew did not finish, or a new one on a river of choice.
func _build_voyage_options() -> void:
	var full: bool = Platform.entitlements.is_full_game()
	_resume = SaveProfile.crew_voyage(Save.data)
	var can_resume: bool = VoyageSim.can_resume(_resume, full)
	var voyages: PackedStringArray = ["LOBBY_VOYAGE_NEW"]
	if can_resume:
		var saved_river: int = VoyageSim.saved_river(_resume)
		(
			voyages
			. insert(
				0,
				(
					tr("LOBBY_VOYAGE_SAVED")
					. format(
						{
							"river": tr(RiverDefs.name_key(saved_river)),
							"leg": VoyageState.number(_resume, "leg") + 2,
						}
					)
				)
			)
		)
	_voyage = _option("LOBBY_VOYAGE", voyages, 0)
	_voyage.name = "Voyage"
	_voyage.visible = can_resume
	_voyage.selected.connect(_on_voyage_picked)
	_choice = VoyageChoice.new()
	_voyage_box.add_child(_choice)
	_choice.setup(river, DailyDefs.day_of(int(Time.get_unix_time_from_system())))
	_choice.changed.connect(_send_plan)


## What a guest sees of the captain's choice: river, boat and difficulty, and what it means.
func _build_plan() -> void:
	_plan_box = VBoxContainer.new()
	_plan_box.name = "Plan"
	_plan_box.add_theme_constant_override("separation", 4)
	_voyage_box.add_child(_plan_box)
	var title: Label = Label.new()
	title.theme_type_variation = &"SectionLabel"
	title.text = "LOBBY_PLAN_TITLE"
	_plan_box.add_child(title)
	_plan_line = Label.new()
	_plan_line.name = "PlanLine"
	_plan_line.theme_type_variation = &"AccentLabel"
	_plan_line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_plan_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_plan_box.add_child(_plan_line)
	_plan_info = Label.new()
	_plan_info.name = "PlanInfo"
	_plan_info.theme_type_variation = &"DimLabel"
	_plan_info.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_plan_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_plan_box.add_child(_plan_info)
	_plan_box.visible = false


func _option(title: String, names: PackedStringArray, current: int) -> OptionCycle:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var cycle: OptionCycle = OptionCycle.new()
	cycle.set_options(names, maxi(current, 0))
	row.add_child(cycle)
	_voyage_box.add_child(row)
	return cycle


func _button(parent: Control, text: String, primary: bool) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 68.0)
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	parent.add_child(button)
	return button


func _small_button(parent: Control, text: String) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"SmallButton"
	button.text = text
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(button)
	return button


## True when friends come through the platform (Steam) and not by address.
func _has_platform() -> bool:
	return _lobby.is_available() and not _lobby is LocalLobby


func _show_crew(in_crew: bool) -> void:
	_start_box.visible = not in_crew
	_crew_box.visible = in_crew
	_panel.custom_minimum_size.x = CREW_WIDTH if in_crew else START_WIDTH
	if in_crew:
		_hints.set_hints(
			[InputHints.SIDEWAYS, &"ui_accept", &"ui_cancel"],
			["HINT_CHANGE", "HINT_SELECT", "HINT_BACK"]
		)
	else:
		_hints.set_hints([&"ui_accept", &"ui_cancel"], ["HINT_SELECT", "HINT_BACK"])
	if in_crew:
		if _session.is_host():
			_door.setup(_session, port)
		_refresh()
		var first: Control = _hat
		if _session.is_host():
			first = _door.invite_button() if _door.invite_button().visible else _cast_off
		UiOverlay.focus(first)


func _refresh() -> void:
	var host: bool = _session.is_host()
	_cast_off.visible = host
	_door.visible = host
	_more.visible = host and _door.compact
	_was_aboard = _was_aboard or _session.is_joined()
	# Alone the next step is to invite somebody, with a crew it is to go.
	var alone: bool = _session.player_count() < 2
	_cast_off.text = "LOBBY_CAST_OFF_ALONE" if alone else "LOBBY_CAST_OFF"
	if host and _door.invite_button() != null:
		var inviting: bool = alone and _door.invite_button().visible
		_cast_off.theme_type_variation = &"" if inviting else &"PrimaryButton"
		_door.invite_button().theme_type_variation = &"PrimaryButton" if inviting else &""
	var can_resume: bool = _voyage.visible
	var row: Control = _voyage.get_parent()
	row.visible = host and can_resume
	var fresh: bool = not can_resume or _voyage.index == 1
	_choice.visible = host and fresh
	_plan_box.visible = not host and _session.is_joined()
	if host:
		_send_plan()
	else:
		_show_plan()
	if host:
		_status.text = "LOBBY_HOSTING_ALONE" if alone else "LOBBY_HOSTING"
	elif _session.is_joined():
		_status.text = "LOBBY_WAITING"


func _host() -> bool:
	if _session.host(_transport, _player_name(), _my_hat()) != OK:
		_status.text = "LOBBY_FAILED"
		return false
	_show_crew(true)
	return true


func _join() -> bool:
	_tell_hats_apart()
	if _session.join(_transport, _player_name(), _my_hat()) != OK:
		_status.text = "LOBBY_FAILED"
		return false
	_status.text = "LOBBY_JOINING"
	_show_crew(true)
	return true


func _on_host() -> void:
	# With a real platform lobby (Steam) friends are invited; else it is direct address.
	if _has_platform() and not _steam_failed:
		_status.text = "LOBBY_CREATING"
		_host_button.disabled = true
		_lobby.create(NetSession.MAX_PLAYERS, PlatformLobby.Visibility.FRIENDS)
	else:
		host_direct()


func _on_lobby_created(success: bool) -> void:
	_host_button.disabled = false
	if not success:
		_steam_failed = true
		_status.text = "LOBBY_STEAM_FAILED"
		UiOverlay.focus(_host_button)
		return
	_lobby.set_data(PlatformLobby.PROTOCOL_KEY, str(NetWire.PROTOCOL))
	_lobby.set_data(PlatformLobby.VERSION_KEY, _session.version)
	_transport = LobbyTransport.new(_lobby)
	if not _host():
		_lobby.leave()
		host_direct()


func _join_lobby(id: String) -> void:
	_status.text = "LOBBY_JOINING"
	_lobby.join(id)


func _on_lobby_joined(success: bool) -> void:
	if not success:
		_status.text = "LOBBY_INVITE_FAILED"
		return
	# The lobby tells the version before any connection is made.
	var protocol: String = _lobby.get_data(PlatformLobby.PROTOCOL_KEY)
	if not protocol.is_empty() and protocol != str(NetWire.PROTOCOL):
		_session.close_detail = _lobby.get_data(PlatformLobby.VERSION_KEY)
		_lobby.leave()
		_on_closed("NET_VERSION")
		return
	_transport = LobbyTransport.new(_lobby)
	_join()


func _rejoin_crew() -> void:
	if VoyageState.text(rejoin, "kind") == "lobby":
		_join_lobby(VoyageState.text(rejoin, "id"))
		return
	_status.text = "LOBBY_JOINING"
	_search = CrewSearch.new(rejoin, Time.get_ticks_msec())


func _on_join() -> void:
	if _address.text.strip_edges().is_empty():
		_status.text = "LOBBY_NO_ADDRESS"
		_address.grab_focus()
		return
	join_direct(_address.text)


func _on_by_address() -> void:
	_by_address.visible = false
	_address_row.visible = true
	_address.grab_focus()


## Who may join is right for most crews as it is, so the choice waits behind a button.
func _on_more() -> void:
	_door.show_access()
	_more.visible = false
	var access: Node = _door.find_child("Access", true, false)
	if access is Control:
		var cycle: Control = access
		cycle.grab_focus()
		_cast_off.focus_neighbor_left = _cast_off.get_path_to(cycle)


func _on_kick(slot: int) -> void:
	_session.kick(slot)


func _on_voyage_picked(_index: int) -> void:
	_refresh()


## Host: tells the guests which voyage is picked, so they know before the cast off.
func _send_plan() -> void:
	if not _session.is_host():
		return
	var saved: VoyageSim = null
	if _voyage.visible and _voyage.index == 0:
		saved = VoyageSim.from_dict(_resume)
	if saved != null:
		_session.set_plan(VoyageChoice.plan_of(saved))
		return
	_session.set_plan(_choice.plan())


func _show_plan() -> void:
	var lines: PackedStringArray = VoyageChoice.describe(NetWire.read_plan(_session.plan_bytes))
	if lines.is_empty():
		_plan_line.text = tr("LOBBY_PLAN_WAITING")
		_plan_info.text = ""
		return
	_plan_line.text = lines[0]
	_plan_info.text = "\n".join(lines.slice(1))


func _on_hat(index: int) -> void:
	SaveProfile.set_hat(Save.data, _hat_ids[index])
	Save.save_game()
	_session.set_hat(_my_hat())
	_crew.refresh()


## The host started, or this crew is already on the river: keep the first state for the
## game scene and go there.
func _on_voyage(state: Dictionary) -> void:
	GameSession.pending_state = state
	if _starting:
		return
	_starting = true
	SaveProfile.set_last_crew(Save.data, _session.way_back())
	Save.save_game()
	GameSession.start_client(_session)
	SceneRouter.go_to_game()


## The captain left the crew screen: this player opens the voyage now, with the same crew.
func _on_helm_taken() -> void:
	if not _starting:
		port = _session.transport_used().listening_port()
		_show_crew(true)


func _on_closed(reason: String) -> void:
	if _starting:
		return
	_lobby.leave()
	_status.text = reason_text(reason, _session)
	if reason == "NET_LOST" and not _was_aboard:
		_status.text = "LOBBY_NO_ANSWER"
	_was_aboard = false
	# The old crew is gone for good: do not offer it again.
	if not rejoin.is_empty():
		SaveProfile.set_last_crew(Save.data, {})
		rejoin = {}
	_show_crew(false)
	UiOverlay.focus(_host_button)


## Everybody starts with the captain's hat, so two new players would look the same: a
## guest who never picked one gets the bucket.
func _tell_hats_apart() -> void:
	if SaveProfile.has_chosen_hat(Save.data) or not _hat_ids.has(GUEST_HAT):
		return
	SaveProfile.set_hat(Save.data, GUEST_HAT)
	_hat.show_option(_hat_ids.find(GUEST_HAT))


func _my_hat() -> int:
	return HatDefs.index_of(SaveProfile.hat(Save.data))


func _player_name() -> String:
	var player: String = Platform.backend.player_name()
	return player if not player.is_empty() else tr("LOBBY_ROWER")
