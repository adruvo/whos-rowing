class_name CaptainDesk
extends RefCounted
## The captain's side of the crew: what the guests press and click, and who sits down or is gone,
## goes from the session into the voyage.

var guests: CrewInputs = CrewInputs.new()

var _game: Game


func _init(game: Game, net: NetSession) -> void:
	_game = game
	net.input_received.connect(_on_input)
	net.command_received.connect(_on_command)
	net.roster_changed.connect(game.publish)
	net.seat_taken.connect(_on_seat_taken)
	net.seat_dropped.connect(empty_seat)
	net.seat_quiet.connect(empty_seat)
	net.seat_heard.connect(_on_seat_taken)


## The connection of a guest is gone, or nothing is heard of it: a duck takes the oar and nobody
## waits for them in the boatyard.
func empty_seat(slot: int) -> void:
	guests.drop(slot, _game.inputs())
	var voyage: VoyageSim = _game.voyage
	if voyage == null:
		return
	var old_leg: LegSim = voyage.leg
	voyage.set_away(slot, true)
	_game.after_yard(old_leg)


## Somebody sits down, in the old seat or in a new one, also in the middle of a leg, or is heard
## again after a silence.
func _on_seat_taken(slot: int) -> void:
	var voyage: VoyageSim = _game.voyage
	if voyage == null:
		return
	# A quick comeback may overtake the news that the old connection is gone.
	guests.drop(slot, _game.inputs())
	_game.seat_relieved.emit(slot)
	if slot < voyage.player_count:
		voyage.set_away(slot, false)
	elif voyage.add_player() < 0:
		_game.publish()
		return
	CrewInputs.fit(_game.inputs(), voyage.player_count)
	_game.publish()


func _on_input(slot: int, number: int, input: PlayerInput) -> void:
	var leg: LegSim = _game.voyage.leg if _game.voyage != null else null
	guests.push(slot, number, input, _game.inputs(), leg)


func _on_command(slot: int, command: int, argument: String) -> void:
	if command == NetSession.Command.READY:
		_game.command_ready(slot, argument.to_int() if argument.is_valid_int() else -1)
	elif command == NetSession.Command.BUY:
		_game.command_buy(argument, slot)
	elif command == NetSession.Command.CONTRACT:
		_game.command_contract(argument, slot)
