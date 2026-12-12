extends GdUnitTestSuite

var _resets: int = 0


func before_test() -> void:
	_resets = 0


func _make_ref() -> RefCounted:
	return RefCounted.new()


func _make_node() -> Node:
	return Node.new()


func _count_reset(_item: Object) -> void:
	_resets += 1


func test_acquire_creates_then_reuses() -> void:
	var pool: ObjectPool = ObjectPool.new(_make_ref)
	var first: Object = pool.acquire()
	assert_int(pool.total_created).is_equal(1)
	assert_int(pool.live_count()).is_equal(1)
	pool.release(first)
	assert_int(pool.idle_count()).is_equal(1)
	assert_int(pool.live_count()).is_equal(0)
	var second: Object = pool.acquire()
	assert_object(second).is_same(first)
	assert_int(pool.total_created).is_equal(1)


func test_prewarm_fills_idle_up_to_limit() -> void:
	var pool: ObjectPool = ObjectPool.new(_make_ref, Callable(), 3)
	pool.prewarm(10)
	assert_int(pool.idle_count()).is_equal(3)
	assert_int(pool.total_created).is_equal(3)


func test_reset_runs_on_release() -> void:
	var pool: ObjectPool = ObjectPool.new(_make_ref, _count_reset)
	pool.release(pool.acquire())
	pool.release(pool.acquire())
	assert_int(_resets).is_equal(2)


func test_release_above_limit_frees_nodes() -> void:
	var pool: ObjectPool = ObjectPool.new(_make_node, Callable(), 1)
	var a: Node = pool.acquire()
	var b: Node = pool.acquire()
	pool.release(a)
	pool.release(b)
	assert_int(pool.idle_count()).is_equal(1)
	assert_bool(is_instance_valid(a)).is_true()
	assert_bool(is_instance_valid(b)).is_false()
	pool.clear()
	assert_bool(is_instance_valid(a)).is_false()
	assert_int(pool.idle_count()).is_equal(0)


func test_freed_idle_objects_are_skipped() -> void:
	var pool: ObjectPool = ObjectPool.new(_make_node)
	var node: Node = pool.acquire()
	pool.release(node)
	node.free()
	var next: Node = pool.acquire()
	assert_bool(is_instance_valid(next)).is_true()
	assert_int(pool.total_created).is_equal(2)
	next.free()


func test_clear_queues_nodes_that_are_in_the_tree() -> void:
	var pool: ObjectPool = ObjectPool.new(_make_node)
	var node: Node = pool.acquire()
	add_child(node)
	pool.release(node)
	pool.clear()
	assert_bool(node.is_queued_for_deletion()).is_true()
