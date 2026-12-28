class_name FaultDesk
extends RefCounted
## The game scene's side of "Whose fault was it?" (docs/whose-fault.md): sends out the secret
## letters, takes the pictures of the leg, passes on who points at whom and books the tickets. The
## rules are in WhoseFault, on the captain's machine only.

var note: ErrandNote = ErrandNote.new()
var booth: PhotoBooth

var _game: Game
var _net: NetSession
## Captain: the leg the letters went out for, and what each of them said last.
var _leg: LegSim
var _sent: Dictionary[int, PackedByteArray] = {}
## The river the pictures are from.
var _river: River
## The duck with the bucket, when it was the duck.
var _crowned: CharacterModel
## Tickets of this court are booked.
var _is_booked: bool = false
## The voyage of the pictures is over: the next leg begins an empty album.
var _is_told: bool = false


func _init(game: Game, net: NetSession) -> void:
	_game = game
	_net = net
	booth = PhotoBooth.new(game.world)
	game.world.add_child(booth)
	game.hud.add_child(note)
	note.position = Vector2(44.0, 136.0)
	if net != null:
		net.letter_received.connect(_on_letter)
		net.command_received.connect(_on_command)
		net.seat_taken.connect(_send_again)
		net.seat_heard.connect(_send_again)
		if not net.letter_bytes.is_empty():
			_on_letter(net.letter_bytes)


## Once per frame. is_reading: nothing else has the keys.
func step(is_reading: bool, delta: float) -> void:
	if _game.river() != _river:
		_river = _game.river()
		booth.clear(_river, _is_told)
		_is_told = false
	booth.warm_up()
	if _game.voyage != null:
		_lead(_game.voyage)
	var is_known: bool = _game.state.has("bucket")
	_crown_duck(_game.state_int("bucket") if is_known else CourtSim.NOBODY)
	var leg: int = _game.state_int("leg")
	var is_leg: bool = _game.state_int("phase") == VoyageSim.Phase.LEG
	var has_letter: bool = leg > 0 and note.letter().leg == leg
	note.show_on_leg(is_leg and has_letter, is_reading, delta)


## A guilty duck: the first one at an oar wears the bucket. A rower has it as a hat (VoyageState).
func _crown_duck(wearer: int) -> void:
	var is_fine: bool = is_instance_valid(_crowned) and _crowned.visible
	if is_fine and wearer == CourtSim.DUCK:
		return
	if is_instance_valid(_crowned):
		HatRack.take_bucket(_crowned)
	_crowned = null
	if wearer != CourtSim.DUCK:
		return
	for model: CharacterModel in _game.world.everyone():
		if model.is_duck:
			_crowned = model
			HatRack.put_bucket(model, 0)
			return


## The captain's part.
func _lead(voyage: VoyageSim) -> void:
	var fault: WhoseFault = voyage.fault
	fault.is_on = Settings.data.whose_fault
	fault.has_picture = booth.has_picture
	if fault.secret == 0:
		fault.secret = new_secret()
	fault.bare = bare_heads(VoyageState.strings(_game.state, "hats"))
	# What is done on the finish line is told while the court sits.
	if voyage.leg == null or voyage.phase != VoyageSim.Phase.LEG and not fault.is_sitting():
		return
	if voyage.leg != _leg:
		_leg = voyage.leg
		_sent.clear()
	if not fault.has_letters(voyage.leg_index):
		return
	for slot: int in voyage.player_count:
		var letter: SecretLetter = SecretLetter.create(fault.errands, slot, voyage.leg_index)
		letter.is_void = fault.is_void
		var bytes: PackedByteArray = letter.to_bytes()
		if _sent.get(slot, PackedByteArray()) == bytes:
			continue
		_sent[slot] = bytes
		if slot == _game.my_slot():
			_on_letter(bytes)
		elif _net != null:
			_net.send_letter(bytes, slot)


## From the system, never from the seed of the voyage: that one is known to every guest.
static func new_secret() -> int:
	var bytes: PackedByteArray = Crypto.new().generate_random_bytes(8)
	return maxi(bytes.decode_s64(0) & 0x7FFFFFFFFFFFFFFF, 1)


## Nobody can take a hat from somebody who wears none.
static func bare_heads(hats: PackedStringArray) -> PackedByteArray:
	var bare: PackedByteArray = PackedByteArray()
	for hat: String in hats:
		bare.append(1 if hat == "none" else 0)
	return bare


## Somebody came back: their machine may be a new one that knows no letter.
func _send_again(slot: int) -> void:
	_sent.erase(slot)


func _on_letter(bytes: PackedByteArray) -> void:
	var letter: SecretLetter = SecretLetter.read(bytes)
	if letter != null:
		note.take(letter)


func _on_command(slot: int, command: int, argument: String) -> void:
	if command == NetSession.Command.POINT and argument.is_valid_int():
		_point(slot, argument.to_int())


## This player points at somebody.
func point(at: int) -> void:
	if _game.voyage != null:
		_point(_game.my_slot(), at)
	else:
		_net.send_command(NetSession.Command.POINT, str(at))


func _point(slot: int, at: int) -> void:
	var voyage: VoyageSim = _game.voyage
	if voyage != null and voyage.fault.is_sitting() and voyage.fault.court.point(slot, at):
		_game.publish()


## The voyage is over: the best pictures of it lie on top of the numbers. A voyage with nothing to
## show has no album.
func show_album(end: EndPanel) -> void:
	booth.keep()
	_is_told = true
	var pictures: Array[Texture2D] = []
	var captions: PackedStringArray = PackedStringArray()
	var said: Dictionary[int, bool] = {}
	var names: PackedStringArray = VoyageState.strings(_game.state, "names")
	for photo: PhotoBooth.Photo in booth.album.best():
		pictures.append(photo.paper.get_texture())
		# Two lines for every kind of moment: which one comes first is up to the moment.
		var kind: int = photo.incident.kind
		said[kind] = not said[kind] if said.has(kind) else photo.incident.tick % 2 == 1
		captions.append(caption_of(photo.incident, names, said[kind]))
	if pictures.size() < AlbumPage.LEAST:
		return
	var title: String = _game.tr(VoyageState.title_key(_game.state))
	if OpenNews.is_open(_game.state):
		title = OpenNews.ended(_game.state, 0)[0]
	var page: AlbumPage = AlbumPage.new()
	page.setup(pictures, captions, title)
	page.closed.connect(func() -> void: UiOverlay.close(page))
	UiOverlay.open(end.get_node("Center") as Control, page, end)


## What stands under a photograph: whom it happened to. Who did it is for the crew to find out.
static func caption_of(
	incident: Incident, names: PackedStringArray, is_other: bool = false
) -> String:
	var words: Dictionary = {}
	for key: String in ["name", "by"]:
		var slot: int = incident.who if key == "name" else incident.by
		var known: String = names[slot] if slot >= 0 and slot < names.size() else ""
		words[key] = (
			TranslationServer
			. translate("LOBBY_ROWER" if known.is_empty() else known)
			. left(CrewTags.LONGEST)
		)
	return TranslationServer.translate(Incident.text_key(incident.kind, is_other)).format(words)


## Every new state: tickets go into the save of the one who earned them, once per court.
func read(state: Dictionary) -> void:
	var court: Dictionary = VoyageState.dictionary(state, "court")
	if court.is_empty() or not court.has("tickets"):
		_is_booked = _is_booked and not court.is_empty()
		return
	if _is_booked:
		return
	_is_booked = true
	var tickets: Array = court["tickets"] if court["tickets"] is Array else []
	var slot: int = _game.my_slot()
	var count: int = tickets[slot] if slot < tickets.size() and tickets[slot] is int else 0
	if count <= 0:
		return
	var full: bool = Platform.entitlements.is_full_game()
	var before: PackedStringArray = HatDefs.unlocked(SaveProfile.stats(Save.data), full)
	SaveProfile.add_stats(Save.data, {"tickets": clampi(count, 0, CourtSim.MOST_TICKETS)})
	Save.save_game()
	for hat: String in HatDefs.unlocked(SaveProfile.stats(Save.data), full):
		if not before.has(hat):
			Events.toast_requested.emit(
				_game.tr("COURT_NEW_HAT").format({"name": _game.tr(HatDefs.name_key(hat))})
			)
