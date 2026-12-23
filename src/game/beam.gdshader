shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Light in the air: the beam of a lighthouse, a rainbow over a fall, northern lights in the sky.
// UV.x runs across it, UV.y from its start to its end.

#include "res://src/game/look.gdshaderinc"

// 0 a beam, 1 a rainbow, 2 a curtain of northern lights.
uniform int kind = 0;
uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.66);
uniform float strength = 0.5;
uniform float motion = 1.0;
uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap;

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void vertex() {
	if (kind == 2) {
		float t = flow_time * motion;
		VERTEX.z += sin(UV.x * 9.0 + t * 0.22) * 11.0 + sin(UV.x * 23.0 - t * 0.31) * 3.0;
		VERTEX.y += sin(UV.x * 6.0 + t * 0.17) * 4.0;
	}
}

// A power of less than nothing is no number, and one such pixel makes the whole glow white: at the
// edge of a triangle UV may be a hair over 1.
void fragment() {
	float t = flow_time * motion;
	float near = smoothstep(2.0, 12.0, -VERTEX.z);
	if (kind == 0) {
		float across = pow(max(1.0 - abs(UV.x * 2.0 - 1.0), 0.0), 1.6);
		float dust = texture(foam_map, vec2(UV.x * 0.3, UV.y * 0.8 - t * 0.02)).g;
		ALBEDO = tint * strength * (0.5 + 0.8 * dust);
		ALPHA = across * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.3) * near;
	} else if (kind == 1) {
		float edge = smoothstep(0.0, 0.16, UV.x) * (1.0 - smoothstep(0.84, 1.0, UV.x));
		ALBEDO = hue(UV.x * 0.78) * strength;
		ALPHA = edge * near * smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.78, 1.0, UV.y));
	} else {
		float rays = texture(foam_map, vec2(UV.x * 1.7 + t * 0.006, 0.4)).g;
		float slow = texture(foam_map, vec2(UV.x * 0.5 - t * 0.004, 0.7)).g;
		float up = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.5) * smoothstep(0.0, 0.10, UV.y);
		vec3 paint = mix(tint, vec3(0.62, 0.28, 0.95), smoothstep(0.12, 0.8, UV.y));
		ALBEDO = paint * strength * (0.25 + 1.5 * rays) * (0.35 + slow);
		ALPHA = up * smoothstep(0.0, 0.12, UV.x) * (1.0 - smoothstep(0.88, 1.0, UV.x));
	}
}
