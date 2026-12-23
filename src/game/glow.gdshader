shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Things that give light: lanterns, eyes in the dark, flames, sparks of a firework. The color is in
// the vertices times the one of the instance.

#include "res://src/game/look.gdshaderinc"

// 0 stays, 1 a lantern that rides on the water or climbs into the sky, 2 a spark.
uniform int way = 0;
uniform float strength = 1.6;
uniform float motion = 1.0;

varying vec3 stands;
varying float flicker;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	flicker = 1.0;
	if (way == 1) {
		// INSTANCE_CUSTOM: a dice, how fast it climbs (0: it floats), how high it goes.
		float dice = INSTANCE_CUSTOM.x;
		float t = flow_time * motion;
		flicker = 0.86 + 0.14 * sin(t * (5.0 + dice * 4.0) + dice * 50.0);
		if (INSTANCE_CUSTOM.y > 0.0) {
			float part = fract(t * INSTANCE_CUSTOM.y / INSTANCE_CUSTOM.z + dice);
			at.y += part * INSTANCE_CUSTOM.z;
			at.x += sin(t * 0.31 + dice * 30.0) * 1.3 * part;
			at.z += cos(t * 0.23 + dice * 20.0) * 1.3 * part;
			flicker *= smoothstep(0.0, 0.06, part) * (1.0 - smoothstep(0.8, 1.0, part));
		} else {
			at.y += wave(root.xz, 0.0, t);
			at.x += sin(t * 0.4 + dice * 30.0) * 0.3;
		}
	} else if (way == 2) {
		// INSTANCE_CUSTOM: the way it flies (m/s), when it was lit.
		float age = flow_time - INSTANCE_CUSTOM.w;
		float left = clamp(1.0 - age / 1.7, 0.0, 1.0);
		vec3 way_out = INSTANCE_CUSTOM.xyz * (1.0 - exp(-age * 2.2)) / 2.2;
		at = root + (at - root) * left * step(0.0, age) + way_out - vec3(0.0, 0.9 * age * age, 0.0);
		flicker = left * (0.7 + 0.3 * sin(age * 40.0 + root.x + INSTANCE_CUSTOM.x));
	}
	stands = at;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (veiled(stands, FRAGCOORD.xy, 1.0)) {
		discard;
	}
	// A little shape, or a ghost is cut out of paper.
	float side = way == 2 ? 1.0 : 0.62 + 0.46 * clamp(dot(normalize(NORMAL), vec3(-0.25, 0.75, 0.61)), 0.0, 1.0);
	ALBEDO = to_linear(COLOR.rgb) * strength * flicker * side;
}
