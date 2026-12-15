class_name CrewList
extends VBoxContainer
## The crew as a list: who sits where, how good the connection is, mute, and for the
## captain the button that puts somebody ashore. Used in the lobby and in the pause menu.

signal kick_requested(slot: int)

const PING_GOOD: int = 90
const PING_FAIR: int = 180
const REFRESH_SECONDS: float = 1.0

## Show empty seats too (lobby).
var show_empty: bool = true

var _session: NetSession
var _rows: Array[Dictionary] = []
var _until_refresh: float = 0.0


func setup(session: NetSession) -> void:
	_session = session
	add_theme_constant_override("separation", 8)
	for slot: int in NetSession.MAX_PLAYERS:
		_rows.append(_row(slot))
	_session.roster_changed.connect(refresh)
	refresh()


func _process(delta: float) -> void:
	_until_refresh -= delta
	if _until_refresh <= 0.0:
		_until_refresh = REFRESH_SECONDS
		refresh()


func kick_button(slot: int) -> Button:
	return _rows[slot]["kick"]


func mute_button(slot: int) -> Button:
	return _rows[slot]["mute"]


func refresh() -> void:
	if _session == null:
		return
	for slot: int in _rows.size():
		_refresh_row(slot)


func _refresh_row(slot: int) -> void:
	var panel: Control = _rows[slot]["panel"]
	var label: Label = _rows[slot]["name"]
	var ping: Label = _rows[slot]["ping"]
	var taken: bool = slot < _session.roster.size()
	var mine: bool = slot == _session.my_slot
	panel.visible = taken or show_empty
	panel.modulate.a = 1.0 if taken else 0.55
	mute_button(slot).visible = taken and not mine
	kick_button(slot).visible = taken and not mine and _session.is_host()
	ping.text = ""
	if not taken:
		# Somebody who is alone gets a duck on the second oar.
		var empty: String = "LOBBY_DUCK_SEAT" if slot == 1 else "LOBBY_EMPTY_SEAT"
		label.text = "%d.  %s" % [slot + 1, tr(empty)]
		return
	var entry: Dictionary = _session.roster[slot]
	var raw_hat: Variant = entry.get("hat", 0)
	var hat: int = raw_hat if raw_hat is int else 0
	var hat_name: String = tr(HatDefs.name_key(HatDefs.IDS[clampi(hat, 0, HatDefs.count() - 1)]))
	var oar: String = tr("LOBBY_OAR_LEFT" if BoatSpec.seat_side(slot) < 0 else "LOBBY_OAR_RIGHT")
	label.text = "%d.  %s  -  %s  -  %s" % [slot + 1, str(entry.get("name", "")), oar, hat_name]
	if mine:
		label.text += "  " + tr("LOBBY_YOU")
	elif _session.is_away(slot):
		ping.text = tr("LOBBY_AWAY")
		ping.add_theme_color_override("font_color", Palette.negative())
	elif slot < _session.pings.size() and _session.pings[slot] > 0:
		var msec: int = _session.pings[slot]
		ping.text = tr("LOBBY_PING").format({"ms": msec})
		ping.add_theme_color_override("font_color", ping_color(msec))
	mute_button(slot).text = "LOBBY_UNMUTE" if GameSession.is_muted(slot) else "LOBBY_MUTE"


static func ping_color(msec: int) -> Color:
	if msec <= PING_GOOD:
		return Palette.positive()
	return Palette.ACCENT if msec <= PING_FAIR else Palette.negative()


func _row(slot: int) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"RowPanel"
	var box: HBoxContainer = HBoxContainer.new()
	box.custom_minimum_size = Vector2(0.0, 56.0)
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var dot: Panel = Panel.new()
	var paint: StyleBoxFlat = StyleBoxFlat.new()
	paint.bg_color = CharacterModel.shirt_of(slot)
	paint.set_corner_radius_all(13)
	dot.add_theme_stylebox_override("panel", paint)
	dot.custom_minimum_size = Vector2(26.0, 26.0)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(dot)
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	box.add_child(label)
	var ping: Label = Label.new()
	ping.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_child(ping)
	var mute: Button = _button("LOBBY_MUTE", box)
	mute.name = "Mute%d" % slot
	mute.pressed.connect(_on_mute.bind(slot))
	var kick: Button = _button("LOBBY_KICK", box)
	kick.name = "Kick%d" % slot
	kick.pressed.connect(kick_requested.emit.bind(slot))
	add_child(panel)
	return {"panel": panel, "name": label, "ping": ping, "mute": mute, "kick": kick}


func _button(text: String, parent: Control) -> Button:
	var button: Button = Button.new()
	button.theme_type_variation = &"SmallButton"
	button.text = text
	button.custom_minimum_size = Vector2(150.0, 50.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(button)
	return button


func _on_mute(slot: int) -> void:
	GameSession.set_muted(slot, not GameSession.is_muted(slot))
	refresh()
