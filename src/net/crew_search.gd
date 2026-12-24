class_name CrewSearch
extends RefCounted
## The way back to a crew by direct address from the save (DoorWatch.way_back): asks every door
## until the captain of now answers. When nobody does, the first door is tried the plain way: a
## router may let the crew's packets through and not the question.

const ASK_MSEC: int = 250
const LONGEST_MSEC: int = 3000

var _crew: Dictionary
var _asker: PulseRound
var _until: int
var _next_ask: int = 0


func _init(crew: Dictionary, now: int) -> void:
	_crew = crew
	_asker = PulseRound.new(VoyageState.text(crew, "token"))
	_until = now + LONGEST_MSEC
	if not crew.has("doors"):
		# A save from before a crew could change its captain knows one door and no heart.
		var port: int = VoyageState.number(crew, "port")
		_crew = {"doors": [[0, VoyageState.text(crew, "address"), port]]}
		_until = now


## Call every frame. Null while the search goes on.
func step(now: int) -> EnetTransport:
	if now >= _next_ask:
		_next_ask = now + ASK_MSEC
		DoorWatch.ask_doors(_asker, _crew)
	var open: EnetTransport = DoorWatch.open_door(_asker, _crew, now)
	if open != null or now < _until:
		return open
	var doors: Array[Array] = DoorWatch.doors_of(_crew)
	if doors.is_empty():
		return EnetTransport.new()
	var address: String = doors[0][1]
	var port: int = doors[0][2]
	return EnetTransport.new(address, port)
