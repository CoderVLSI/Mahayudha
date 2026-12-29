shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// Streaks winding round a tube: whirlwind, pillar of light, rising water. UV.y 0 at the foot, 1 at the top.
#include "fx_common.gdshaderinc"

uniform vec4 hot : source_color = vec4(1.0);
uniform vec4 body : source_color = vec4(0.6, 0.9, 0.86, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.3;
uniform float gain = 1.0;
uniform float twist = 1.6;
uniform float rise = 0.9;
uniform float whirl = 1.2;
uniform float bands = 5.0;
uniform float sway = 0.12;
uniform float solid : hint_range(0.0, 1.0) = 0.0;  // 1 fills the gaps between the streaks
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	VERTEX.x += sin(UV.y * 5.0 - TIME * 4.0) * sway * UV.y;
	VERTEX.z += cos(UV.y * 4.0 - TIME * 5.0) * sway * UV.y;
}

void fragment() {
	float u = UV.x * bands + UV.y * twist * bands * 0.35 + TIME * whirl;
	float strand = pow(sin(u * 6.28318) * 0.5 + 0.5, 3.0);
	// Whole numbers across, so the noise meets itself at the seam.
	float n = noise(vec2(abs(fract(UV.x + TIME * whirl * 0.2) - 0.5) * 14.0, UV.y * 7.0 - TIME * rise * 5.0));
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float soft = smoothstep(0.0, 0.45, face);
	float ends = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.62, UV.y);
	float v = mix(strand * (0.35 + n), 0.55 + 0.45 * n, solid) * soft * ends * fade;
	ALBEDO = mix(body.rgb, hot.rgb, clamp(strand * n * 1.6, 0.0, 1.0)) * v * gain;
	ALPHA = clamp(v * density, 0.0, 1.0);
}
