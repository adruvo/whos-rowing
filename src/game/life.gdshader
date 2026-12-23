shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Animals and people that only live for the eye. They move here, not in a script: birds
// circle and beat their wings, fish jump, ducks bob, villagers wave and sheep graze.
// UV2.x of the mesh is how much a corner moves with the wing or the arm. The color of the
// instance: rgb tints what is white in the mesh, a is a dice for its own time.

#include "res://src/game/look.gdshaderinc"

// 0 bobs on the water, 1 jumps out of it, 2 flies in circles, 3 stands and waves,
// 4 grazes, 5 flutters over the meadow.
uniform int way = 0;
uniform float motion = 1.0;

varying vec3 stands;

void vertex() {
	float dice = INSTANCE_CUSTOM.x;
	float t = flow_time * motion + dice * 40.0;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 p = VERTEX;
	vec3 shift = vec3(0.0);
	float turn = 0.0;
	float nod = 0.0;
	if (way == 0) {
		shift = vec3(sin(t * 0.21) * 0.7, wave(root.xz, 0.0, flow_time * motion) + 0.02, cos(t * 0.17) * 0.9);
		turn = sin(t * 0.21) * 0.8;
		nod = sin(t * 2.1) * 0.05;
	} else if (way == 1) {
		float cycle = fract(t / (5.0 + dice * 4.0));
		float jump = cycle * (5.0 + dice * 4.0) / 1.1;
		float in_air = step(jump, 1.0);
		shift = vec3(0.0, in_air * 5.2 * jump * (1.0 - jump) - 0.6 - (1.0 - in_air) * 3.0, (jump - 0.5) * -2.6 * in_air);
		nod = mix(-1.1, 1.1, jump);
	} else if (way == 2) {
		float round_way = t * (0.16 + dice * 0.05);
		float wide = 13.0 + dice * 9.0;
		shift = vec3(cos(round_way) * wide, sin(t * 0.6) * 0.8, sin(round_way) * wide);
		turn = -round_way;
		float beat = sin(t * 7.0) * (0.4 + 0.6 * step(0.0, sin(t * 0.9)));
		p.y += abs(p.x) * UV2.x * beat * 0.9;
	} else if (way == 3) {
		float glad = max(sin(t * 0.5 + dice * 6.0), 0.0);
		shift.y = abs(sin(t * 5.0)) * 0.12 * glad;
		p.x += sin(t * 9.0) * 0.16 * UV2.x * glad;
		turn = sin(t * 0.3) * 0.4;
	} else if (way == 4) {
		nod = smoothstep(-0.2, 0.4, sin(t * 0.33)) * 0.10;
		turn = sin(t * 0.11) * 0.5;
	} else {
		shift = vec3(sin(t * 0.7) * 1.4, sin(t * 1.9) * 0.35, cos(t * 0.53) * 1.4);
		turn = t * 0.6;
		p.y += abs(p.x) * UV2.x * sin(t * 13.0) * 1.1;
	}
	p.yz = mat2(vec2(cos(nod), sin(nod)), vec2(-sin(nod), cos(nod))) * p.yz;
	vec3 n = NORMAL;
	p.xz = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * p.xz;
	n.xz = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * n.xz;
	NORMAL = n;
	vec3 at = (MODEL_MATRIX * vec4(p, 1.0)).xyz + shift;
	stands = at;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	if (!IN_SHADOW_PASS && veiled(stands, FRAGCOORD.xy, 1.0)) {
		discard;
	}
	vec3 color = to_linear(COLOR.rgb);
	ALBEDO = calm(color);
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
	float brim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	EMISSION = rim_tint.rgb * (color + 0.05) * brim * 0.8;
}
