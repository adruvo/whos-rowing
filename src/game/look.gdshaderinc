// Shared by the shaders of the world. The globals are set once per frame by WorldView and
// once per leg by RiverAir (project.godot, [shader_globals]).

global uniform float flow_time;
global uniform vec4 rim_tint : source_color;
// The camera (w: 1 when there is a boat to see) and the crew with the room around it (Veil).
global uniform vec4 eye_place;
global uniform vec4 seen_place;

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

// True for a pixel of scenery that has to go: it is right in front of the camera or between it
// and the crew. The edge is a fine grain instead of a cut. Width 1 is for what comes and goes; a
// wall that is always there opens less.
bool veiled(vec3 at, vec2 pixel, float width) {
	vec3 line = seen_place.xyz - eye_place.xyz;
	vec3 off = at - eye_place.xyz;
	float part = dot(off, line) / max(dot(line, line), 0.01);
	float wide = mix(1.2, seen_place.w, clamp(part, 0.0, 1.0)) * width;
	float beside = length(off - line * clamp(part, 0.0, 1.0));
	float kept = max(smoothstep(wide * 0.72, wide * 1.15, beside), smoothstep(0.80, 0.94, part));
	// The camera looks down: what lies no higher than the gunwale (a dock, a log) hides nobody.
	kept = max(kept, 1.0 - smoothstep(-0.55, 0.0, at.y - seen_place.y));
	kept = min(kept, smoothstep(1.8 * width, 4.8 * width, length(off)));
	float grain = fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
	return eye_place.w > 0.5 && kept < 0.999 && kept <= grain;
}

// For a vertex of something small: false when no pixel of it can be veiled, which is nearly always.
bool may_be_veiled(vec3 at) {
	vec3 line = seen_place.xyz - eye_place.xyz;
	vec3 off = at - eye_place.xyz;
	float part = clamp(dot(off, line) / max(dot(line, line), 0.01), 0.0, 1.0);
	return length(off - line * part) < seen_place.w * 1.15 + 3.0 || length(off) < 9.0;
}
