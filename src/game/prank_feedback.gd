class_name PrankFeedback
extends RefCounted
## What is heard, seen and read when somebody lays hands on a friend (Pranks). Part of
## GameFeedback.

const KEYS: Dictionary[int, String] = {
	Pranks.Trick.HAT: "POP_PRANK_HAT",
	Pranks.Trick.HAT_BACK: "POP_PRANK_BACK",
	Pranks.Trick.HEAD: "POP_PRANK_HEAD",
	Pranks.Trick.TOSS: "POP_PRANK_TOSS",
	Pranks.Trick.EAR: "POP_PRANK_EAR",
}


## Returns false for any other event.
static func handle(event: SimEvent, world: WorldView, hud: Hud) -> bool:
	if event.type != SimEvent.Type.PRANK:
		return false
	var trick: Pranks.Trick = Pranks.trick_of(event.value)
	var by: int = Pranks.author_of(event.value)
	var people: Array[CharacterModel] = world.everyone()
	if maxi(event.who, by) >= people.size() or event.who < 0 or not KEYS.has(trick):
		return true
	var victim: CharacterModel = people[event.who]
	var joker: CharacterModel = people[by]
	match trick:
		Pranks.Trick.HAT, Pranks.Trick.HAT_BACK:
			Audio.play_sfx(&"plop", 0.12)
			joker.cheer(0.9)
			victim.blunder(FaceModel.Mood.OOPS, 1.6)
			victim.glare(joker.crown(), 2.2)
		Pranks.Trick.HEAD:
			Audio.play_sfx(&"thunk", 0.1)
			Audio.play_sfx(&"boing", 0.15)
			victim.squash(0.9)
			victim.wobble(0.7)
			joker.cheer(0.9)
		Pranks.Trick.TOSS:
			Audio.play_sfx(&"whoosh", 0.12)
			Audio.play_sfx(&"boing_low", 0.1)
			joker.squash(-0.5)
			victim.toss(0.9)
		Pranks.Trick.EAR:
			Audio.play_sfx(&"boing", 0.1)
			victim.toss(0.45)
			victim.blunder(FaceModel.Mood.PANIC, 1.2)
			joker.cheer(0.7)
	hud.pop(hud.tr(KEYS[trick]), world.project(event.position, 2.6), Palette.CORAL, "prank")
	return true
