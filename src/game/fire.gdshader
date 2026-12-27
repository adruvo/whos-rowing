shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// A fire somebody has to see and put out: fog does not turn it gray. The color is in the vertices.

#include "res://src/game/look.gdshaderinc"

uniform float strength = 1.7;

varying vec3 stands;

void vertex() {
	stands = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (veiled(stands, FRAGCOORD.xy, 1.0)) {
		discard;
	}
	float side = 0.62 + 0.46 * clamp(dot(normalize(NORMAL), vec3(-0.25, 0.75, 0.61)), 0.0, 1.0);
	ALBEDO = to_linear(COLOR.rgb) * strength * side;
}
