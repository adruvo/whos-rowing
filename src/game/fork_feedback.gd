class_name ForkFeedback
extends RefCounted
## What is heard and read around an island and a pier: the arm the boat is in, the signpost, the
## miller, and every crate that is thrown. Part of GameFeedback.

const MISS_KEYS: Array[String] = ["POP_MISS", "POP_MISS_B", "POP_MISS_C"]
const ENDS: Dictionary[int, String] = {
	ThrowSim.End.FRIEND: "POP_CAUGHT",
	ThrowSim.End.HEAD: "POP_PARCEL_HEAD",
	ThrowSim.End.WRONG: "POP_WRONG_PARCEL",
	ThrowSim.End.TUB: "POP_TUB",
}

static var _misses: int = 0


## blame puts the name of a player in front of a word (GameFeedback). False for other events.
static func handle(event: SimEvent, world: WorldView, hud: Hud, blame: Callable) -> bool:
	var at: Vector2 = world.project(event.position, 3.4)
	match event.type:
		SimEvent.Type.THROW:
			Audio.play_sfx(&"whoosh", 0.15)
			if event.who < ThrowRecord.PIER:
				world.squash_player(event.who, -0.25)
		SimEvent.Type.CATCH:
			_landed(event, world, hud, blame, at)
		SimEvent.Type.ARM:
			Audio.play_sfx(&"sync")
			hud.pop(hud.tr(RiverFork.picture_key(event.who)), at, Palette.ACCENT, "arm")
		SimEvent.Type.SIGNPOST:
			Audio.play_sfx(&"crack", 0.1)
			Audio.play_sfx(&"boing_low", 0.1)
			world.add_jolt(0.7)
			world.splash(event.position, 1.6)
			world.chips(event.position, 1.0)
			for model: CharacterModel in world.everyone():
				model.blunder(FaceModel.Mood.OOPS, 1.2)
			hud.pop(hud.tr("POP_SIGNPOST"), at, Palette.CORAL, "arm")
		SimEvent.Type.MILLER:
			var is_ours: bool = event.value > 0.5
			Audio.play_sfx(&"hooray" if is_ours else &"creak_b", 0.05)
			Audio.play_sfx(&"creak_a", 0.1)
			if is_ours:
				world.cheer(1.0)
			var color: Color = Palette.positive() if is_ours else Color("fff1d0")
			hud.pop(hud.tr("POP_MILLER" if is_ours else "POP_MILLER_SELF"), at, color, "arm")
		_:
			return false
	return true


static func _landed(
	event: SimEvent, world: WorldView, hud: Hud, blame: Callable, at: Vector2
) -> void:
	var end: ThrowSim.End = ThrowSim.end_of(event.value)
	var who: int = ThrowSim.who_in(event.value)
	var is_ours: bool = event.who < ThrowRecord.PIER
	match end:
		ThrowSim.End.MISS:
			Audio.play_sfx(&"splash_mid", 0.1)
			world.splash(event.position, 1.4)
			if is_ours:
				Audio.play_sfx(&"boing", 0.1)
				_misses += 1
				var word: String = hud.tr(MISS_KEYS[_misses % MISS_KEYS.size()])
				_say(hud, word, blame, event.who, at, Palette.CORAL)
		ThrowSim.End.RIGHT:
			Audio.play_sfx(&"coin", 0.05)
			Audio.play_sfx(&"hooray", 0.05)
			world.cheer(1.3)
			hud.pop(hud.tr("POP_DELIVERED"), at, Palette.positive(), "throw")
		ThrowSim.End.DECK:
			Audio.play_sfx(&"place", 0.1)
			world.cargo.jolt(0.2)
			if not is_ours:
				var word: String = "POP_NEW_PARCEL"
				if event.who == ThrowRecord.PIER + ThrowSim.CHUTE:
					word = "POP_FLOUR"
				hud.pop(hud.tr(word), at, Palette.ACCENT, "throw")
		ThrowSim.End.HEAD:
			Audio.play_sfx(&"thunk", 0.1)
			Audio.play_sfx(&"boing", 0.1)
			world.squash_player(who, 0.6)
			_say(hud, hud.tr(ENDS[end]), blame, who, at, Palette.CORAL)
		ThrowSim.End.FRIEND, ThrowSim.End.TUB:
			Audio.play_sfx(&"grab", 0.1)
			world.squash_player(who if end == ThrowSim.End.FRIEND else event.who, 0.3)
			_say(hud, hud.tr(ENDS[end]), blame, event.who, at, Palette.positive())
		ThrowSim.End.WRONG:
			Audio.play_sfx(&"deny", 0.1)
			hud.pop(hud.tr(ENDS[end]), at, Palette.CORAL, "throw")


static func _say(
	hud: Hud, word: String, blame: Callable, who: int, at: Vector2, color: Color
) -> void:
	var text: String = blame.call(word, who)
	hud.pop(text, at, color, "throw")
