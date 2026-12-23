class_name HitStop
extends RefCounted
## Short global slow down on a heavy impact. Safe to call repeatedly, the longest wins.

static var _active_until_msec: int = 0
static var _restore_scale: float = 1.0
## True until time_scale is back. Longer than is_active(): the time can be over while the
## frame that restores the scale has not run yet. A hit in that gap must not take the slow
## scale for the normal one, or the game stays slow for good.
static var _slowed: bool = false


static func is_active() -> bool:
	return Time.get_ticks_msec() < _active_until_msec


## Slows the whole game for duration seconds of real time, then restores time_scale.
static func trigger(tree: SceneTree, duration: float = 0.06, time_scale: float = 0.05) -> void:
	if duration <= 0.0 or Juice.reduced_motion or Juice.calm_flashes:
		return
	var until: int = Time.get_ticks_msec() + int(duration * 1000.0)
	if _slowed:
		_active_until_msec = maxi(_active_until_msec, until)
		return
	_active_until_msec = until
	_slowed = true
	_restore_scale = Engine.time_scale
	Engine.time_scale = time_scale
	_wait_and_restore(tree)


## Looks at the start of every frame. A timer of the scene tree came too late on a slow computer:
## it runs out in the middle of the frame, behind whatever else waited for its time.
static func _wait_and_restore(tree: SceneTree) -> void:
	while is_active():
		await tree.process_frame
	Engine.time_scale = _restore_scale
	_slowed = false
