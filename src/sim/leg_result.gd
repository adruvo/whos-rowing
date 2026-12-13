class_name LegResult
extends RefCounted
## The outcome of one leg and what it paid.

enum Outcome { NONE, DELIVERED, SUNK, LATE }

var outcome: Outcome = Outcome.NONE
var loaded: int = 0
var delivered: int = 0
var cargo_pay: int = 0
var time_bonus: int = 0
var sync_bonus: int = 0
var dry_bonus: int = 0
## Contract of the leg (ContractDefs id, "" = none) and what it paid (0 = failed).
var contract: String = ""
var contract_pay: int = 0
var seconds: float = 0.0
var synced: int = 0
var swims: int = 0


func total() -> int:
	return cargo_pay + time_bonus + sync_bonus + dry_bonus + contract_pay


## True when the voyage may go on: the boat arrived with at least one crate.
func is_success() -> bool:
	return outcome == Outcome.DELIVERED and delivered > 0


func to_dict() -> Dictionary:
	return {
		"outcome": int(outcome),
		"loaded": loaded,
		"delivered": delivered,
		"cargo_pay": cargo_pay,
		"time_bonus": time_bonus,
		"sync_bonus": sync_bonus,
		"dry_bonus": dry_bonus,
		"contract": contract,
		"contract_pay": contract_pay,
		"seconds": seconds,
		"synced": synced,
		"swims": swims,
	}


static func from_dict(data: Dictionary) -> LegResult:
	var result: LegResult = LegResult.new()
	result.outcome = clampi(_int(data, "outcome"), 0, Outcome.LATE) as Outcome
	result.loaded = _int(data, "loaded")
	result.delivered = _int(data, "delivered")
	result.cargo_pay = _int(data, "cargo_pay")
	result.time_bonus = _int(data, "time_bonus")
	result.sync_bonus = _int(data, "sync_bonus")
	result.dry_bonus = _int(data, "dry_bonus")
	var raw_contract: Variant = data.get("contract", "")
	if raw_contract is String:
		var id: String = raw_contract
		result.contract = id if ContractDefs.index_of(id) >= 0 else ""
	result.contract_pay = _int(data, "contract_pay")
	result.synced = _int(data, "synced")
	result.swims = _int(data, "swims")
	var raw: Variant = data.get("seconds", 0.0)
	if raw is float or raw is int:
		result.seconds = raw
	return result


static func _int(data: Dictionary, key: String) -> int:
	var raw: Variant = data.get(key, 0)
	if raw is int or raw is float:
		var number: float = raw
		return int(number)
	return 0
