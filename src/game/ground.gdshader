shader_type spatial;
render_mode cull_back, diffuse_burley;
// The land along the river: wet edge, sand, turf with a dirt lip, meadow, and rock wherever
// it is steep. UV.x is metres from the water's edge (negative under water), UV2 the height
// over the water and how much of a gorge this is.
//QUALITY

#include "res://src/game/look.gdshaderinc"

uniform vec3 sand : source_color;
uniform vec3 grass : source_color;
uniform vec3 dark : source_color;
uniform vec3 cliff : source_color;
uniform float snow = 0.0;
uniform float turf = 1.5;
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap;

varying vec3 at;
varying vec3 up;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
}

float rock_grain(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(3.0));
	w /= w.x + w.y + w.z;
	return texture(grain_map, p.zy * 0.11).g * w.x + texture(grain_map, p.xz * 0.11).g * w.y
			+ texture(grain_map, p.xy * 0.11).g * w.z;
}

void fragment() {
	vec3 n = normalize(up);
	float macro = texture(foam_map, at.xz * 0.011).g;
	float mid = texture(foam_map, at.xz * 0.06 + 0.3).g;
	float blades = texture(grain_map, at.xz * 0.24).r;
	float stone = rock_grain(at, n);
	float fine = texture(grain_map, at.xz * 0.55 + 0.17).g;
	float off = UV.x + (mid - 0.5) * 1.7;
	vec3 beach = sand * (0.80 + 0.42 * fine) * (0.93 + 0.14 * mid);
	// Meadow: light and dark sweeps, blades up close.
	float shade = smoothstep(0.30, 0.72, macro * 0.7 + mid * 0.3);
	vec3 meadow = mix(grass, dark, shade * 0.85 + smoothstep(14.0, 60.0, UV.x) * 0.3);
	meadow *= 0.66 + 0.68 * mix(blades, 0.5, snow * 0.75);
	meadow = mix(meadow, meadow * vec3(1.18, 1.06, 0.72), smoothstep(0.62, 0.85, mid) * (1.0 - snow) * 0.6);
	// Near the water, where one looks: thick clumps with light tips, and earth where feet have been.
	float near = smoothstep(22.0, 9.0, UV.x) * (1.0 - snow);
	float clump = texture(foam_map, at.xz * vec2(0.19, 0.27) + 0.6).g;
	meadow *= mix(vec3(1.0), vec3(0.70, 0.80, 0.72), smoothstep(0.50, 0.62, clump) * near);
	meadow *= mix(vec3(1.0), vec3(1.22, 1.14, 0.92), smoothstep(0.42, 0.50, clump) * smoothstep(0.58, 0.50, clump) * near);
	float bare = smoothstep(0.36, 0.26, mid) * smoothstep(0.52, 0.40, clump) * near;
	meadow = mix(meadow, sand * vec3(0.66, 0.58, 0.48) * (0.7 + 0.6 * fine), bare * 0.8);
	float lawn = smoothstep(turf - 0.35, turf + 0.35, off);
	vec3 color = mix(beach, meadow, lawn);
	// The lip of the turf throws a small shade on the sand.
	float lip = smoothstep(turf - 0.8, turf - 0.25, off) * (1.0 - lawn);
	color *= 1.0 - lip * 0.38 * (1.0 - snow * 0.6);
	// Rock in layers.
	float steep = 1.0 - smoothstep(0.60, 0.80, n.y + (stone - 0.5) * 0.25);
	float layer = at.y * 0.85 + macro * 0.9 + (stone - 0.5) * 0.35;
	float bed = smoothstep(0.1, 0.35, abs(fract(layer) - 0.5));
	float band = texture(foam_map, vec2(floor(layer) * 0.173, 0.37)).g;
	vec3 wall = cliff * (0.80 + 0.36 * band) * (0.80 + 0.20 * bed) * (0.42 + 1.16 * stone);
	color = mix(color, wall, steep);
#ifndef LOW
	if (snow > 0.5) {
		// Drifts: long ridges the wind made, blue on the lee side, and crystals that glitter.
		float ridge = texture(foam_map, vec2(at.x * 0.021 + at.z * 0.012, at.z * 0.055 - at.x * 0.02)).g;
		float ahead = texture(foam_map, vec2((at.x + 0.6) * 0.021 + at.z * 0.012, at.z * 0.055 - (at.x + 0.6) * 0.02)).g;
		color *= mix(vec3(1.0), vec3(0.70, 0.82, 1.0), smoothstep(-0.01, 0.045, ridge - ahead) * 0.75 * (1.0 - steep));
		vec2 cell = floor(at.xz * 22.0);
		vec2 dice = fract(sin(vec2(dot(cell, vec2(12.9, 78.2)), dot(cell, vec2(39.3, 11.1)))) * 43758.5);
		vec3 facing = normalize(CAMERA_POSITION_WORLD - at);
		float glint = step(0.93, dice.x) * pow(max(sin(dice.y * 40.0 + dot(facing, vec3(37.0, 21.0, 29.0))), 0.0), 24.0);
		EMISSION = vec3(0.9, 0.95, 1.0) * glint * 1.6 * (1.0 - steep) * smoothstep(38.0, 8.0, -VERTEX.z);
	}
#endif
	// Wet where the water reaches, darker the deeper.
	float wet = 1.0 - smoothstep(0.03, 0.26 + (mid - 0.5) * 0.12, UV2.x);
	color *= mix(vec3(1.0), vec3(0.50, 0.52, 0.55), wet * (1.0 - snow * 0.35));
	color *= mix(1.0, 0.55, smoothstep(0.0, -3.0, UV2.x));
	ALBEDO = calm(color);
	ROUGHNESS = mix(0.95, 0.32, wet);
	SPECULAR = mix(0.15, 0.5, wet);
	RIM = 0.25 * (1.0 - wet);
	RIM_TINT = 0.6;
}
