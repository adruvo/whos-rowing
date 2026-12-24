class_name CaptainWatch
extends RefCounted
## Decides what becomes of a crew whose captain is gone. A guest asks it every frame whether to
## wait, to take the helm or to go to somebody who has taken it. A captain asks it whether there
## is a better captain of the same crew: then it steps down. How anybody can know depends on the
## way the crew travels: DoorWatch for direct addresses, LobbyWatch for the lobby of a platform.
## This base class is the answer of a transport that cannot tell: the captain never changes.

enum Verdict { WAIT, TAKE, DIAL }

## A line on which nothing came for so long is worth a look.
const SUSPECT_MSEC: int = 1500
## When this process itself stood still for longer than this, the silence was our own.
const OWN_GAP_MSEC: int = 1500

## The will of the last captain, null before it came.
var will: CrewWill
## Slot and door of this player in it.
var my_slot: int = 0
var my_door: int = 0
## Where to go after a DIAL, where to open after a TAKE.
var way: NetTransport
## The captain said goodbye or is gone for good, at this time. 0 = not as far as we know.
var gone_at: int = 0

## False when nobody can tell who comes next.
var _follows: bool = false
var _last_look: int = 0
## Taking the helm did not work here: somebody else has to.
var _passed: bool = false


## Guest: news from the captain. key: this player's own.
func learn(new_will: CrewWill, key: String) -> void:
	will = new_will
	my_slot = will.slot_of_key(key)
	my_door = will.seats[my_slot]["door"] if my_slot >= 0 else 0
	gone_at = 0
	_passed = false


## True when somebody of this crew could go on without the captain.
func can_follow() -> bool:
	return _follows and will != null and my_slot >= 0 and my_slot != will.captain


## True when the captain's machine answers although its game says nothing.
func captain_answers(_now: int) -> bool:
	return false


func goodbye(now: int) -> void:
	gone_at = maxi(now, 1)


func pass_turn() -> void:
	_passed = true


## Guest: call every frame. silence: how long nothing came from the captain. is_lost: there is no
## connection to the captain at all.
func look(now: int, _silence: int, _is_lost: bool) -> Verdict:
	_last_look = now
	return Verdict.WAIT


## Captain: from now on this player is the one others have to find. new_will: the first will of
## this captain, port: where it listens.
func command(new_will: CrewWill) -> void:
	will = new_will
	my_slot = will.captain
	my_door = will.seats[my_slot]["door"]
	gone_at = 0


## Captain: call every frame. here: how many people are in this boat, the captain too. Returns
## the way to a better captain of the same crew, null when this one stays.
func find_better(now: int, _here: int) -> NetTransport:
	_last_look = now
	return null


## Captain: goes on purpose. heir: key of the guest who comes next, "" for nobody.
func retire(_heir: String) -> void:
	stop()


func stop() -> void:
	pass


## How to find this crew again after a crash (SaveProfile.last_crew), {} when there is no way.
func way_back() -> Dictionary:
	return {}
