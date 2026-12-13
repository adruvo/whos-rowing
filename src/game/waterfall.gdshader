shader_type spatial;
render_mode cull_disabled, specular_disabled;
// The falling sheet of a waterfall: thick strands of white and water color that race
// down. UV.x runs across the river, UV.y from the lip (0) to the pool (1).

uniform vec3 deep_color : source_color = vec3(0.07, 0.55, 0.72);
uniform vec3 shallow_color : source_color = vec3(0.30, 0.83, 0.82);
uniform float motion = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float t = TIME * motion;
	float strand = noise(vec2(UV.x * 26.0, UV.y * 1.6 - t * 2.6));
	float thin = noise(vec2(UV.x * 60.0, UV.y * 3.0 - t * 4.2));
	vec3 color = mix(deep_color, shallow_color, smoothstep(0.25, 0.6, strand)) * 0.8;
	float white = smoothstep(0.55, 0.6, strand * 0.7 + thin * 0.3 + UV.y * 0.22);
	float lip = 1.0 - smoothstep(0.03, 0.08, UV.y + thin * 0.04);
	ALBEDO = mix(color, vec3(1.0), clamp(white + lip, 0.0, 1.0));
	ROUGHNESS = 0.6;
}
