class_name CrewTrial
extends RefCounted
## Plays whole voyages with AutoPilots of one style and adds up how it went. Used by the
## balance test and tools/sim_probe.gd.

const SHOPPING: Array[String] = ["high_rails", "repair", "hull_plates", "grippy_deck"]
## Pointing this far away from the river counts as "the boat is sideways".
const SIDEWAYS: float = PI * 0.3

var talks: bool = true
var voyages: int = 0
var won: int = 0
var legs: int = 0
var sunk: int = 0
var late: int = 0
var river_ticks: int = 0
var sideways_ticks: int = 0
## Times the boat turned past a right angle.
var spins: int = 0
var bumps: int = 0
var loaded: int = 0
var delivered: int = 0
var earned: int = 0
var sync_bonus: int = 0
var strokes: int = 0
var synced: int = 0
var contracts: int = 0
## Bumps inside fog banks, and the worst water level of a leg summed up.
var fog_bumps: int = 0
var fog_ticks: int = 0
var water: float = 0.0
var condition: float = 0.0
var distance: float = 0.0


func play(
	river: int, players: int, seed_value: int, style: AutoPilot.Style, sloppy: float = 0.0
) -> VoyageSim:
	var voyage: VoyageSim = VoyageSim.new(river, players, seed_value)
	var pilots: Array[AutoPilot] = []
	var inputs: Array[PlayerInput] = SimFixtures.inputs(players)
	for slot: int in players:
		pilots.append(AutoPilot.new(slot, seed_value, sloppy))
		pilots[slot].style = style
		pilots[slot].talks = talks
	var across: bool = false
	var worst_water: float = 0.0
	var guard: int = 0
	while voyage.phase != VoyageSim.Phase.ENDED and guard < 400000:
		guard += 1
		if voyage.phase != VoyageSim.Phase.LEG:
			for id: String in SHOPPING:
				voyage.buy(id)
			if voyage.phase == VoyageSim.Phase.SHOP and voyage.contract.is_empty():
				voyage.choose_contract(voyage.offers[0])
			for slot: int in players:
				voyage.set_ready(slot)
			continue
		var leg: LegSim = voyage.leg
		for slot: int in players:
			inputs[slot] = pilots[slot].step(leg)
		var before: int = leg.bumps
		voyage.step(inputs)
		if leg.is_foggy():
			fog_ticks += 1
			fog_bumps += leg.bumps - before
		worst_water = maxf(worst_water, leg.bilge.level)
		if leg.phase == LegSim.Phase.RIVER:
			var drift: float = absf(leg.boat.drift_angle(leg.river))
			sideways_ticks += 1 if drift > SIDEWAYS else 0
			if drift > PI * 0.5 and not across:
				spins += 1
			across = drift > (PI * 0.5 if not across else PI * 0.35)
		if voyage.phase != VoyageSim.Phase.LEG:
			_count_leg(voyage, leg)
			water += worst_water
			worst_water = 0.0
	voyages += 1
	won += 1 if voyage.won else 0
	contracts += voyage.contracts_done
	earned += voyage.earned
	return voyage


func sideways_share() -> float:
	return float(sideways_ticks) / maxf(float(river_ticks), 1.0)


func sync_share() -> float:
	return float(synced * 2) / maxf(float(strokes), 1.0)


func lost_share() -> float:
	return 1.0 - float(delivered) / maxf(float(loaded), 1.0)


func speed() -> float:
	return distance / maxf(float(river_ticks) * BoatSim.DT, 1.0)


func per_leg(total: int) -> float:
	return float(total) / maxf(float(legs), 1.0)


func report() -> String:
	var coins: float = float(earned) / maxf(float(voyages), 1.0)
	var parts: PackedStringArray = [
		"won %d/%d (sunk %d late %d)" % [won, voyages, sunk, late],
		"sideways %d%%" % roundi(sideways_share() * 100.0),
		"spins %.1f" % per_leg(spins),
		"bumps %.1f" % per_leg(bumps),
		"lost cargo %d%%" % roundi(lost_share() * 100.0),
		"sync %d%%" % roundi(sync_share() * 100.0),
		"%.2f m/s" % speed(),
		"%.0f s" % (per_leg(river_ticks) / 30.0),
		"water %d%%" % roundi(water / maxf(float(legs), 1.0) * 100.0),
		"fog bumps %.1f/min" % (float(fog_bumps) / maxf(float(fog_ticks) / 1800.0, 0.01)),
		"contracts %.1f" % (float(contracts) / maxf(float(voyages), 1.0)),
		"sync bonus %.0f per leg" % per_leg(sync_bonus),
		"%d coins per voyage" % roundi(coins),
	]
	return ", ".join(parts)


func _count_leg(voyage: VoyageSim, leg: LegSim) -> void:
	var result: LegResult = voyage.last_result
	legs += 1
	sunk += 1 if result.outcome == LegResult.Outcome.SUNK else 0
	late += 1 if result.outcome == LegResult.Outcome.LATE else 0
	river_ticks += leg.river_ticks
	bumps += leg.bumps
	loaded += result.loaded
	delivered += result.delivered
	sync_bonus += result.sync_bonus
	strokes += leg.rhythm.strokes_total
	synced += leg.rhythm.synced_total
	distance += leg.boat.position.y - River.DOCK_Y
