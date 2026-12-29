shader_type spatial;
render_mode blend_premul_alpha, depth_draw_opaque, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// A breaking wave. UV.x across, UV.y from its back (0) over the crest to the curling lip (1).
#include "fx_common.gdshaderinc"

uniform vec4 deep : source_color = vec4(0.02, 0.20, 0.42, 1.0);
uniform vec4 clear : source_color = vec4(0.10, 0.62, 0.85, 1.0);
uniform vec4 foam : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	VERTEX.y *= 0.94 + 0.08 * sin(UV.x * 9.0 + TIME * 7.0);
	VERTEX.z += 0.10 * sin(UV.x * 13.0 - TIME * 6.0) * UV.y;
}

void fragment() {
	float run = noise(vec2(UV.x * 16.0, UV.y * 5.0 - TIME * 3.4));
	float fine = noise(vec2(UV.x * 34.0, UV.y * 12.0 - TIME * 5.0));
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float crest = smoothstep(0.80, 1.05, UV.y + run * 0.24);
	float streak = smoothstep(0.66, 0.86, run * 0.7 + fine * 0.4) * smoothstep(0.2, 0.8, UV.y);
	vec3 c = mix(deep.rgb, clear.rgb, smoothstep(0.1, 0.85, UV.y + 0.15 * fine));
	c += clear.rgb * pow(1.0 - face, 3.0) * 0.25;
	float white = clamp(crest + streak * 0.7, 0.0, 1.0);
	c = mix(c, foam.rgb, white);
	float sides = smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x);
	float a = mix(0.80, 0.96, white) * sides * smoothstep(0.0, 0.12, UV.y) * fade;
	a *= smoothstep(1.02, 0.96, UV.y + fine * 0.16);
	ALBEDO = c * a;
	ALPHA = a;
}
