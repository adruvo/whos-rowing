shader_type canvas_item;
render_mode unshaded, blend_mix;
// The two arms of the wake (WakeRibbon), as a lean of the water like marks_wave.gdshader. UV.x runs
// across an arm, UV.y are metres along the way of the boat, so the pattern stays with the water.
// Colour: how strong, the way the arm runs (x, z), how much of its life is gone.

varying vec4 own;

void vertex() {
	own = COLOR;
}

void fragment() {
	float y = UV.x * 3.0;
	float along = UV.y;
	// Two waves follow the first, and it is built of short ones that stand like feathers.
	float bend = sin(along * 1.7) * 0.18 + sin(along * 0.61 + 2.0) * 0.2;
	float at = y + bend;
	float slope = (at * cos(1.9 * at) + 1.9 * sin(1.9 * at)) * exp(-0.42 * at * at) * 0.62;
	float feather = 0.80 + 0.20 * sin(along * 4.6 + y * 1.3);
	vec2 out_way = normalize(own.gb * 2.0 - 1.0);
	vec2 way = -out_way * slope;
	float amount = own.r * feather * smoothstep(1.0, 0.75, abs(UV.x));
	amount *= smoothstep(0.0, 0.03, own.a);
	COLOR = vec4(0.0, clamp(way * 0.5 + 0.5, vec2(0.0), vec2(1.0)), clamp(amount * 2.2, 0.0, 1.0));
}
