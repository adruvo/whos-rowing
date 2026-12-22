// Shared by the shaders of the world. The globals are set once per frame by WorldView and
// once per leg by RiverAir (project.godot, [shader_globals]).

global uniform float flow_time;
global uniform vec4 rim_tint : source_color;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

// The Compatibility renderer adds the light up in the colors of the screen, without the soft
// shoulder of the tone curve in Forward+: snow and foam ran out into one flat white. Pale
// colors are held down here, so the light still has room to draw on them.
vec3 calm(vec3 paint) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float top = max(paint.r, max(paint.g, paint.b));
	float held = min(top, 0.42 + max(top - 0.42, 0.0) * 0.36);
	return paint * (held / max(top, 0.001)) * mix(vec3(1.0), vec3(0.93, 0.98, 1.05), smoothstep(0.5, 0.9, top));
#else
	return paint;
#endif
}

// Distance of an opaque point behind a pixel, from the raw depth.
float eye_distance(float raw, vec2 uv, mat4 inv_projection) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 at = inv_projection * vec4(vec3(uv, raw) * 2.0 - 1.0, 1.0);
#else
	vec4 at = inv_projection * vec4(uv * 2.0 - 1.0, raw, 1.0);
#endif
	return -at.z / at.w;
}

// The same waves as WaterShape.wave, which lifts the boat and what floats.
float wave(vec2 p, float rough, float t) {
	float swell = sin(t * 1.7 + p.y * 0.55 + p.x * 0.4) * 0.035;
	float chop = sin(p.y * 1.25 + p.x * 0.45 + 1.3 * sin(p.x * 0.6 + t * 0.6) + t * 2.6);
	chop += 0.6 * sin(p.y * 0.8 - p.x * 0.9 + t * 1.9);
	return swell * (1.0 + rough) + chop * 0.105 * rough;
}
