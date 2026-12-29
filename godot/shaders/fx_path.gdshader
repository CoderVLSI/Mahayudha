shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// Chevrons running along the ground towards the target. UV.y 0 at the hero, 1 at the target.
uniform vec4 body : source_color = vec4(1.0, 0.7, 0.2, 1.0);
uniform float metres = 20.0;
uniform float strength = 1.0;

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float run = fract((UV.y * metres + x * 0.55) / 1.6 - TIME * 1.8);
	float mark = smoothstep(0.0, 0.10, run) * smoothstep(0.42, 0.30, run);
	float edge = smoothstep(0.82, 0.94, x) * 0.55;
	float v = (mark * (1.0 - x * 0.4) * 0.7 + edge) * smoothstep(1.0, 0.96, x) * smoothstep(0.0, 0.08, UV.y) * strength;
	ALBEDO = body.rgb * v;
	ALPHA = v * 0.35;
}
