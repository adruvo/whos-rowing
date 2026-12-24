class_name TroubleStage
extends RefCounted
## What a TroubleActor may look at: the river, the boat, the crew and the picture of now.

var river: River
var boat_root: Node3D
var boat: BoatModel
var players: Array[CharacterModel] = []
## One per seat, seen while nobody holds that oar.
var ducks: Array[CharacterModel] = []
var picture: LegSnapshot
## CrateDefs types of the cargo of this leg.
var types: PackedByteArray = PackedByteArray()


func player(slot: int) -> CharacterModel:
	return players[slot] if slot >= 0 and slot < players.size() else null


## Whoever holds the oar of a seat, a duck or a player. Null for nobody.
func rower(seat: int) -> CharacterModel:
	if seat < 0 or seat >= picture.oar_owner.size():
		return null
	var owner: int = picture.oar_owner[seat]
	if owner >= 0:
		return player(owner)
	return ducks[seat] if seat < ducks.size() else null


func head_of(slot: int) -> Vector3:
	var who: CharacterModel = player(slot)
	return who.crown() if who != null else boat_root.global_position + Vector3.UP * 1.6


## How high the crates are piled up at a place on the deck (m over the deck).
func pile(at: Vector2) -> float:
	var most: float = 0.0
	for id: int in picture.crate_zone.size():
		if picture.crate_zone[id] != CrateState.Zone.DECK:
			continue
		if picture.crate_position[id].distance_to(at) < CrateModel.SIZE * 0.7:
			most = maxf(most, float(picture.crate_level[id] + 1) * CrateModel.SIZE)
	return most


## The middle of the boat, at the height of the heads.
func middle() -> Vector3:
	return boat_root.global_position + Vector3.UP * 1.3
