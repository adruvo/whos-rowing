class_name TroubleCue
extends Control
## One key over the own head, for whoever can do something about the trouble right now
## (TroubleAdvice). No words: the river is no place to read.

const TALL: float = 58.0
const LIFT: float = 3.1
## It stays a moment, so it does not flicker when two are equally near.
const HOLD: float = 0.35

var _cap: GlyphCap = GlyphCap.new()
var _action: StringName = TroubleAdvice.NOTHING
var _age: float = 0.0
var _left: float = 0.0


func _init() -> void:
	name = "TroubleCue"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cap.tall = TALL
	_cap.visible = false
	add_child(_cap)


## The action it shows, "" for none.
func shown() -> StringName:
	return _action if _cap.visible else TroubleAdvice.NOTHING


func update(snapshot: LegSnapshot, slot: int, world: WorldView, delta: float) -> void:
	var advice: StringName = TroubleAdvice.key(snapshot, slot)
	_left = maxf(_left - delta, 0.0)
	_age += delta
	if advice != TroubleAdvice.NOTHING:
		if advice != _action:
			_action = advice
			_age = 0.0
			_cap.text = InputHints.glyph(advice)
		_left = HOLD
	_cap.visible = _left > 0.0 and world.is_visible_point(snapshot.player_world(slot))
	if not _cap.visible:
		_action = TroubleAdvice.NOTHING
		return
	var at: Vector2 = world.project(snapshot.player_world(slot), LIFT)
	var pop: float = 1.0 + 0.45 * exp(-_age * 9.0)
	var press: float = 0.0 if Juice.reduced_motion else maxf(sin(_age * 7.0), 0.0) * 7.0
	_cap.pivot_offset = _cap.size * 0.5
	_cap.scale = Vector2.ONE * pop
	_cap.position = at + Vector2(-_cap.size.x * 0.5, -_cap.size.y - 30.0 + press)
