class_name Juice
extends RefCounted
## Tween presets shared by all screens so motion feels consistent.
## With reduced_motion on, presets jump to the end state (fades stay, they are gentle).

static var reduced_motion: bool = false
## No freezes, blinking or bright bursts (setting "flashes" off).
static var calm_flashes: bool = false


## Scale up from small with a little overshoot. For things that appear.
static func pop(target: CanvasItem, duration: float = 0.22, from_scale: float = 0.8) -> Tween:
	var tween: Tween = _tween(target)
	if reduced_motion:
		target.set("scale", Vector2.ONE)
		tween.tween_interval(0.01)
		return tween
	target.set("scale", Vector2.ONE * from_scale)
	(
		tween
		. tween_property(target, "scale", Vector2.ONE, duration)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
	return tween


## Quick scale kick that settles back. For feedback on something already visible.
static func punch(target: CanvasItem, amount: float = 0.12, duration: float = 0.18) -> Tween:
	var tween: Tween = _tween(target)
	if reduced_motion:
		tween.tween_interval(0.01)
		return tween
	target.set("scale", Vector2.ONE * (1.0 + amount))
	(
		tween
		. tween_property(target, "scale", Vector2.ONE, duration)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	return tween


static func fade_in(target: CanvasItem, duration: float = 0.2) -> Tween:
	var tween: Tween = _tween(target)
	target.modulate.a = 0.0
	target.visible = true
	tween.tween_property(target, "modulate:a", 1.0, duration)
	return tween


static func fade_out(target: CanvasItem, duration: float = 0.2) -> Tween:
	var tween: Tween = _tween(target)
	tween.tween_property(target, "modulate:a", 0.0, duration)
	return tween


## Slide in from an offset while fading. For whole screens and panels.
## The target must be placed by anchors, not by a container: a container sets the
## position of its children itself and would fight the tween.
static func slide_in(target: Control, offset: Vector2, duration: float = 0.28) -> Tween:
	var tween: Tween = _tween(target)
	target.modulate.a = 0.0
	if reduced_motion:
		tween.tween_property(target, "modulate:a", 1.0, duration * 0.5)
		return tween
	var rest: Vector2 = target.position
	target.position = rest + offset
	tween.set_parallel(true)
	tween.tween_property(target, "modulate:a", 1.0, duration * 0.8)
	tween.tween_property(target, "position", rest, duration).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_OUT
	)
	return tween


static func _tween(target: CanvasItem) -> Tween:
	var tween: Tween = target.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return tween
