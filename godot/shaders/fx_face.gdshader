shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, unshaded, skip_vertex_transform, shadows_disabled, fog_disabled;
// A crowned head of fire, always facing the viewer (Brahmashirsha).
#include "fx_common.gdshaderinc"

uniform vec4 hot : source_color = vec4(1.0, 0.85, 0.45, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.24, 0.05, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float gain = 1.35;
uniform float seed = 0.0;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX = (VIEW_MATRIX * vec4(o, 1.0)).xyz + VERTEX * s;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float t = TIME * 1.7 + seed;
	float n = fbm(vec2(p.x * 2.4 + seed, p.y * 2.0 - t * 1.8));
	vec2 q = p + vec2((n - 0.5) * 0.08, 0.0);
	q.x = abs(q.x);
	// Face narrowing to the chin.
	float jaw = mix(0.26, 0.42, smoothstep(-0.62, -0.05, q.y));
	float face = smoothstep(0.05, -0.02, length(vec2(q.x / jaw * 0.40, (q.y + 0.14) * 0.86)) - 0.42);
	// Tall fluted crown with a jewel.
	float tier = 0.40 - 0.33 * pow(smoothstep(0.16, 0.90, q.y), 0.75) + 0.05 * smoothstep(0.30, 0.18, q.y);
	float crown = step(0.18, q.y) * smoothstep(tier, tier - 0.03, q.x) * smoothstep(0.92, 0.84, q.y);
	float eye = smoothstep(0.050, 0.010, abs(q.y - 0.02 - (q.x - 0.17) * 0.35) + max(0.0, abs(q.x - 0.17) - 0.07));
	float tilak = smoothstep(0.030, 0.005, q.x) * step(0.06, q.y) * step(q.y, 0.19);
	// A dark ember head: burning at the rim, no painted features.
	float solid = clamp(face + crown, 0.0, 1.0);
	float dist = length(vec2(q.x / jaw * 0.40, (q.y + 0.14) * 0.86)) / 0.42;
	float rim = mix(smoothstep(0.55, 1.0, dist), smoothstep(0.35, 1.0, q.x / max(tier, 0.02)), crown);
	float veins = smoothstep(0.10, 0.0, abs(n - 0.52));
	vec3 c = body.rgb * (0.10 + 0.35 * n) + body.rgb * veins * 0.5;
	c = mix(c, mix(body.rgb, hot.rgb, 0.65), rim * (0.55 + 0.6 * n));
	c += mix(body.rgb, hot.rgb, 0.5) * smoothstep(0.16, 0.0, length((q - vec2(0.17, 0.03)) * vec2(0.8, 1.6))) * 0.7;
	c = mix(c, vec3(1.0, 0.98, 0.85) * 1.6, max(eye, tilak) * face);
	c += hot.rgb * smoothstep(0.08, 0.02, length(q - vec2(0.0, 0.34))) * crown;
	// The outline burns away.
	solid *= smoothstep(-0.02, 0.30, 0.55 - length(p * vec2(1.0, 0.55)) + n * 0.55);
	// Fire streaming up around it.
	float halo = smoothstep(1.0, 0.25, length(p * vec2(1.25, 0.95) - vec2(0.0, 0.08)) + (n - 0.5) * 1.1) * (1.0 - solid);
	float a = clamp(solid + halo * 0.8, 0.0, 1.0) * fade;
	c = mix(mix(body.rgb, hot.rgb, smoothstep(0.5, 0.9, n)), c, solid);
	ALBEDO = c * a * gain;
	ALPHA = a * mix(0.45, 0.80, solid);
}
