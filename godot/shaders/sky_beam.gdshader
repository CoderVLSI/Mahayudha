shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 color_inner : source_color = vec4(1.0, 0.88, 0.42, 1.0);
uniform vec4 color_outer : source_color = vec4(0.92, 0.42, 0.05, 1.0);
uniform float intensity : hint_range(0.0, 3.5) = 1.45;
uniform float streak_speed : hint_range(0.5, 12.0) = 4.0;
uniform float flicker_amount : hint_range(0.0, 1.0) = 0.35;
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float beam_width_scale : hint_range(0.2, 2.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	float pulse = 1.0 + sin(TIME * 22.0 + UV.y * 8.0) * 0.04 * flicker_amount;
	float width_env = mix(0.25, 1.0, smoothstep(0.0, 0.12, progress)) * (1.0 - smoothstep(0.75, 1.0, progress) * 0.7);
	VERTEX.xz *= beam_width_scale * width_env * pulse;
}

void fragment() {
	float t = TIME * streak_speed;
	float v = UV.y;
	float u = UV.x;

	float fade_in = smoothstep(0.0, 0.08, progress);
	float fade_out = 1.0 - smoothstep(0.72, 1.0, progress);
	float env = fade_in * fade_out;

	// White-hot core aligned along center of cylinder silhouette
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(ndv, 2.8);
	float corona = pow(ndv, 0.85);

	// Vertical energy streaks rushing skyward/downward
	float s1 = noise(vec2(u * 14.0, v * 5.0 + t * 1.4));
	float s2 = noise(vec2(u * 26.0 + 3.1, v * 9.0 + t * 2.3));
	float streaks = smoothstep(0.32, 0.88, s1 * 0.65 + s2 * 0.45);

	// Rapid divine plasma flicker
	float flicker = 1.0 + (sin(TIME * 28.0 + v * 12.0) * 0.5 + cos(TIME * 17.0 - v * 7.0) * 0.5) * flicker_amount;

	// Base flash flare and high-altitude soft taper
	float base_flare = exp(-v * 6.0) * 0.9;
	float top_fade = 1.0 - smoothstep(0.84, 1.0, v);
	float bottom_fade = smoothstep(0.0, 0.03, v);
	float v_env = top_fade * bottom_fade;

	float outer_energy = (corona * (0.45 + streaks * 0.75) + base_flare * 0.55 * corona) * v_env;
	float inner_energy = (core * (0.85 + streaks * 0.4) + base_flare * 0.45 * core) * v_env;

	vec3 col = color_outer.rgb * outer_energy + color_inner.rgb * inner_energy;
	float alpha = clamp((outer_energy * 0.72 + inner_energy * 0.85) * env, 0.0, 0.92);

	ALBEDO = clamp(col * intensity * flicker * env, vec3(0.0), vec3(1.30));
	ALPHA = alpha;
}
