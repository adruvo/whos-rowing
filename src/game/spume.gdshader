shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// What a waterfall throws up at its foot, again and again without a script: torn clumps of
// foam that jump and fall back, and slow clouds of mist. INSTANCE_CUSTOM: a dice, 1 for mist,
// size in meters, seconds for one round. Everything thins out over the boat, so the crew
// and the hull can always be read.
//QUALITY

#include "res://src/game/look.gdshaderinc"

global uniform vec4 hull_place;

uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap;
uniform float motion = 1.0;
#ifndef LOW
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
#endif

varying float part;
varying float dice;
varying float mist;
varying float clear;
// 1 for what climbs over the lip: it stays until it is up there.
varying float thin;

void vertex() {
	dice = INSTANCE_CUSTOM.x;
	mist = min(INSTANCE_CUSTOM.y, 1.0);
	// A plume climbs over the lip: this many meters per second.
	float climb = max(INSTANCE_CUSTOM.y - 1.0, 0.0);
	thin = climb > 0.0 ? 1.0 : 0.0;
	float round_time = INSTANCE_CUSTOM.w;
	float turns = flow_time * motion / round_time + dice * 7.0;
	part = fract(turns);
	// Another place on every round.
	float again = fract(sin(floor(turns) * 12.9898 + dice * 78.233) * 43758.5453);
	float age = part * round_time;
	vec3 at = MODEL_MATRIX[3].xyz;
	at.x += (again - 0.5) * 2.4;
	float up = mix(2.4 + 2.2 * again, 0.9 + 0.6 * again, mist);
	at.y += (up + climb) * age - mix(4.6, 0.16, mist) * age * age;
	at.z -= mix(1.3 + 1.2 * dice, 0.9, mist) * age;
	float size = INSTANCE_CUSTOM.z * mix(0.55 + 0.75 * part, 0.6 + 0.9 * part, mist);
	float away = distance(at.xz, hull_place.xy);
	clear = mix(0.12, 1.0, smoothstep(2.2, 5.2, away));
	// Mist between the camera and the crew would whiten the whole landing.
	if (eye_place.w > 0.5) {
		vec3 line = seen_place.xyz - eye_place.xyz;
		float along = clamp(dot(at - eye_place.xyz, line) / max(dot(line, line), 0.01), 0.0, 1.0);
		float aside = distance(at, eye_place.xyz + line * along) - 0.55 * size;
		clear = min(clear, mix(0.06, 1.0, smoothstep(0.8, 4.5, aside)));
	}
	float spin = dice * 40.0 + (dice - 0.5) * age * 1.5;
	vec2 corner = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * VERTEX.xy;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(corner * size, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float round_edge = 1.0 - smoothstep(0.15, 1.0, length(p));
	float cloud = texture(foam_map, UV * 0.3 + dice * 5.0).g;
	float lace = texture(foam_map, UV * 0.55 + dice * 3.0).r;
	float soft = round_edge * smoothstep(0.15, 0.85, cloud + round_edge * 0.3)
			* smoothstep(0.0, 0.2, part) * mix((1.0 - part) * 0.72, (1.0 - smoothstep(0.72, 1.0, part)) * 0.55, thin);
	float torn = smoothstep(0.42 + part * 0.35, 0.62 + part * 0.35, lace * 0.6 + cloud * 0.3 + round_edge * 0.45)
			* smoothstep(0.0, 0.05, part) * (1.0 - smoothstep(0.75, 1.0, part)) * 0.95;
	float amount = mix(torn, soft, mist) * clear;
#ifndef LOW
	float behind = eye_distance(texture(depth_map, SCREEN_UV).r, SCREEN_UV, INV_PROJECTION_MATRIX);
	amount *= smoothstep(0.0, mix(0.25, 1.1, mist), behind + VERTEX.z);
#endif
	amount *= smoothstep(1.5, 5.0, -VERTEX.z);
	vec3 shade = mix(vec3(0.66, 0.80, 0.88), vec3(1.12, 1.17, 1.22), clamp(lace * 0.8 + 0.35 - p.y * 0.25, 0.0, 1.0));
	ALBEDO = calm(mix(shade, vec3(0.93, 0.97, 1.0), mist));
	ALPHA = amount;
}
