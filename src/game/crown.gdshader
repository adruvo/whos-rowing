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

void vertex() {
	vec3 lean = MODEL_MATRIX[0].xyz;
	vec3 born = MODEL_MATRIX[1].xyz;
	seed = MODEL_MATRIX[2].y;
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
	float strand = texture(foam_map, vec2(UV.x * 2.0 + seed, UV.y * 0.16 - part * 0.22)).b;
	float lace = texture(foam_map, vec2(UV.x * 1.0 + seed, UV.y * 0.35 - part * 0.3)).r;
	float gone = part * 0.75 + UV.y * 0.35;
	float amount = smoothstep(gone - 0.12, gone + 0.12, strand * 0.65 + lace * 0.5 + 0.22);
	vec3 clear = vec3(0.55, 0.82, 0.9);
	ALBEDO = mix(clear, vec3(1.0), clamp(UV.y * 0.9 + lace * 0.7 + strand * 0.2, 0.0, 1.0)) * 1.35;
	ALPHA = amount * (1.0 - smoothstep(0.65, 1.0, part)) * mix(0.6, 0.95, UV.y);
}
