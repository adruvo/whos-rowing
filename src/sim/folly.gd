class_name Folly
extends RefCounted
## What no sensible crew would do: the third seal of a stage (docs/season.md). Told from the state
## of a leg like a Contract, and some of them are one. Nothing is stored here.

const HONKS: int = 25
const KNOCKS: int = 12
const CRABS: int = 6
## Ids that are no contract.
const OWN: PackedStringArray = ["concert", "swimmer", "ducks", "all_up", "pinball", "crabs"]


static func is_known(id: String) -> bool:
	return OWN.has(id) or ContractDefs.index_of(id) >= 0


static func name_key(id: String) -> String:
	return "FOLLY_" + id.to_upper()


static func state(id: String, leg: LegSim) -> Contract.State:
	if not OWN.has(id):
		return Contract.state(id, leg)
	if leg.phase != LegSim.Phase.DONE:
		return Contract.State.OPEN
	var is_done: bool = leg.outcome == LegResult.Outcome.DELIVERED and _is_met(id, leg)
	return Contract.State.DONE if is_done else Contract.State.FAILED


## How far they are, x of y. Zero for those one cannot count.
static func counted(id: String, leg: LegSim) -> Vector2i:
	match id:
		"concert":
			return Vector2i(mini(leg.honks, HONKS), HONKS)
		"pinball":
			return Vector2i(mini(leg.bumps, KNOCKS), KNOCKS)
		"crabs":
			return Vector2i(mini(leg.crabs, CRABS), CRABS)
		"ducks":
			return Vector2i(Ducklings.count(leg.ducklings), leg.river.ducklings.size())
	return Vector2i.ZERO


static func _is_met(id: String, leg: LegSim) -> bool:
	match id:
		"swimmer":
			return _in_state(leg, CrewMember.State.SWIMMING) > 0
		"all_up":
			return _in_state(leg, CrewMember.State.SEATED) == 0
	var so_far: Vector2i = counted(id, leg)
	return so_far.y > 0 and so_far.x >= so_far.y


static func _in_state(leg: LegSim, wanted: CrewMember.State) -> int:
	var total: int = 0
	for member: CrewMember in leg.crew.members:
		total += 1 if member.state == wanted else 0
	return total
