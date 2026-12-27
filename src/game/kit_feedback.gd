class_name KitFeedback
extends RefCounted
## What is heard, seen and read at the places of the boat and of the kits (docs/stations.md). Part
## of GameFeedback.

const BEATS: Dictionary[KitRules.Beat, String] = {
	KitRules.Beat.STOWED: "POP_STOWED",
	KitRules.Beat.RUINED: "POP_RUINED",
	KitRules.Beat.HOP: "POP_ALL_HOP",
	KitRules.Beat.SINKING: "POP_SINKING",
	KitRules.Beat.SAVED: "POP_SAVED",
	KitRules.Beat.TREASURE: "POP_TREASURE",
	KitRules.Beat.MORE: "POP_MORE",
}


## Returns false for any other event.
static func handle(event: SimEvent, world: WorldView, hud: Hud) -> bool:
	match event.type:
		SimEvent.Type.POLE:
			if event.value > 0.5:
				Audio.play_sfx(&"thunk", 0.12)
				Audio.play_sfx(&"creak_a", 0.1)
				world.splash(event.position, 0.45)
				world.add_jolt(0.25)
			else:
				Audio.play_sfx(&"dip", 0.3)
		SimEvent.Type.CRATE_HELD:
			Audio.play_sfx(&"creak_b", 0.2)
			world.squash_crate(event.who)
			hud.pop(hud.tr("POP_HELD"), world.project(event.position), Palette.positive(), "held")
		SimEvent.Type.ROCK_BREAK:
			Audio.play_sfx(&"crack", 0.1)
			Audio.play_sfx(&"splash_huge", 0.15)
			world.scenery.break_rock(roundi(event.value))
			world.chips(event.position, 1.6)
			world.splash(event.position, 1.5)
			world.cheer(1.0)
			hud.pop(hud.tr("POP_ROCK_BREAK"), world.project(event.position, 2.0), Palette.ACCENT)
		SimEvent.Type.KIT:
			_beat(event, world, hud)
		_:
			return false
	return true


static func _beat(event: SimEvent, world: WorldView, hud: Hud) -> void:
	var beat: KitRules.Beat = clampi(roundi(event.value), 0, BEATS.size() - 1) as KitRules.Beat
	var color: Color = Palette.ACCENT
	match beat:
		KitRules.Beat.STOWED:
			Audio.play_sfx(&"place", 0.1)
		KitRules.Beat.RUINED:
			Audio.play_sfx(&"deny")
			color = Palette.CORAL
		KitRules.Beat.HOP:
			Audio.play_sfx(&"bleat", 0.1)
			Audio.play_sfx(&"boing", 0.1)
			Audio.play_sfx(&"whoosh", 0.1)
			world.cargo.jolt(0.5)
			world.cheer(0.8)
		KitRules.Beat.SINKING:
			Audio.play_sfx(&"glug")
			Audio.play_sfx(&"scream", 0.1)
			world.add_jolt(0.6)
			color = Palette.CORAL
		KitRules.Beat.SAVED:
			Audio.play_sfx(&"hooray", 0.05)
			world.cheer(2.0)
			color = Palette.positive()
		KitRules.Beat.MORE:
			Audio.play_sfx(&"glug")
			color = Palette.CORAL
		KitRules.Beat.TREASURE:
			Audio.play_sfx(&"coin", 0.05)
			Audio.play_sfx(&"relief", 0.05)
	hud.pop(hud.tr(BEATS[beat]), world.project(event.position, 3.2), color, "kit")
