shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// The sheet of water that stands up round something that falls in, or before a blade that
// digs in: it opens like a flower, tears at the top and falls back (SprayField). The mesh is
// a tube: UV.x around, UV.y up. First column: which way it leans, third: height of the water
// over the origin and a seed.

#include "res://src/game/look.gdshaderinc"

uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap;

varying float part;
varying float seed;
varying float big;

void vertex() {
	vec3 lean = MODEL_MATRIX[0].xyz;
	vec3 born = MODEL_MATRIX[1].xyz;
	seed = MODEL_MATRIX[2].y;
	// The sheets of a whole boat that comes down are thick and white with air.
	big = smoothstep(0.9, 1.5, born.z);
	part = (flow_time - born.x) / max(born.y, 0.01);
	float alive = step(0.0, part) * step(part, 1.0);
	float p = clamp(part, 0.0, 1.0);
	float open = 0.35 + 0.85 * sqrt(p);
	float tall = 3.4 * p * (1.0 - p) * (0.72 + 0.4 * sin(UV.x * 31.4 + seed * 9.0) * UV.y);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 way = VERTEX.xz;
	// Higher on the side it leans to.
	float side = 0.6 + 0.7 * clamp(dot(way, lean.xz), -0.6, 1.0);
	at.xz += (way * open * (0.75 + UV.y * 0.6) + lean.xz * UV.y * p * 0.7) * born.z * alive;
	at.y += UV.y * tall * side * born.z * alive;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	// Fingers of different length reach up out of a thin skin of water, and the longer it stands
	// the less skin is left between them. You look through it, only its edges catch the light.
	float strand = texture(foam_map, vec2(UV.x * 3.0 + seed, UV.y * 0.12 - part * 0.12 + seed)).b;
	float coarse = texture(foam_map, vec2(UV.x * 2.0 - seed, 0.37 + seed)).g;
	float lace = texture(foam_map, vec2(UV.x * 3.0 + seed, UV.y * 0.5 - part * 0.25)).r;
	float tip = 0.34 + 0.52 * smoothstep(0.15, 0.85, strand * 0.65 + coarse * 0.55);
	float below = tip - UV.y;
	float body = smoothstep(0.0, 0.05, below);
	float brim = body * (1.0 - smoothstep(0.02, 0.17, below));
	float holes = smoothstep(part * 1.1 - 0.28, part * 1.1 + 0.02, lace * 0.75 + (1.0 - UV.y) * 0.35);
	float ribs = smoothstep(0.45, 0.85, strand);
	float light = clamp(brim * 0.95 + ribs * 0.45 + (1.0 - holes) * 0.3 + big * 0.3 * lace, 0.0, 1.0);
	ALBEDO = mix(vec3(0.42, 0.74, 0.84), vec3(1.18, 1.22, 1.26), light);
	ALPHA = body * holes * mix(0.2 + 0.35 * big, 0.88, light) * (1.0 - smoothstep(0.55, 1.0, part)) * smoothstep(0.0, 0.05, UV.y + 0.03);
}
