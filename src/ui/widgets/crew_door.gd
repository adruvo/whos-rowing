class_name CrewDoor
extends VBoxContainer
## Who may join the crew, for the captain: friends (the default), only people with an
## invite, or nobody new, plus the invite button. Works in the lobby and while rowing,
## because friends may join at any time.

enum Access { FRIENDS, INVITE, CLOSED }

## Only the invite button and one line, without the choice who may join.
var compact: bool = false

var _session: NetSession
var _lobby: PlatformLobby
var _cycle: OptionCycle
var _info: Label
var _invite: Button
var _port: int = 0
var _row: HBoxContainer
var _access: Access = Access.FRIENDS


## port: shown for crews without a platform lobby, where friends type an address.
func setup(session: NetSession, port: int) -> void:
	_session = session
	_port = port
	_lobby = null
	if session.transport_used() is LobbyTransport:
		var transport: LobbyTransport = session.transport_used()
		_lobby = transport.lobby
	for child: Node in get_children():
		child.queue_free()
	add_theme_constant_override("separation", 8)
	_read_access()
	var row: HBoxContainer = HBoxContainer.new()
	row.visible = not compact
	_row = row
	add_child(row)
	var title: Label = Label.new()
	title.text = "LOBBY_ACCESS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	_cycle = OptionCycle.new()
	_cycle.name = "Access"
	var options: PackedStringArray = ["LOBBY_ACCESS_OPEN", "LOBBY_ACCESS_CLOSED"]
	if _lobby != null:
		options = ["LOBBY_ACCESS_FRIENDS", "LOBBY_ACCESS_INVITE", "LOBBY_ACCESS_CLOSED"]
	_cycle.set_options(options, _option_of(_access))
	_cycle.selected.connect(_on_selected)
	row.add_child(_cycle)
	_info = Label.new()
	_info.theme_type_variation = &"DimLabel"
	_info.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_info)
	_invite = Button.new()
	_invite.name = "Invite"
	_invite.text = "LOBBY_INVITE"
	_invite.custom_minimum_size = Vector2(0.0, 64.0)
	_invite.pressed.connect(_on_invite)
	add_child(_invite)
	_refresh()


func show_access() -> void:
	compact = false
	_row.visible = true


func invite_button() -> Button:
	return _invite


func access() -> Access:
	return _access


func set_access(access: Access) -> void:
	_access = access
	_session.accepting = access != Access.CLOSED
	if _lobby != null:
		if access != Access.CLOSED:
			_lobby.set_visibility(
				(
					PlatformLobby.Visibility.PRIVATE
					if access == Access.INVITE
					else PlatformLobby.Visibility.FRIENDS
				)
			)
		# The door of the platform stays open for members who dropped out and come back;
		# new people are turned away by the session itself.
	_refresh()


func _read_access() -> void:
	_access = Access.FRIENDS
	if not _session.accepting:
		_access = Access.CLOSED
	elif _lobby != null and _lobby.visibility() == PlatformLobby.Visibility.PRIVATE:
		_access = Access.INVITE


func _option_of(access: Access) -> int:
	if _lobby != null:
		return int(access)
	return 1 if access == Access.CLOSED else 0


func _on_selected(index: int) -> void:
	if _lobby != null:
		set_access(index as Access)
	else:
		set_access(Access.CLOSED if index == 1 else Access.FRIENDS)


func _refresh() -> void:
	if _info == null:
		return
	var can_invite: bool = _session.transport_used() != null
	can_invite = can_invite and _session.transport_used().can_invite()
	_invite.visible = can_invite and _access != Access.CLOSED
	match _access:
		Access.CLOSED:
			_info.text = tr("LOBBY_INFO_CLOSED")
		Access.INVITE:
			_info.text = tr("LOBBY_INFO_INVITE")
		_:
			_info.text = (
				tr("LOBBY_INFO_FRIENDS")
				if _lobby != null
				else tr("LOBBY_INFO_PORT").format(
					{"address": EnetTransport.home_address(), "port": _port}
				)
			)


func _on_invite() -> void:
	if not _session.transport_used().invite():
		Events.toast_requested.emit("LOBBY_NO_OVERLAY")
