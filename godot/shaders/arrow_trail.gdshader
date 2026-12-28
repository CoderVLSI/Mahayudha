shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 color_head : source_color = vec4(1.0, 0.88, 0.46, 1.0);
uniform vec4 color_tail : source_color = vec4(0.92, 0.36, 0.04, 1.0);
uniform float intensity : hint_range(0.0, 3.0) = 1.15;
uniform float flow_speed : hint_range(0.5, 12.0) = 5.0;
uniform float tail_fade : hint_range(0.5, 4.0) = 1.6;
uniform float alpha_override : hint_range(0.0, 1.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.7);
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

void fragment() {
	// UV.x = 0 at arrow tail, 1 at arrow tip
	float along = UV.x;
	float across = abs(UV.y - 0.5) * 2.0;

	float t = TIME * flow_speed;
	float streak = noise(vec2(along * 8.0 - t, UV.y * 4.5));
	float fine = noise(vec2(along * 18.0 - t * 1.6, UV.y * 9.0));

	// Ribbon narrows gently toward the tail
	float width_limit = mix(0.28, 0.95, pow(along, 0.55));
	float width_mask = smoothstep(width_limit, 0.05, across);
	float core_mask = smoothstep(0.32, 0.0, across);

	float length_fade = pow(clamp(along, 0.0, 1.0), tail_fade);
	float energy = width_mask * length_fade * (0.65 + streak * 0.5 + fine * 0.25);

	vec3 col = mix(color_tail.rgb, color_head.rgb, clamp(along * 0.75 + core_mask * 0.45, 0.0, 1.0));
	float alpha = clamp(energy * alpha_override, 0.0, 0.90);

	ALBEDO = clamp(col * energy * intensity * alpha_override, vec3(0.0), vec3(1.15));
	ALPHA = alpha;
}
