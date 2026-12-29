shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, unshaded, skip_vertex_transform, shadows_disabled, fog_disabled;
// Tongues of fire (or smoke, or spray) on an upright card that turns about its own up axis.
#include "fx_common.gdshaderinc"

uniform vec4 hot : source_color = vec4(1.0, 0.86, 0.45, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.36, 0.05, 1.0);
uniform vec4 smoke : source_color = vec4(0.10, 0.07, 0.06, 1.0);
uniform float smoky : hint_range(0.0, 1.0) = 0.25;
uniform float density : hint_range(0.0, 1.0) = 0.6;
uniform float gain = 1.35;
uniform float speed = 1.6;
uniform float seed = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 side = cross(up, CAMERA_POSITION_WORLD - o);
	side *= length(MODEL_MATRIX[0].xyz) / max(length(side), 0.001);
	VERTEX = (VIEW_MATRIX * vec4(o + side * VERTEX.x + up * VERTEX.y, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float up = 1.0 - UV.y;
	float x = UV.x * 2.0 - 1.0;
	float t = TIME * speed + seed;
	x += (noise(vec2(up * 3.0 - t * 1.5, seed)) - 0.5) * 0.7 * up;
	float n = fbm(vec2(x * 1.7 + seed, up * 2.2 - t * 1.7));
	float width = mix(0.95, 0.25, pow(up, 0.8)) * sqrt(smoothstep(-0.02, 0.24, up));
	float shape = 1.0 - abs(x) / max(width, 0.02) * (0.85 + 0.3 * n);
	float heat = shape * 0.9 + n * 1.1 - 0.35 - up * 0.75;
	float a = smoothstep(0.05, 0.40, heat + 0.12) * smoothstep(1.0, 0.75, up) * smoothstep(0.0, 0.1, shape);
	vec3 c = mix(body.rgb * 0.55, body.rgb, smoothstep(0.1, 0.4, heat));
	c = mix(c, hot.rgb, smoothstep(0.45, 0.95, heat));
	float s = smoky * smoothstep(0.45, 0.9, up) * smoothstep(0.5, 0.2, heat);
	c = mix(c, smoke.rgb, s);
	a *= fade;
	ALBEDO = c * a * mix(gain, 1.0, s);
	ALPHA = clamp(a * mix(density, 0.8, s), 0.0, 1.0);
}
