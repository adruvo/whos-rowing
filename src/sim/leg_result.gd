class_name LegResult
extends RefCounted
## The outcome of one leg and what it paid.

enum Outcome { NONE, DELIVERED, SUNK, LATE }

var outcome: Outcome = Outcome.NONE
var loaded: int = 0
var delivered: int = 0
## Crates that had to arrive, one on a voyage without the map (StageDefs.needed).
var needed: int = 1
var cargo_pay: int = 0
var time_bonus: int = 0
var sync_bonus: int = 0
var dry_bonus: int = 0
## Contract of the leg (ContractDefs id, "" = none) and what it paid (0 = failed).
var contract: String = ""
var contract_pay: int = 0
## Extra pay of the difficulty (DifficultyDefs.bonus).
var bonus_pay: int = 0
## Lost ducklings that came along, each pays Ducklings.PAY.
var ducklings: int = 0
## What the crew did together (Deeds), each pays Deeds.PAY.
var deeds: int = 0
## What the people on the piers paid (Mail).
var mail_pay: int = 0
var seconds: float = 0.0
var synced: int = 0
var swims: int = 0


func total() -> int:
	var extras: int = time_bonus + sync_bonus + dry_bonus + duckling_pay() + deed_pay()
	extras += mail_pay
	return cargo_pay + extras + contract_pay + bonus_pay


func duckling_pay() -> int:
	return ducklings * Ducklings.PAY


func deed_pay() -> int:
	return deeds * Deeds.PAY


## True when the voyage may go on: the boat arrived with enough crates.
func is_success() -> bool:
	return outcome == Outcome.DELIVERED and delivered >= maxi(needed, 1)


func to_dict() -> Dictionary:
	return {
		"outcome": int(outcome),
		"loaded": loaded,
		"delivered": delivered,
		"needed": needed,
		"cargo_pay": cargo_pay,
		"time_bonus": time_bonus,
		"sync_bonus": sync_bonus,
		"dry_bonus": dry_bonus,
		"contract": contract,
		"contract_pay": contract_pay,
		"bonus_pay": bonus_pay,
		"ducklings": ducklings,
		"deeds": deeds,
		"mail_pay": mail_pay,
		"seconds": seconds,
		"synced": synced,
		"swims": swims,
	}


static func from_dict(data: Dictionary) -> LegResult:
	var result: LegResult = LegResult.new()
	result.outcome = clampi(Loose.number(data, "outcome"), 0, Outcome.LATE) as Outcome
	result.loaded = Loose.number(data, "loaded")
	result.delivered = Loose.number(data, "delivered")
	result.needed = maxi(Loose.number(data, "needed"), 1)
	result.cargo_pay = Loose.number(data, "cargo_pay")
	result.time_bonus = Loose.number(data, "time_bonus")
	result.sync_bonus = Loose.number(data, "sync_bonus")
	result.dry_bonus = Loose.number(data, "dry_bonus")
	var raw_contract: Variant = data.get("contract", "")
	if raw_contract is String:
		var id: String = raw_contract
		result.contract = id if ContractDefs.index_of(id) >= 0 else ""
	result.contract_pay = Loose.number(data, "contract_pay")
	result.bonus_pay = Loose.number(data, "bonus_pay")
	result.ducklings = clampi(Loose.number(data, "ducklings"), 0, Ducklings.MOST)
	result.deeds = clampi(Loose.number(data, "deeds"), 0, 15)
	result.mail_pay = maxi(Loose.number(data, "mail_pay"), 0)
	result.synced = Loose.number(data, "synced")
	result.swims = Loose.number(data, "swims")
	var raw: Variant = data.get("seconds", 0.0)
	if raw is float or raw is int:
		result.seconds = raw
	return result
