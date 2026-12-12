class_name LobbyScreen
extends Control
## Play with friends: host a crew, join one, invite, pick a hat, cast off. Hosting works
## through the platform lobby (Steam invites) when there is one, and always by direct
## address over ENet.

var river: int = 0
## Platform lobby id to join as soon as the screen opens (accepted invite).
var invite: String = ""
var port: int = EnetTransport.DEFAULT_PORT

var _session: NetSession = NetSession.new()
var _transport: NetTransport
var _lobby: PlatformLobby
var _panel: PanelContainer
var _start_box: VBoxContainer
var _crew_box: VBoxContainer
var _address: LineEdit
var _status: Label
var _roster: Array[Label] = []
var _info: Label
var _invite_button: Button
var _cast_off: Button
var _host_button: Button
var _hat_ids: PackedStringArray = PackedStringArray()
var _closing: bool = false
var _starting: bool = false


func _ready() -> void:
	name = "LobbyScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lobby = Platform.backend.lobby()
	_hat_ids = HatDefs.unlocked(SaveProfile.stats(Save.data), Platform.entitlements.is_full_game())
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(Palette.BACKGROUND_DEEP, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(860.0, 0.0)
	center.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_panel.add_child(column)
	var title: Label = Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "LOBBY_TITLE"
	column.add_child(title)
	_status = Label.new()
	_status.theme_type_variation = &"DimLabel"
	_status.text = "LOBBY_INTRO"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	_build_start(column)
	_build_crew(column)
	var back: Button = _button(column, "COMMON_BACK", false)
	back.name = "Back"
	back.pressed.connect(close)
	var hints: HintBar = HintBar.new()
	hints.set_hints([&"ui_accept", &"ui_cancel"], ["HINT_SELECT", "HINT_BACK"])
	column.add_child(hints)
	_session.roster_changed.connect(_refresh)
	_session.closed.connect(_on_closed)
	_session.voyage_received.connect(_on_voyage)
	_lobby.created.connect(_on_lobby_created)
	_lobby.joined.connect(_on_lobby_joined)
	_show_crew(false)
	UiOverlay.focus(_host_button)
	Juice.fade_in(self, 0.16)
	if not invite.is_empty():
		_status.text = "LOBBY_JOINING"
		_lobby.join(invite)


func _process(_delta: float) -> void:
	_session.poll()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _address.has_focus():
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		close()


func session() -> NetSession:
	return _session


## Hosts by direct address (ENet).
func host_direct() -> bool:
	_transport = EnetTransport.new("127.0.0.1", port)
	return _host()


func join_direct(address: String) -> bool:
	_transport = EnetTransport.new(address.strip_edges(), port)
	if _session.join(_transport, _player_name(), _my_hat()) != OK:
		_status.text = "LOBBY_FAILED"
		return false
	_status.text = "LOBBY_JOINING"
	_show_crew(true)
	return true


## Starts the voyage for everyone. Host only.
func cast_off() -> void:
	if not _session.is_host() or _starting:
		return
	_starting = true
	GameSession.start_host(_session, river)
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
	_address = LineEdit.new()
	_address.name = "Address"
	_address.text = "127.0.0.1"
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


func _build_crew(column: VBoxContainer) -> void:
	_crew_box = VBoxContainer.new()
	_crew_box.add_theme_constant_override("separation", 10)
	column.add_child(_crew_box)
	for slot: int in NetSession.MAX_PLAYERS:
		var panel: PanelContainer = PanelContainer.new()
		panel.theme_type_variation = &"RowPanel"
		var label: Label = Label.new()
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		panel.add_child(label)
		_crew_box.add_child(panel)
		_roster.append(label)
	var names: PackedStringArray = PackedStringArray()
	for id: String in _hat_ids:
		names.append(HatDefs.name_key(id))
	var hat: OptionCycle = _option("MENU_HAT", names, _hat_ids.find(SaveProfile.hat(Save.data)))
	hat.name = "Hat"
	hat.selected.connect(_on_hat)
	_info = Label.new()
	_info.theme_type_variation = &"DimLabel"
	_info.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_crew_box.add_child(_info)
	_invite_button = _button(_crew_box, "LOBBY_INVITE", false)
	_invite_button.name = "Invite"
	_invite_button.pressed.connect(_on_invite)
	_cast_off = _button(_crew_box, "LOBBY_CAST_OFF", true)
	_cast_off.name = "CastOff"
	_cast_off.pressed.connect(cast_off)


func _option(title: String, names: PackedStringArray, current: int) -> OptionCycle:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var cycle: OptionCycle = OptionCycle.new()
	cycle.set_options(names, maxi(current, 0))
	row.add_child(cycle)
	_crew_box.add_child(row)
	return cycle


func _button(parent: Control, text: String, primary: bool) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 72.0)
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	parent.add_child(button)
	return button


func _show_crew(in_crew: bool) -> void:
	_start_box.visible = not in_crew
	_crew_box.visible = in_crew
	if in_crew:
		_refresh()
		UiOverlay.focus(_cast_off if _session.is_host() else _roster_focus())


func _roster_focus() -> Control:
	var hat: Control = _crew_box.find_child("Hat", true, false)
	return hat


func _refresh() -> void:
	for slot: int in _roster.size():
		var text: String = "%d.  %s" % [slot + 1, tr("LOBBY_EMPTY_SEAT")]
		if slot < _session.roster.size():
			var entry: Dictionary = _session.roster[slot]
			var raw_hat: Variant = entry.get("hat", 0)
			var hat: int = raw_hat if raw_hat is int else 0
			var hat_name: String = tr(
				HatDefs.name_key(HatDefs.IDS[clampi(hat, 0, HatDefs.count() - 1)])
			)
			text = "%d.  %s  -  %s" % [slot + 1, str(entry.get("name", "")), hat_name]
			if slot == _session.my_slot:
				text += "  " + tr("LOBBY_YOU")
		_roster[slot].text = text
		_roster[slot].modulate.a = 1.0 if slot < _session.roster.size() else 0.5
	var host: bool = _session.is_host()
	_cast_off.visible = host
	_invite_button.visible = host and _transport != null and _transport.can_invite()
	if host:
		_status.text = "LOBBY_HOSTING"
		var steam: bool = _transport is LobbyTransport
		_info.text = (
			tr("LOBBY_INFO_STEAM") if steam else tr("LOBBY_INFO_PORT").format({"port": port})
		)
	elif _session.is_joined():
		_status.text = "LOBBY_WAITING"
		_info.text = ""


func _host() -> bool:
	if _session.host(_transport, _player_name(), _my_hat()) != OK:
		_status.text = "LOBBY_FAILED"
		return false
	_show_crew(true)
	return true


func _on_host() -> void:
	# With a real platform lobby (Steam) friends are invited; else it is direct address.
	if _lobby.is_available() and not _lobby is LocalLobby:
		_status.text = "LOBBY_CREATING"
		_lobby.create(NetSession.MAX_PLAYERS, PlatformLobby.Visibility.PRIVATE)
	else:
		host_direct()


func _on_lobby_created(success: bool) -> void:
	if not success:
		host_direct()
		return
	_transport = LobbyTransport.new(_lobby)
	if not _host():
		_lobby.leave()
		host_direct()


func _on_lobby_joined(success: bool) -> void:
	if not success:
		_status.text = "LOBBY_FAILED"
		return
	_transport = LobbyTransport.new(_lobby)
	if _session.join(_transport, _player_name(), _my_hat()) != OK:
		_status.text = "LOBBY_FAILED"
		return
	_show_crew(true)


func _on_join() -> void:
	join_direct(_address.text)


func _on_invite() -> void:
	if _transport == null or not _transport.invite():
		Events.toast_requested.emit("LOBBY_NO_OVERLAY")


func _on_hat(index: int) -> void:
	SaveProfile.set_hat(Save.data, _hat_ids[index])
	Save.save_game()
	_session.set_hat(_my_hat())
	_refresh()


## The host started: keep the first state for the game scene and go there.
func _on_voyage(state: Dictionary) -> void:
	if _starting:
		return
	_starting = true
	GameSession.start_client(_session)
	GameSession.pending_state = state
	SceneRouter.go_to_game()


func _on_closed(reason: String) -> void:
	_status.text = reason
	_show_crew(false)


func _my_hat() -> int:
	return HatDefs.index_of(SaveProfile.hat(Save.data))


func _player_name() -> String:
	var player: String = Platform.backend.player_name()
	return player if not player.is_empty() else tr("LOBBY_ROWER")
