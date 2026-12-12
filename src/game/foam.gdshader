shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
// Animated foam ring on a flat quad, for rocks, the hull and splash rings.
// COLOR.a of the instance fades the whole ring.

uniform float motion = 1.0;
uniform float inner = 0.55;
uniform float fade = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float wobble = sin(a * 5.0 + TIME * 1.6 * motion) * 0.05 + sin(a * 9.0 - TIME * 2.3 * motion) * 0.03;
	float ring = smoothstep(inner - 0.08, inner, r + wobble) * (1.0 - smoothstep(0.8, 0.95, r + wobble));
	float dots = step(0.55, hash(floor(vec2(a * 6.0, r * 9.0 - TIME * 0.8 * motion))));
	ALBEDO = vec3(1.0);
	ALPHA = clamp(ring * (0.75 + dots * 0.25), 0.0, 1.0) * COLOR.a * fade;
}
