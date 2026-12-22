class_name WaterShape
extends RefCounted
## The height of the drawn water at a place and moment: the same waves as in water.gdshader
## and the funnels of the whirlpools. Only for the eye: the rules know a flat river.

## Depth of a whirlpool at its eye (m).
const DIP: float = 0.95
## The clock of everything that flows, in seconds (global shader parameter flow_time).
static var clock: float = 0.0


## One frame further.
static func advance(delta: float) -> void:
	clock += delta
	RenderingServer.global_shader_parameter_set("flow_time", clock)


## Where the hull lies, so the water stays out of it. amount: 0 while it flies or is sunk.
static func tell(at: Vector3, heading: float, amount: float) -> void:
	RenderingServer.global_shader_parameter_set(
		"hull_place", Vector4(at.x, at.z, sin(heading), cos(heading))
	)
	RenderingServer.global_shader_parameter_set("hull_size", Vector4(1.5, 4.0, at.y, amount))


static func wave(at: Vector2, rough: float, time: float) -> float:
	var swell: float = sin(time * 1.7 + at.y * 0.55 + at.x * 0.4) * 0.035
	var chop: float = sin(
		at.y * 1.25 + at.x * 0.45 + 1.3 * sin(at.x * 0.6 + time * 0.6) + time * 2.6
	)
	chop += 0.6 * sin(at.y * 0.8 - at.x * 0.9 + time * 1.9)
	return swell * (1.0 + rough) + chop * 0.105 * rough


## How wild the water is at a place down the river, 0..1.
static func rough_at(river: River, y: float) -> float:
	return clampf((river.current_at(y) - 1.6) / 2.0, 0.0, 1.0)


## 0 on open water, 1 in the white water of a fall.
static func fall_at(river: River, y: float) -> float:
	var amount: float = 0.0
	for fall_y: float in river.falls:
		amount = maxf(amount, 1.0 - smoothstep(2.5, 7.0, absf(y - fall_y - 2.0)))
	return amount


## Height over the still water at a sim point, now.
static func height(river: River, point: Vector2) -> float:
	var lift: float = wave(Vector2(point.x, -point.y), rough_at(river, point.y), clock)
	if Juice.reduced_motion:
		lift = 0.0
	return lift * (1.0 - fall_at(river, point.y)) - dip(river, point)


## How far a whirlpool lowers the water at a sim point.
static func dip(river: River, point: Vector2) -> float:
	for whirl: Vector4 in river.whirls:
		var away: float = point.distance_to(Vector2(whirl.x, whirl.y))
		if away < whirl.z:
			var part: float = 1.0 - away / whirl.z
			return DIP * (0.35 * part + 0.65 * part * part * part)
	return 0.0
