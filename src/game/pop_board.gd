class_name PopBoard
extends RefCounted
## Decides where floating texts go so they never cover each other: equal texts melt into
## one with a counter, a new text takes the nearest free place above the spot it belongs
## to, and when the screen is busy the oldest one makes room.

const MAX_SHOWN: int = 3
const GAP: float = 6.0
const LIFE_MSEC: int = 1150


class Pop:
	var key: String = ""
	var count: int = 1
	var rect: Rect2 = Rect2()
	var born: int = 0


var pops: Array[Pop] = []
## Where the crew sits on the screen: no text covers it. Empty for no such place.
var keep_clear: Rect2 = Rect2()
## Lines the game itself is showing (the advice, the name of the leg): no text covers them.
var lines: Array[Rect2] = []


## Forgets texts that have faded out.
func expire(now_msec: int) -> void:
	for index: int in range(pops.size() - 1, -1, -1):
		if now_msec - pops[index].born > LIFE_MSEC:
			pops.remove_at(index)


## The text with this key that is still on screen, or null.
func find(key: String) -> Pop:
	for pop: Pop in pops:
		if pop.key == key:
			return pop
	return null


## Counts a repeated text up and keeps it alive.
func repeat(pop: Pop, now_msec: int) -> void:
	pop.count += 1
	pop.born = now_msec


## Finds a place for a text of this size near a point, inside area.
func add(key: String, at: Vector2, size: Vector2, area: Rect2, now_msec: int) -> Pop:
	while pops.size() >= MAX_SHOWN:
		pops.pop_front()
	var pop: Pop = Pop.new()
	pop.key = key
	pop.born = now_msec
	var start: Vector2 = _inside(at - size * 0.5, size, area)
	pop.rect = Rect2(start, size)
	if keep_clear.intersects(pop.rect):
		start = _beside(pop.rect, area)
		pop.rect.position = start
	var step: float = size.y + GAP
	for ring: int in 32:
		# Up first, then down when there is no room above.
		for way: float in [-1.0, 1.0]:
			var tried: Rect2 = Rect2(start + Vector2(0.0, way * step * 0.5 * float(ring)), size)
			tried.position = _inside(tried.position, size, area)
			if not _is_taken(tried):
				pop.rect = tried
				pops.append(pop)
				return pop
	pops.append(pop)
	return pop


## The nearest place out of the crew's rectangle: above it, or to a side when the crew is
## high on the screen.
func _beside(rect: Rect2, area: Rect2) -> Vector2:
	var above: float = keep_clear.position.y - rect.size.y - GAP
	if above >= area.position.y:
		return Vector2(rect.position.x, above)
	var right: bool = rect.get_center().x >= keep_clear.get_center().x
	var x: float = keep_clear.end.x + GAP if right else keep_clear.position.x - rect.size.x - GAP
	return _inside(Vector2(x, rect.position.y), rect.size, area)


func _is_taken(rect: Rect2) -> bool:
	if keep_clear.intersects(rect):
		return true
	for line: Rect2 in lines:
		if line.intersects(rect):
			return true
	for pop: Pop in pops:
		if pop.rect.grow(GAP * 0.5).intersects(rect):
			return true
	return false


static func _inside(at: Vector2, size: Vector2, area: Rect2) -> Vector2:
	var last: Vector2 = (area.end - size).max(area.position)
	return at.clamp(area.position, last)
