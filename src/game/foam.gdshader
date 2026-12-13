shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
// Chunky cartoon foam on a flat quad, for rocks, the hull and splash rings: a solid white
// band with a lumpy edge and a second, broken band outside of it.
// COLOR.a of the instance fades the whole ring by eating it up from the outside.

uniform float motion = 1.0;
uniform float inner = 0.55;
uniform float outer = 0.9;
uniform float fade = 1.0;
// 2 is a circle, higher is boxier (a hull).
uniform float boxy = 2.0;
uniform float lumps = 7.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = pow(pow(abs(p.x), boxy) + pow(abs(p.y), boxy), 1.0 / boxy);
	float a = atan(p.y, p.x);
	float t = TIME * motion;
	float lump = abs(sin(a * lumps * 0.5 + t * 0.9)) * 0.6 + abs(sin(a * (lumps * 0.5 + 2.0) - t * 1.3)) * 0.4;
	float strength = COLOR.a * fade;
	float width = (outer - inner) * strength;
	float edge = inner + width * (0.35 + 0.4 * lump);
	float body = step(inner - 0.12, r) * (1.0 - smoothstep(edge, edge + 0.02, r));
	float gap = step(0.1, sin(a * lumps - t * 0.7));
	float line = smoothstep(edge + 0.07, edge + 0.085, r) * (1.0 - smoothstep(edge + 0.115, edge + 0.13, r)) * gap;
	ALBEDO = vec3(1.0);
	ALPHA = clamp(body * 0.95 + line * 0.75, 0.0, 1.0) * smoothstep(0.0, 0.12, strength);
}
