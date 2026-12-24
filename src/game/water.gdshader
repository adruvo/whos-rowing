shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always, diffuse_burley;
// The river. The picture behind the surface is bent and swallowed by depth, so the bank runs
// down into clear shallows and the channel is dark. Everything that moves runs along the
// river: UV is metres across and along, UV2 metres to the bank and the current in m/s.
// COLOR.r says how wild the water is, COLOR.g how close a waterfall. The disc of a whirlpool
// uses the same shader with an eye, the ribbon leaves a hole for it.
//QUALITY

#include "res://src/game/look.gdshaderinc"

const float CYCLE = 2.4;
// One half in a map of 8 bits, twice.
const float FLAT = 254.0 / 255.0;

global uniform vec4 hull_place;
global uniform vec4 hull_size;
global uniform vec3 glint_way;
global uniform vec4 glint_tint : source_color;
global uniform vec4 marks_place;

uniform vec3 deep_color : source_color = vec3(0.02, 0.3, 0.4);
uniform vec3 shallow_color : source_color = vec3(0.2, 0.75, 0.7);
uniform vec3 bed_color : source_color = vec3(0.7, 0.6, 0.45);
uniform vec3 foam_color : source_color = vec3(0.95, 0.98, 1.0);
uniform float murk = 0.5;
uniform float glints = 1.0;
uniform float liveliness = 1.0;
uniform float motion = 1.0;
// 0 by day, 1 at night: then the water glows a little where it is stirred, as it does in summer.
uniform float night = 0.0;
uniform vec3 glow_color : source_color = vec3(0.32, 0.93, 0.86);
// A whirlpool: x, z, radius, spin. Radius 0 is the ribbon of the river.
uniform vec4 eye = vec4(0.0);
uniform vec4 holes[8];
uniform float dip = 0.9;
uniform sampler2D wave_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap_anisotropic;
// What boat, oars and splashes do to the surface (WaterMarks).
uniform sampler2D marks_map : repeat_disable, filter_linear, hint_default_black;
#ifndef LOW
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_map : hint_screen_texture, repeat_disable, filter_linear_mipmap;
#endif

varying vec3 at;
varying vec2 tilt;
varying vec2 wild;
varying float crest;

float funnel(float r) {
	float x = clamp(1.0 - r / eye.z, 0.0, 1.0);
	return dip * (0.35 * x + 0.65 * x * x * x);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wild = COLOR.rg;
	float t = flow_time * motion;
	float calm = 1.0 - COLOR.g;
	float h = wave(at.xz, wild.x, t) * calm;
	tilt = vec2(wave(at.xz + vec2(0.4, 0.0), wild.x, t), wave(at.xz + vec2(0.0, 0.4), wild.x, t));
	tilt = (tilt * calm - h) / 0.4;
	crest = h;
	if (eye.z > 0.0) {
		vec2 away = at.xz - eye.xy;
		float r = length(away);
		h -= funnel(r);
		tilt += away / max(r, 0.05) * (funnel(r) - funnel(r + 0.2)) / 0.2;
	}
	// Under the boat the water stays below the deck.
	vec2 off = at.xz - hull_place.xy;
	vec2 own = vec2(off.x * hull_place.w - off.y * hull_place.z,
			off.x * hull_place.z + off.y * hull_place.w) / hull_size.xy;
	float inside = (1.0 - smoothstep(0.45, 1.05, dot(own, own))) * hull_size.w;
	h = mix(h, clamp(hull_size.z - 0.22, -0.5, 0.3), inside);
	VERTEX.y += h;
	at.y += h;
}

// Two copies of the pattern run with the water and take turns, so it never tears where the
// current changes.
vec4 run(sampler2D map, vec2 p, vec2 way, float scale, float phase) {
	vec4 one = texture(map, (p - way * (phase - 0.5) * CYCLE) * scale);
	float other = fract(phase + 0.5);
	vec4 two = texture(map, (p + vec2(3.7, 1.9) - way * (other - 0.5) * CYCLE) * scale);
	return mix(one, two, abs(phase - 0.5) * 2.0);
}

void fragment() {
	float t = flow_time * motion;
	vec2 p = UV;
	vec2 way = vec2(0.0, UV2.y);
	float shore = UV2.x;
	float swirl = 0.0;
	float r = 0.0;
	if (eye.z > 0.0) {
		vec2 away = at.xz - eye.xy;
		r = length(away) / eye.z;
		// Around the eye and a little inward. World z runs up the river.
		vec2 around = vec2(-away.y, away.x) / max(length(away), 0.05) * eye.w;
		swirl = 1.0 - smoothstep(0.8, 1.05, r);
		way = mix(way, vec2(around.x, -around.y) * (2.2 + 2.6 * (1.0 - r)), swirl);
	} else {
		for (int i = 0; i < 8 && holes[i].z > 0.0; i++) {
			if (distance(at.xz, holes[i].xy) < holes[i].z) {
				discard;
			}
		}
	}
	float rough = wild.x;
	float speed = length(way);
	float phase = fract(t / CYCLE + texture(foam_map, p * 0.013).g * 0.6);
	vec2 big = run(wave_map, p, way, 0.075, phase).rg - 0.5;
	vec2 small = run(wave_map, p.yx * vec2(1.0, -1.0), way.yx * vec2(1.0, -1.0), 0.21, phase).rg - 0.5;
	small = vec2(-small.y, small.x);
	vec2 slope = (big * (0.36 + rough * 0.5) + small * (0.22 + rough * 0.3)) * liveliness;
	slope.y = -slope.y;
	slope = slope + tilt;
	// The wake, the rings and the air in the water.
	vec2 place = (at.xz - marks_place.xy) / marks_place.z + 0.5;
	vec2 border = smoothstep(vec2(0.0), vec2(0.05), min(place, 1.0 - place)) * step(1.0, marks_place.w);
	vec3 marks = texture(marks_map, place).rgb * border.x * border.y;
	vec2 leaning = marks.gb * 2.0 - FLAT * border.x * border.y;
	slope += leaning * 1.05;
	float churn = 1.0 - exp(-marks.r * 2.6);
	// The pool of a fall boils: domes of water that come up and drift off.
	float boil = 0.0;
	if (wild.y > 0.01) {
		vec2 drift = p * 0.13 - vec2(0.0, t * 0.22);
		float other = texture(foam_map, p * 0.09 + vec2(0.31, -t * 0.12)).g;
		boil = texture(foam_map, drift).g * 0.6 + other * 0.4;
		float beside = texture(foam_map, drift + vec2(0.035, 0.0)).g * 0.6 + other * 0.4;
		float ahead = texture(foam_map, drift + vec2(0.0, 0.035)).g * 0.6 + other * 0.4;
		slope += vec2(boil - beside, ahead - boil) * 3.4 * wild.y;
	}
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);

	// What lies under the surface.
	float deep;
	vec3 under;
	float away_m = -VERTEX.z;
#ifdef LOW
	deep = max(shore, 0.0) * 0.55 + 0.02;
	under = bed_color * 0.5;
#else
	vec2 bent = SCREEN_UV + up.xz * vec2(1.0, -1.0) * 0.45 / max(away_m, 4.0);
	float behind = eye_distance(texture(depth_map, bent).r, bent, INV_PROJECTION_MATRIX);
	if (behind < away_m) {
		bent = SCREEN_UV;
	}
	float straight = eye_distance(texture(depth_map, SCREEN_UV).r, SCREEN_UV, INV_PROJECTION_MATRIX);
	behind = eye_distance(texture(depth_map, bent).r, bent, INV_PROJECTION_MATRIX);
	float steep = -look.y / max(dot(look, normalize(-INV_VIEW_MATRIX[2].xyz)), 0.2);
	deep = max(behind - away_m, 0.0) * steep;
	under = texture(screen_map, bent).rgb;
	// Light that the waves gather on the bed.
	vec2 bed = p + vec2(look.x, -look.z) * deep;
	float web = texture(foam_map, bed * 0.17 + t * 0.018).r * texture(foam_map, bed * 0.13 - t * 0.021 + 0.4).r;
	under *= 1.0 + web * 5.0 * exp(-deep * 1.1) * smoothstep(0.05, 0.4, deep);
#endif
	float path = deep * (1.0 + 0.6 * (1.0 + look.y));
	vec3 clear = exp(-path * murk * (vec3(1.35) - shallow_color));
	float body = 1.0 - exp(-path * murk * 1.05);
	vec3 color = mix(shallow_color, deep_color, smoothstep(0.15, 0.95, body));
	color *= 0.86 + 0.28 * texture(foam_map, p * 0.021 - vec2(0.0, t * 0.006)).g;
	color = mix(color, deep_color * 0.45, swirl * smoothstep(0.75, 0.05, r) * 0.9);
	clear *= 1.0 - swirl * smoothstep(0.9, 0.3, r);
	// A wave of the wake shows its bright side and its dark one, whatever the light does.
	float face = dot(leaning, normalize(glint_way.xz));
	color = mix(color, shallow_color * 0.75 + vec3(0.2, 0.27, 0.32), clamp(-face * 0.8, 0.0, 0.5));
	color *= 1.0 - clamp(face * 0.75, 0.0, 0.5);
	// Under the foam the water is milky with bubbles, longer than there is foam on it.
	float milk = smoothstep(0.03, 0.7, churn);
	color = mix(color, shallow_color * 0.9 + vec3(0.10, 0.13, 0.13), milk * 0.55);
	clear *= 1.0 - milk * 0.7;

	// Foam.
	vec4 rags = run(foam_map, p, way, 0.19, phase);
	float lace = rags.r;
	float fine = run(foam_map, p + 7.0, way, 0.43, phase).r;
	float froth = lace * 0.65 + fine * 0.5;
	// What rides on the current shows how fast it runs: torn flecks and slicks, longer than wide,
	// bent by the waves under them. They go exactly as fast as the water, whatever it does.
	const vec2 LONG = vec2(1.0, 0.5);
	vec2 rides = (p + big * vec2(3.4, 5.0)) * LONG;
	vec4 raft = run(foam_map, rides, way * LONG, 0.062, phase);
	float cloud = raft.g;
	float fleck = raft.b * 0.5 + rags.b * 0.5;
	float pace = smoothstep(0.5, 3.6, speed);
	float line = smoothstep(0.60 - pace * 0.08, 0.80 - pace * 0.08, fleck * 0.72 + cloud * 0.34);
	line *= (1.0 - swirl) * smoothstep(0.2, 1.6, shore);
	color *= 1.0 - (0.10 + 0.12 * pace) * smoothstep(0.52, 0.30, cloud);
	color = mix(color, shallow_color * 1.12, line * (0.16 + 0.26 * pace));
	float stirred = 0.0;
	float foam = line * smoothstep(0.30, 0.75, froth) * (0.10 + 0.34 * pace + 0.5 * rough);
	// White caps on the crests of rapids.
	foam += smoothstep(0.62, 1.05, rough * 0.56 + crest * 3.0 * rough + cloud * 0.46 - 0.12)
			* smoothstep(0.16, 0.6, froth + rough * 0.12);
	foam += wild.y * smoothstep(0.34, 0.74, froth * 0.72 + boil * 0.5 + wild.y * 0.16);
	// Foam of the wake: a closed skin where it is fresh, then lace, then threads.
	float skin = froth * 0.8 + fine * 0.25;
	float torn = 0.92 - churn * 0.95;
	foam += smoothstep(torn, torn + 0.3, skin) * smoothstep(0.02, 0.2, churn) * 0.95;
	// Two soft lines that breathe along everything that stands in the water.
#ifdef LOW
	float rim_deep = max(shore, 0.0) * 0.5;
#else
	float rim_deep = max(straight - away_m, 0.0) * steep;
#endif
	float breath = sin(t * 0.9 + p.y * 0.35 + cloud * 5.0) * 0.05;
	float edge = 1.0 - smoothstep(0.02, 0.12 + breath * 0.6 + 0.12 * rough, rim_deep);
	float second = smoothstep(0.26 + breath, 0.33 + breath, rim_deep) * (1.0 - smoothstep(0.38 + breath, 0.5 + breath, rim_deep));
	foam += edge * smoothstep(0.12, 0.5, froth + edge * 0.18) * 0.9 + second * smoothstep(0.35, 0.65, froth) * 0.45;
	if (eye.z > 0.0) {
		// Arms of foam that wind down into the eye, and a broken ring where the pull begins.
		vec2 away = at.xz - eye.xy;
		float turn = atan(away.y, away.x) * eye.w;
		float arm = sin(turn * 3.0 - log(max(r, 0.03)) * 5.5 - t * 2.6);
		float wide = smoothstep(0.25, 0.95, arm) * smoothstep(1.0, 0.72, r) * smoothstep(0.05, 0.2, r);
		foam += wide * smoothstep(0.1, 0.42, froth) * 1.5;
		float ring = smoothstep(0.045, 0.02, abs(r - 0.97)) * smoothstep(-0.2, 0.3, sin(turn * 16.0 - t * 1.6));
		foam += ring * 0.85;
		stirred = max(wide * 0.9, ring) + smoothstep(1.0, 0.3, r) * 0.22;
		foam += smoothstep(0.12, 0.05, abs(r - 0.1)) * 0.45 * smoothstep(0.1, 0.5, froth);
	}
	foam = clamp(foam, 0.0, 1.0);

	vec3 white = foam_color * (0.72 + 0.34 * froth);
	white = mix(white, foam_color * mix(vec3(0.46, 0.66, 0.74), vec3(1.05), smoothstep(0.28, 0.78, froth * 0.55 + boil * 0.6)), wild.y);
	ALBEDO = calm(mix(color * (1.0 - clear * 0.85), white, foam));
	EMISSION = under * clear * shallow_color * 1.25 * (1.0 - foam);
	stirred = clamp(stirred + churn * 0.55 + wild.y * 0.15, 0.0, 1.2);
	EMISSION += night * (glow_color * stirred * (0.20 + 0.34 * foam) + color * 0.10);
	float pit = swirl * smoothstep(1.0, 0.7, r);
	ROUGHNESS = mix(0.09 + rough * 0.05 + pit * 0.3, 0.7, foam);
	// A steep little wave would mirror the banks as a green line.
	SPECULAR = 0.42 * (1.0 - foam) * (1.0 - 0.75 * smoothstep(0.1, 0.5, length(leaning)));
	// The sun on the water: always ahead of the boat, whatever side lights the crew.
	vec3 bounce = reflect(look, normalize(vec3(-slope.x * 1.5, 1.0, -slope.y * 1.5)));
	float hit = max(dot(bounce, normalize(glint_way)), 0.0);
	float sparkle = pow(hit, 420.0) * 5.0 + pow(hit, 26.0) * 0.10;
	EMISSION += glint_tint.rgb * sparkle * glints * (1.0 - foam) * (1.0 - pit * 0.85) * smoothstep(0.02, 0.3, deep);
}
