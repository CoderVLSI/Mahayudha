shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, unshaded, skip_vertex_transform, shadows_disabled, fog_disabled;
// A line that always turns its flat side to the camera: trails, lightning, coils, slashes.
// VERTEX = centre line, NORMAL = its direction, UV.x = along (0 = head), UV.y = across, UV2.x = half width.
#include "fx_common.gdshaderinc"

uniform vec4 hot : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.35;
uniform float gain = 1.3;
uniform float rag : hint_range(0.0, 1.0) = 0.5;   // how much the noise eats the edge
uniform float core : hint_range(0.0, 1.0) = 0.35;  // width of the hot middle
uniform float flow = 4.0;
uniform float grain = 6.0;
uniform float wiggle = 0.0;
uniform float reach : hint_range(0.0, 1.0) = 1.0;  // how far along it has been drawn
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 t = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 side = cross(t, CAMERA_POSITION_WORLD - w);
	side /= max(length(side), 0.001);
	w += side * (UV2.x * (UV.y * 2.0 - 1.0) + wiggle * UV.x * sin(UV.x * 11.0 - TIME * 14.0));
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float n = noise(vec2(UV.x * grain - TIME * flow, UV.y * 3.0));
	float edge = 1.0 - rag * n;
	float shape = smoothstep(edge, edge * 0.35, across);
	float mid = smoothstep(core, 0.0, across);
	float ends = smoothstep(reach, reach - 0.06, UV.x);
	float a = shape * ends * fade * (0.6 + 0.4 * n);
	vec3 c = mix(body.rgb, hot.rgb, mid);
	ALBEDO = c * a * gain;
	ALPHA = clamp(a * density, 0.0, 1.0);
}
