shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 color_core : source_color = vec4(1.0, 0.78, 0.24, 1.0);
uniform vec4 color_mid : source_color = vec4(0.92, 0.28, 0.03, 1.0);
uniform vec4 color_smoke : source_color = vec4(0.11, 0.09, 0.08, 1.0);
uniform float fire_ratio : hint_range(0.0, 1.0) = 0.72;
uniform float speed : hint_range(0.1, 6.0) = 1.5;
uniform float intensity : hint_range(0.0, 3.0) = 1.35;
uniform float progress : hint_range(0.0, 1.0) = 0.5;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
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

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += noise(p) * amp;
		p = p * 2.03 + vec2(1.7, 9.2);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	float t = TIME * speed;
	vec2 uv = vec2(UV.x, 1.0 - UV.y);  // a quad's UV starts at its top; fire starts at the foot
	float centered_x = (uv.x - 0.5) * 2.0;

	float fade_in = smoothstep(0.0, 0.14, progress);
	float fade_out = 1.0 - smoothstep(0.68, 1.0, progress);
	float env = fade_in * fade_out;

	// Tapered billowing column shape (wider near base/mid, soft at top)
	float width_profile = mix(0.95, 0.35, uv.y) + sin(uv.y * 5.0 - t * 1.4) * 0.1;
	float dist_x = abs(centered_x) / max(width_profile, 0.18);

	float billow = fbm(vec2(uv.x * 3.4, uv.y * 3.8 - t * 0.95));
	float detail = fbm(vec2(uv.x * 6.8 + billow * 0.7, uv.y * 7.2 - t * 1.65));
	float n = billow * 0.65 + detail * 0.35;

	// Soft vertical & radial silhouette
	float body_mask = smoothstep(1.05, 0.25, dist_x + (1.0 - n) * 0.55);
	float v_mask = smoothstep(0.0, 0.12, uv.y) * (1.0 - smoothstep(0.68, 1.0, uv.y));
	float density = body_mask * v_mask;

	// Heat decreases as plume rises so base burns hot & top billows into dark smoke
	float heat = clamp((1.0 - uv.y * 0.95) * n * 1.65 * fire_ratio, 0.0, 1.0);
	float core_mask = smoothstep(0.58, 0.92, heat);
	float mid_mask = smoothstep(0.22, 0.62, heat);

	vec3 col = mix(color_smoke.rgb, color_mid.rgb * intensity, mid_mask);
	col = mix(col, color_core.rgb * (intensity * 1.05), core_mask);

	float alpha = clamp(density * (0.78 + n * 0.40) * env, 0.0, 0.95);
	ALBEDO = clamp(col, vec3(0.0), vec3(1.25));
	ALPHA = alpha;
}
