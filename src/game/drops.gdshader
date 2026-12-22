shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Flying drops. Each one is set once and flies on its own (SprayField): the first column of
// its transform is the speed at the start, the second birth, life and size, the third the
// height of the water and a seed.

#include "res://src/game/look.gdshaderinc"

const float PULL = 13.0;

varying float fade;

void vertex() {
	vec3 speed = MODEL_MATRIX[0].xyz;
	vec3 born = MODEL_MATRIX[1].xyz;
	vec3 more = MODEL_MATRIX[2].xyz;
	float age = flow_time - born.x;
	vec3 at = MODEL_MATRIX[3].xyz + speed * age - vec3(0.0, 0.5 * PULL * age * age, 0.0);
	vec3 now = speed - vec3(0.0, PULL * age, 0.0);
	float alive = step(0.0, age) * step(age, born.y) * step(more.x - 0.05, at.y);
	fade = 1.0 - smoothstep(born.y * 0.6, born.y, age);
	// Drops stretch along their flight, small ones and slow ones stay round.
	vec3 eye_at = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	vec3 eye_way = (VIEW_MATRIX * vec4(now, 0.0)).xyz;
	vec2 along = length(eye_way.xy) > 0.001 ? normalize(eye_way.xy) : vec2(0.0, 1.0);
	float stretch = 1.0 + min(length(eye_way.xy) * 0.16, 1.3);
	vec2 corner = along * VERTEX.y * stretch + vec2(along.y, -along.x) * VERTEX.x;
	eye_at.xy += corner * born.z * alive * (0.55 + 0.45 * fade);
	POSITION = PROJECTION_MATRIX * vec4(eye_at, 1.0);
	VERTEX = eye_at;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float away = length(p);
	float body = 1.0 - smoothstep(0.72, 1.0, away);
	// Bright rim, clear belly and a spark: water, not cotton.
	float brim = smoothstep(0.35, 0.95, away);
	float spark = 1.0 - smoothstep(0.1, 0.34, length(p - vec2(-0.28, -0.36)));
	ALBEDO = mix(vec3(0.62, 0.84, 0.93), vec3(1.0), clamp(brim + spark, 0.0, 1.0)) * 1.1;
	ALPHA = body * (0.62 + 0.38 * max(brim, spark)) * fade;
}
