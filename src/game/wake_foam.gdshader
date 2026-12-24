shader_type canvas_item;
render_mode unshaded, blend_add;
// The air in the wake (WakeRibbon): a broken line of foam on the crest of each arm, and the churned
// trail behind the stern. The water shader makes lace of it. UV and colour as in wake_wave.gdshader,
// the trail has negative metres.

uniform sampler2D foam_map : repeat_enable, filter_linear_mipmap;

varying vec4 own;

void vertex() {
	own = COLOR;
}

void fragment() {
	float along = abs(UV.y);
	float amount = 0.0;
	if (UV.y >= 0.0) {
		// Just behind the crest, torn into flecks that keep their place in the water.
		float at = UV.x * 3.0 + 0.35 + sin(along * 1.7) * 0.18;
		float crest = exp(-at * at * 2.2);
		float torn = texture(foam_map, vec2(along * 0.11, UV.x * 0.16 + 0.3)).g;
		amount = crest * smoothstep(0.30, 0.62, torn + 0.30 - own.a * 0.35) * own.r * 1.5;
	} else {
		float across = abs(UV.x) + (texture(foam_map, vec2(along * 0.06, 0.7)).g - 0.5) * 0.5;
		float body = smoothstep(1.0, 0.35, across);
		float patches = texture(foam_map, vec2(UV.x * 0.22 + 0.1, along * 0.13)).g;
		amount = body * own.r * mix(0.55, smoothstep(0.25, 0.7, patches), 0.35 + 0.65 * own.a) * 1.7;
	}
	COLOR = vec4(amount, 0.0, 0.0, 1.0);
}
