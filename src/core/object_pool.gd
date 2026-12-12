class_name ObjectPool
extends RefCounted
## Reuses objects instead of allocating them every time (bullets, particles, popups).
##
## The factory creates one object, the optional reset callable is run on release.
## Nodes stay wherever the caller put them; hide them in the reset callable.

var max_idle: int = 1024
var total_created: int = 0

var _factory: Callable
var _reset: Callable
var _idle: Array[Object] = []
var _live: int = 0


func _init(factory: Callable, reset: Callable = Callable(), idle_limit: int = 1024) -> void:
	_factory = factory
	_reset = reset
	max_idle = idle_limit


func prewarm(count: int) -> void:
	for index: int in count:
		if _idle.size() >= max_idle:
			return
		_idle.append(_create())


func acquire() -> Object:
	_live += 1
	while not _idle.is_empty():
		# Variant on purpose: an idle node may have been freed with its parent.
		var candidate: Variant = _idle.pop_back()
		if is_instance_valid(candidate):
			var item: Object = candidate
			return item
	return _create()


func release(item: Object) -> void:
	if not is_instance_valid(item):
		return
	_live = maxi(_live - 1, 0)
	if _reset.is_valid():
		_reset.call(item)
	if _idle.size() >= max_idle:
		_dispose(item)
		return
	_idle.append(item)


func idle_count() -> int:
	return _idle.size()


func live_count() -> int:
	return _live


## Frees every idle object. Live objects stay owned by the caller.
func clear() -> void:
	for item: Object in _idle:
		_dispose(item)
	_idle.clear()


func _create() -> Object:
	total_created += 1
	var created: Object = _factory.call()
	return created


func _dispose(item: Object) -> void:
	if not is_instance_valid(item) or item is RefCounted:
		return
	if item is Node:
		var node: Node = item
		if node.is_inside_tree():
			node.queue_free()
			return
	item.free()
