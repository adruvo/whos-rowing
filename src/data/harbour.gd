class_name Harbour
extends RefCounted
## The harbour grows with every client who is served (docs/season.md): they move in, and each of
## them opens something. Reads the season of a save (Season), keeps nothing of its own.

## One gift per stage: a kit, a bundle of letters with secret errands, or a rule of the yard.
const GIFTS: PackedStringArray = [
	"letters_friends",
	"smuggler",
	"letters_trouble",
	"racer",
	"circus",
	"letters_wet",
	"icebreaker",
	"letters_river",
	"water",
	"step",
	"yard",
	"pennant",
]
## The bits the captain's rules need (VoyageSim.gifts). The first ones are ErrandDefs.PACKS.
const BITS: PackedStringArray = [
	"letters_friends", "letters_trouble", "letters_wet", "letters_river", "step", "yard"
]
const LETTERS: int = 15
const STEP: int = 16
const YARD: int = 32
## In the save of somebody who played before the harbour grew: what was open then stays open.
const HAD: String = "had"
const NEW_THINGS: PackedStringArray = ["step", "yard", "pennant"]


## True when the save had this gift before the client moved in.
static func was_had(saved: Dictionary, gift: String) -> bool:
	return Loose.number(saved, HAD) > 0 and not NEW_THINGS.has(gift)


static func has(saved: Dictionary, gift: String) -> bool:
	if KitDefs.FIRST.has(gift):
		return true
	return was_had(saved, gift) or Season.has(saved, GIFTS.find(gift), StageDefs.ARRIVED)


## The kits a captain may pack.
static func kits(saved: Dictionary) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for id: String in KitDefs.IDS:
		if has(saved, id):
			found.append(id)
	return found


## What the rules of a voyage have to know.
static func bits(saved: Dictionary) -> int:
	var found: int = 0
	for index: int in BITS.size():
		if has(saved, BITS[index]):
			found |= 1 << index
	return found


## The stages whose clients live here now, in the order of the map.
static func residents(saved: Dictionary) -> PackedInt32Array:
	var found: PackedInt32Array = PackedInt32Array()
	for stage: int in StageDefs.count():
		if Season.has(saved, stage, StageDefs.ARRIVED):
			found.append(stage)
	return found


static func resident_key(stage: int) -> String:
	return "RESIDENT_" + StageDefs.IDS[clampi(stage, 0, StageDefs.count() - 1)].to_upper()


static func gift_key(stage: int) -> String:
	return "GIFT_" + GIFTS[clampi(stage, 0, GIFTS.size() - 1)].to_upper()
