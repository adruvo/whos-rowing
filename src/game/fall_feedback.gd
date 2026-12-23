class_name FallFeedback
extends RefCounted
## The sound and the words of a waterfall (FallShow): the roar grows, somebody gulps, and when the
## boat hangs over the edge everything goes quiet. Then the crew screams, the pool booms, and a
## breath later they cheer.

## Seconds of quiet over the edge, and how far the music goes down in it.
const HUSH_SECONDS: float = 0.5
const HUSH_DEPTH: float = 0.96

var world: WorldView
var hud: Hud


func _init(new_world: WorldView, new_hud: Hud) -> void:
	world = new_world
	hud = new_hud
	world.falls.beat.connect(_on_beat)


func _on_beat(beat: FallShow.Beat) -> void:
	match beat:
		FallShow.Beat.NOTICE:
			Audio.play_sfx(&"gulp", 0.05)
			Audio.music.duck(0.35, FallShow.NOTICE_SECONDS)
		FallShow.Beat.ALL_SEE:
			Audio.play_sfx(&"gasp", 0.04)
			Audio.music.duck(0.6, FallShow.ALL_SECONDS)
			# The view down is worth more than words: what happens now is told after it.
			hud.hold_pops(true)
		FallShow.Beat.EDGE:
			hud.hold_pops(true)
			Audio.hush(HUSH_SECONDS)
			Audio.music.duck(HUSH_DEPTH, HUSH_SECONDS)
			Audio.play_sfx(&"creak_b")
		FallShow.Beat.PLUNGE:
			Audio.music.sting(MusicBook.FALLS)
			Audio.play_sfx(&"plunge")
			Audio.play_sfx(&"scream", 0.06)
			_say("POP_FALLS", 5.2)
		FallShow.Beat.POOL:
			Audio.play_sfx(&"splash_huge")
			Audio.play_sfx(&"boom")
			Audio.play_sfx(&"thunk_big")
			world.add_jolt(1.0)
			world.cargo.jolt(0.3)
			Audio.play_sfx(&"glug", 0.1)
		FallShow.Beat.ALIVE:
			Audio.play_sfx(&"hooray", 0.05)
			hud.hold_pops(false)
			_say("POP_LANDING", 5.6)
		_:
			hud.hold_pops(false)


func _say(key: String, lift: float) -> void:
	var at: Vector2 = world.camera.unproject_position(world.boat_root.position + Vector3.UP * lift)
	hud.pop(hud.tr(key), at, Palette.ACCENT, Hud.FALLS)
