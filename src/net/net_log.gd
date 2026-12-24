class_name NetLog
extends RefCounted
## Writes the turning points of a session into the log file of the game, one line each with the time
## of day, so two people can lay their logs side by side after an evening
## (docs/steam-two-accounts.md). Seats only: no names, ids or addresses.


static func follow(session: NetSession) -> void:
	session.seat_taken.connect(_seat.bind("came aboard"))
	session.seat_dropped.connect(_seat.bind("lost the connection"))
	session.seat_quiet.connect(_seat.bind("is quiet"))
	session.seat_heard.connect(_seat.bind("is heard again"))
	session.rejoining.connect(note.bind("the line broke, trying to get back"))
	session.rejoined.connect(note.bind("back aboard"))
	session.helm_taken.connect(note.bind("this machine takes the helm"))
	session.helm_lost.connect(note.bind("another captain has the crew, this machine is a guest"))
	session.closed.connect(func(reason: String) -> void: note("closed: %s" % reason))


static func note(text: String) -> void:
	print(line_of(text, Time.get_unix_time_from_system()))


static func line_of(text: String, clock: float) -> String:
	var seconds: int = int(clock)
	var part: int = int((clock - float(seconds)) * 1000.0)
	return "CREW %s.%03d UTC %s" % [Time.get_time_string_from_unix_time(seconds), part, text]


static func _seat(slot: int, what: String) -> void:
	note("seat %d %s" % [slot + 1, what])
