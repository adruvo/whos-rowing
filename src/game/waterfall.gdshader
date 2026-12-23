shader_type spatial;
render_mode cull_disabled, diffuse_burley, depth_draw_always;
// The falling sheet of a waterfall: clear and dark at the lip, then it tears into strands and
// is white at the foot. UV.x runs across the river in metres, UV.y from the lip (0) to the
// pool (1).

#include "res://src/game/look.gdshaderinc"

uniform vec3 deep_color : source_color = vec3(0.07, 0.55, 0.72);
uniform vec3 shallow_color : source_color = vec3(0.30, 0.83, 0.82);
uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float motion = 1.0;

varying float bulge;

void vertex() {
	float t = flow_time * motion;
	bulge = sin(UV.x * 1.9 + t * 0.8) * 0.5 + sin(UV.x * 4.3 - t * 1.3) * 0.3;
	VERTEX += NORMAL * bulge * 0.16 * UV.y;
}

void fragment() {
	float t = flow_time * motion;
	float fall = pow(UV.y, 0.72);
	float strand = texture(foam_map, vec2(UV.x * 0.055, fall * 0.10 - t * 0.16)).b;
	float thin = texture(foam_map, vec2(UV.x * 0.16 + 0.3, fall * 0.22 - t * 0.33)).b;
	float lace = texture(foam_map, vec2(UV.x * 0.16, fall * 0.55 - t * 0.62)).r;
	float clump = texture(foam_map, vec2(UV.x * 0.05, fall * 0.28 - t * 0.38)).g;
	// The river runs into the sheet in tongues: no seam across the lip.
	float tongue = strand * 0.7 + texture(foam_map, vec2(UV.x * 0.31 + 0.1, fall * 0.2 - t * 0.3)).b * 0.5;
	if (tongue < 0.95 - 7.5 * UV.y) {
		discard;
	}
	float body = strand * 0.55 + thin * 0.3 + clump * 0.35;
	float white = smoothstep(0.62, 0.92, body + UV.y * 0.55 + lace * 0.22 * UV.y);
	white = max(white, smoothstep(0.86, 1.0, UV.y) * 0.9);
	// Lumps of water overtake the sheet and strands lie in each other's shade.
	float lump = texture(foam_map, vec2(UV.x * 0.09 + 0.6, fall * 0.42 - t * 0.85)).g;
	float relief = clamp(strand * 0.75 + thin * 0.45 + (lump - 0.5) * 0.9 * UV.y - 0.12, 0.0, 1.0);
	vec3 color = mix(deep_color * 0.8, shallow_color, smoothstep(0.35, 0.8, body + UV.y * 0.2) * smoothstep(0.0, 0.5, UV.y + 0.08));
	ALBEDO = calm(mix(color, mix(vec3(0.50, 0.68, 0.78), vec3(0.97, 0.99, 1.0), smoothstep(0.15, 0.75, relief)), white));
	NORMAL = normalize(NORMAL + vec3((strand - 0.5) * 1.1 + (thin - 0.5) * 0.6, (lump - 0.5) * 0.8 * UV.y, 0.0));
	ROUGHNESS = mix(0.12, 0.75, white);
	SPECULAR = 0.5;
	EMISSION = shallow_color * 0.10 * (1.0 - white);
	RIM = 0.4;
}
