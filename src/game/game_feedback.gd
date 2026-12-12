class_name GameFeedback
extends RefCounted
## Turns sim events into sound, splashes, shake and pop texts. No rules here: dropping an
## event only loses feedback.

var world: WorldView
var hud: Hud
var my_slot: int = 0
## Hit-stop slows the whole engine, so only solo games use it.
var allow_hit_stop: bool = true


func _init(new_world: WorldView, new_hud: Hud) -> void:
	world = new_world
	hud = new_hud


func handle(event: SimEvent, snapshot: LegSnapshot) -> void:
	var at: Vector2 = world.project(event.position)
	match event.type:
		SimEvent.Type.STROKE:
			Audio.play_sfx(&"stroke" if event.value > 0.0 else &"stroke_back", 0.12)
			if event.who % 2 == 0:
				Audio.play_sfx(&"squeak", 0.2)
			world.splash_at(world.blade_position(event.who), 0.3)
		SimEvent.Type.SYNC:
			Audio.play_sfx(&"sync", 0.04)
			var text: String = hud.tr("POP_SYNC")
			if event.value > 1.5:
				text += " x%d" % roundi(event.value)
			hud.pop(text, world.project(snapshot.boat_position, 3.2), Palette.ACCENT)
		SimEvent.Type.CRAB:
			Audio.play_sfx(&"crab", 0.1)
			hud.pop(hud.tr("POP_CRAB"), at, Palette.CORAL)
		SimEvent.Type.BUMP:
			_bump(event)
		SimEvent.Type.CRATE_OVERBOARD:
			Audio.play_sfx(&"splash", 0.15)
			world.splash(event.position, 0.8)
			hud.pop(_crate_text(snapshot, event.who, "POP_OVERBOARD"), at, Palette.CORAL)
		SimEvent.Type.CRATE_LOST:
			Audio.play_sfx(&"deny")
			hud.pop(_crate_text(snapshot, event.who, "POP_LOST"), at, Palette.negative())
		SimEvent.Type.CRATE_DROP:
			Audio.play_sfx(&"place", 0.2)
			world.squash_crate(event.who)
		SimEvent.Type.CRATE_CRACK:
			Audio.play_sfx(&"crack", 0.1)
			world.squash_crate(event.who)
			hud.pop(hud.tr("POP_CRACK"), at, Palette.CORAL)
		_:
			_crew(event, at)


func _bump(event: SimEvent) -> void:
	var power: float = clampf(event.value / 4.0, 0.15, 1.0)
	Audio.play_sfx(&"thunk", 0.2)
	world.add_shake(power)
	world.chips(event.position, power)
	world.splash(event.position, power * 0.7)
	if event.value > 2.4:
		hud.pop(hud.tr("POP_OUCH"), world.project(event.position), Palette.CORAL)
		if allow_hit_stop:
			HitStop.trigger(hud.get_tree(), 0.05)


func _crew(event: SimEvent, at: Vector2) -> void:
	match event.type:
		SimEvent.Type.SPLASH:
			Audio.play_sfx(&"splash_big", 0.1)
			world.splash(event.position, 1.3)
			hud.pop(hud.tr("POP_SPLASH"), at, Palette.WATER)
		SimEvent.Type.CLIMB:
			Audio.play_sfx(&"place", 0.1)
			world.squash_player(event.who)
		SimEvent.Type.PULL:
			Audio.play_sfx(&"grab", 0.1)
			world.squash_player(event.who)
			hud.pop(hud.tr("POP_HEAVE"), at, Palette.positive())
		SimEvent.Type.BONK:
			Audio.play_sfx(&"thunk", 0.1)
			world.add_shake(0.5)
			hud.pop(hud.tr("POP_BONK"), at, Palette.CORAL)
		SimEvent.Type.RESCUE:
			Audio.play_sfx(&"quack")
			hud.pop(hud.tr("POP_RESCUE"), at, Palette.ACCENT)
		SimEvent.Type.GRAB:
			Audio.play_sfx(&"grab", 0.1)
			world.squash_player(event.who)
		SimEvent.Type.PLACE:
			Audio.play_sfx(&"place", 0.1)
			world.squash_player(event.who)
		SimEvent.Type.SIT, SimEvent.Type.STAND:
			Audio.play_sfx(&"squeak", 0.1)
			world.squash_player(event.who)
		SimEvent.Type.FALLS:
			Audio.play_sfx(&"whoosh")
			hud.pop(hud.tr("POP_FALLS"), at, Palette.WATER)
		SimEvent.Type.LAND:
			Audio.play_sfx(&"splash_big")
			world.add_shake(0.9)
			world.splash(event.position, 1.8)
		SimEvent.Type.CAST_OFF:
			Audio.play_sfx(&"sync")
			hud.pop(hud.tr("POP_CAST_OFF"), at, Palette.ACCENT)
		SimEvent.Type.FINISH:
			Audio.play_sfx(&"fanfare")
		SimEvent.Type.SUNK:
			Audio.play_sfx(&"sad")
		SimEvent.Type.HONK:
			Audio.play_sfx(&"honk" if event.value > 0.5 else &"shout", 0.05)
			hud.pop(hud.tr("POP_HONK" if event.value > 0.5 else "POP_HEY"), at, Palette.ACCENT)
		SimEvent.Type.DENY:
			if event.who == my_slot:
				Audio.play_sfx(&"deny")


func _crate_text(snapshot: LegSnapshot, id: int, key: String) -> String:
	var label: String = ""
	if id >= 0 and id < snapshot.crate_type.size():
		label = hud.tr(CrateDefs.label_key(snapshot.crate_type[id]))
	return hud.tr(key).format({"crate": label})
