shader_type spatial;
render_mode blend_premul_alpha, depth_draw_opaque, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// Divine weapons and beasts: a ghost of light (solid 0) or glowing metal (solid 1).
#include "fx_common.gdshaderinc"

uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.7, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.6, 0.15, 1.0);
uniform float solid : hint_range(0.0, 1.0) = 0.3;
uniform float gain = 1.2;
uniform int motion = 0;    // 1 swims like a serpent along z, 2 beats its wings
uniform float beat = 9.0;
uniform float amount = 0.35;
uniform bool scales = false;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	if (motion == 1) {
		float k = smoothstep(0.0, 1.2, VERTEX.z);
		VERTEX.x += sin(VERTEX.z * 2.6 - TIME * beat) * amount * k;
		VERTEX.y += cos(VERTEX.z * 1.7 - TIME * beat * 0.7) * amount * 0.35 * k;
	} else if (motion == 2) {
		float w = abs(VERTEX.x);
		VERTEX.y += w * amount * sin(TIME * beat - w * 0.7);
	}
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float face = abs(dot(n, normalize(VIEW)));
	float rim = pow(1.0 - face, 1.6);
	float top = n.y * 0.5 + 0.5;
	float pattern = 0.0;
	if (scales) {
		vec2 q = vec2(UV.x * 10.0, UV.y * 46.0);
		q.x += step(1.0, mod(q.y, 2.0)) * 0.5;
		vec2 f = fract(q) - 0.5;
		pattern = smoothstep(0.30, 0.50, length(f)) * 0.5;
	}
	vec3 metal = body.rgb * (0.35 + 0.75 * top) * (1.0 - pattern) + hot.rgb * (rim * 0.7 + pow(top, 6.0) * 0.5);
	vec3 ghost = mix(body.rgb, hot.rgb, rim) * (0.28 + 0.95 * rim + pattern * 0.3);
	ALBEDO = mix(ghost, metal, solid) * gain * fade;
	ALPHA = mix(0.18 + 0.25 * rim, 1.0, solid) * fade;
}
