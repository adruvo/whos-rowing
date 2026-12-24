class_name SecretLetter
extends RefCounted
## The letter one player gets about the own errand (docs/whose-fault.md), as four bytes. Everybody
## gets one at the start of a leg, also when nothing is in it, so that neither the size nor the
## moment of a packet tells anything. It goes to one guest and never around.

const SIZE: int = 4
const DONE: int = 1
const VOID: int = 2

var leg: int = 0
## ErrandDefs.Errand, or ErrandSim.NONE.
var errand: int = ErrandSim.NONE
var steps: int = 0
var is_done: bool = false
## The captain who knew the errands is gone.
var is_void: bool = false


static func create(errands: ErrandSim, slot: int, new_leg: int) -> SecretLetter:
	var letter: SecretLetter = SecretLetter.new()
	letter.leg = new_leg
	if errands.has(slot):
		letter.errand = errands.errands[slot]
		letter.steps = errands.steps(slot)
		letter.is_done = errands.is_done(slot)
	return letter


func to_bytes() -> PackedByteArray:
	var flags: int = (DONE if is_done else 0) | (VOID if is_void else 0)
	return PackedByteArray([leg & 0xFF, errand + 1, clampi(steps, 0, 255), flags])


## Null for anything that is no letter.
static func read(body: PackedByteArray) -> SecretLetter:
	if body.size() != SIZE or body[1] > ErrandDefs.count():
		return null
	var letter: SecretLetter = SecretLetter.new()
	letter.leg = body[0]
	letter.errand = body[1] - 1
	letter.is_done = body[3] & DONE != 0
	letter.is_void = body[3] & VOID != 0
	if letter.errand != ErrandSim.NONE:
		letter.steps = mini(body[2], ErrandDefs.GOALS[letter.errand])
	return letter


func is_empty() -> bool:
	return errand == ErrandSim.NONE
