class_name PopBoard
extends RefCounted
## Decides where floating texts go so they never cover each other: equal texts melt into
## one with a counter, a new text takes the nearest free place above the spot it belongs
## to, and when the screen is busy the oldest one makes room.

const MAX_SHOWN: int = 5
const GAP: float = 6.0
const LIFE_MSEC: int = 1150


class Pop:
	var key: String = ""
	var count: int = 1
	var rect: Rect2 = Rect2()
	var born: int = 0


var pops: Array[Pop] = []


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
	var step: float = size.y + GAP
	for ring: int in 12:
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


func _is_taken(rect: Rect2) -> bool:
	for pop: Pop in pops:
		if pop.rect.grow(GAP * 0.5).intersects(rect):
			return true
	return false


static func _inside(at: Vector2, size: Vector2, area: Rect2) -> Vector2:
	var last: Vector2 = (area.end - size).max(area.position)
	return at.clamp(area.position, last)
