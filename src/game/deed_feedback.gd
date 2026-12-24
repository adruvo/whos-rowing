class_name DeedFeedback
extends RefCounted
## What is heard and read when the crew does something together (Deeds). Part of GameFeedback.

const DONE_KEYS: Array[String] = ["POP_DEED_JAM", "POP_DEED_BRINK"]


## Returns false for any other event.
static func handle(event: SimEvent, world: WorldView, hud: Hud, boat: Vector2) -> bool:
	var above: Vector2 = world.project(boat, 3.6)
	match event.type:
		SimEvent.Type.HEAVE:
			Audio.play_sfx(&"thunk_big", 0.08)
			Audio.play_sfx(&"creak_a", 0.05)
			world.add_jolt(0.3)
			var heave: Dictionary = {"count": event.who, "need": roundi(event.value)}
			hud.pop(hud.tr("POP_HEAVE_TOGETHER").format(heave), above, Palette.ACCENT, "deed")
		SimEvent.Type.DEED:
			_done(event, world, hud, above)
		_:
			return false
	return true


static func _done(event: SimEvent, world: WorldView, hud: Hud, above: Vector2) -> void:
	var kind: int = clampi(event.who, 0, DONE_KEYS.size() - 1)
	if kind == Deeds.Kind.JAM:
		Audio.play_sfx(&"crack", 0.1)
		Audio.play_sfx(&"splash_huge", 0.1)
		world.add_jolt(0.6)
	else:
		Audio.play_sfx(&"whoosh", 0.1)
	Audio.play_sfx(&"hooray", 0.05)
	Audio.play_sfx(&"coin", 0.08)
	world.cheer(1.6)
	var text: String = "%s  +%d" % [hud.tr(DONE_KEYS[kind]), Deeds.PAY]
	hud.pop(text, above, Palette.ACCENT, "deed")
