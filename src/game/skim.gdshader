shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Foam and rings that lie on the water (SprayField): patches of lace that drift, grow and
// dissolve, and circles that run outward. Third column: 1 for a ring, how wild the water is,
// a seed.

#include "res://src/game/look.gdshaderinc"

global uniform vec4 hull_place;
global uniform vec4 hull_size;

uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap_anisotropic;

varying float part;
varying float ring;
varying float seed;
varying vec2 at_water;

void vertex() {
	vec3 speed = MODEL_MATRIX[0].xyz;
	vec3 born = MODEL_MATRIX[1].xyz;
	vec3 more = MODEL_MATRIX[2].xyz;
	float age = flow_time - born.x;
	part = age / max(born.y, 0.01);
	ring = more.x;
	seed = more.z;
	vec3 at = MODEL_MATRIX[3].xyz + speed * (1.0 - exp(-1.1 * age)) / 1.1;
	float size = born.z * (ring > 0.5 ? 0.35 + 1.9 * sqrt(max(part, 0.0)) : 0.62 + 0.75 * sqrt(max(part, 0.0)));
	size *= step(0.0, part) * step(part, 1.0);
	float spin = seed * 6.283;
	vec2 corner = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * VERTEX.xz * size;
	at.xz += corner;
	at.y += wave(at.xz, more.y, flow_time) + 0.05;
	at_water = at.xz;
	vec3 eye_at = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(eye_at + normalize(-eye_at) * 0.16, 1.0);
	VERTEX = eye_at;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float away = length(p);
	float lace = texture(foam_map, at_water * 0.24 + seed * 3.1).r * 0.7
			+ texture(foam_map, at_water * 0.55 + seed).r * 0.45;
	float amount;
	if (ring > 0.5) {
		float line = smoothstep(0.075, 0.0, abs(away - 0.9)) * 0.8 + 0.45 * smoothstep(0.05, 0.0, abs(away - 0.62));
		amount = line * (1.0 - part) * (0.45 + 0.8 * lace);
	} else {
		float mask = 1.0 - smoothstep(0.25, 1.0, away + (lace - 0.4) * 0.35);
		float gone = 0.22 + part * 0.5;
		amount = mask * smoothstep(gone, gone + 0.2, lace * 0.75 + mask * 0.35 * (1.0 - part));
	}
	// Foam lies on the water, never on the deck.
	vec2 off = at_water - hull_place.xy;
	vec2 own = vec2(off.x * hull_place.w - off.y * hull_place.z,
			off.x * hull_place.z + off.y * hull_place.w) / hull_size.xy;
	amount *= mix(1.0, smoothstep(0.7, 1.0, dot(own, own)), hull_size.w);
	ALBEDO = mix(vec3(0.62, 0.80, 0.90), vec3(1.38, 1.44, 1.5), smoothstep(0.25, 0.8, lace));
	ALPHA = clamp(amount, 0.0, 1.0) * smoothstep(0.0, 0.06, part) * 0.92;
}
