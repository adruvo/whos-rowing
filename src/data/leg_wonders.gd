class_name LegWonders
extends RefCounted
## Every leg of every river has one thing that the crew talks about afterwards ("the one with the
## mine cart"), and is named after it. Which one, and where it stands. The view plays it
## (LegWonder), the rules know nothing of it.

## Four per river, in the order of RiverDefs.IDS.
const IDS: PackedStringArray = [
	"windmill",
	"duck",
	"bell",
	"gate",
	"ghosts",
	"lanterns",
	"totems",
	"beam",
	"cart",
	"keyhole",
	"giant",
	"catapult",
	"bones",
	"kings",
	"train",
	"drop",
	"snowman",
	"choir",
	"aurora",
	"whale",
	"pumpkin",
	"balloons",
	"fireworks",
	"kraken",
]
## These go over the river or stand on both banks: they need a place of their own.
const SPANS: PackedStringArray = ["gate", "cart", "keyhole", "bones", "kings", "train"]
## These need no landmark on the bank: they come where the river is calm, not in the pool of a fall.
const FREE: PackedStringArray = ["lanterns", "aurora", "whale", "balloons", "fireworks", "kraken"]
## Nothing worth a look comes so soon after a waterfall, or so shortly before one (m).
const AFTER_FALL: float = 46.0
const BEFORE_FALL: float = 14.0
## How much of both banks a span takes: along the river and from the water (m).
const SPAN_ROOM: float = 6.0
const SPAN_OUT: float = 13.0

static var _key: Vector3i = Vector3i.MIN
static var _place: float = 0.0


static func of(river_index: int, leg_index: int) -> String:
	var river: int = clampi(river_index, 0, RiverDefs.count() - 1)
	var leg: int = posmod(leg_index, RiverDefs.LEGS_PER_RIVER)
	return IDS[river * RiverDefs.LEGS_PER_RIVER + leg]


static func name_key(river_index: int, leg_index: int) -> String:
	return "WONDER_" + of(river_index, leg_index).to_upper()


static func is_span(river: River) -> bool:
	return SPANS.has(of(river.river_index, river.leg_index))


## Meters down the river to it.
static func place(river: River) -> float:
	var key: Vector3i = Vector3i(river.river_index, river.leg_index, river.seed_value)
	if key == _key:
		return _place
	_key = key
	_place = BankLife.landmark_place(river).y
	if of(river.river_index, river.leg_index) == "drop" and not river.falls.is_empty():
		_place = river.falls[river.falls.size() - 1]
	elif is_span(river) or FREE.has(of(river.river_index, river.leg_index)):
		_place = _span_place(river)
	return _place


## The first stretch of open river past a third of the way, then before it, clear of the landmark.
static func _span_place(river: River) -> float:
	var mark: float = BankLife.landmark_place(river).y
	var from: float = river.length * 0.36
	for attempt: int in 3:
		var room: float = 9.0 if attempt < 2 else 5.0
		for step: int in 80:
			var y: float = from + float(step) * 3.0
			if y > river.finish_y() - 24.0:
				y -= river.finish_y() - 24.0 - River.DOCK_Y - 40.0
			if attempt == 0 and _is_near_fall(river, y):
				continue
			if BankLife.is_open(river, y, room) and absf(y - mark) > 16.0:
				return y
	return from


static func _is_near_fall(river: River, y: float) -> bool:
	for fall: float in river.falls:
		if y - fall < AFTER_FALL and fall - y < BEFORE_FALL:
			return true
	return false


## True where a span stands on the banks, so no tree grows into it.
static func is_built_on(river: River, offset: float, y: float) -> bool:
	return is_span(river) and offset < SPAN_OUT and absf(y - place(river)) < SPAN_ROOM
