shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 color_core : source_color = vec4(0.32, 0.92, 0.48, 1.0);
uniform vec4 color_band : source_color = vec4(0.03, 0.68, 0.26, 1.0);
uniform vec4 color_edge : source_color = vec4(0.01, 0.26, 0.12, 1.0);
uniform float speed : hint_range(0.1, 8.0) = 2.4;
uniform float twist : hint_range(1.0, 16.0) = 6.0;
uniform float band_count : hint_range(1.0, 8.0) = 3.0;
uniform float intensity : hint_range(0.0, 3.0) = 1.20;
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float vertex_wobble : hint_range(0.0, 0.5) = 0.12;

const float TAU_VAL = 6.28318530718;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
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
	float t = TIME * speed;
	float h = UV.y;
	float wave = sin(h * twist * 1.4 - t * 2.1 + UV.x * TAU_VAL) * vertex_wobble;
	float taper = sin(clamp(h, 0.0, 1.0) * 3.14159265);
	VERTEX += NORMAL * wave * taper;
}

void fragment() {
	float t = TIME * speed;
	float v = UV.y;
	float u = UV.x;

	// Progress envelope
	float fade_in = smoothstep(0.0, 0.16, progress);
	float fade_out = 1.0 - smoothstep(0.70, 1.0, progress);
	float env = fade_in * fade_out;

	// Primary scrolling helical serpent/energy bands
	float helix_phase = (u * band_count + v * twist * 0.35 - t * 0.55) * TAU_VAL;
	float primary_band = pow(max(0.0, sin(helix_phase) * 0.5 + 0.5), 2.4);

	// Secondary counter-twisting energy ribbon
	float helix_phase2 = (u * (band_count + 1.0) - v * twist * 0.22 - t * 0.85) * TAU_VAL;
	float secondary_band = pow(max(0.0, sin(helix_phase2) * 0.5 + 0.5), 4.0) * 0.65;

	// Serpent scale / crystalline shimmer along the ribbon
	float scale_u = u * band_count * 10.0 - t * 2.2;
	float scale_v = v * 16.0 - t * 3.0;
	float scales = value_noise(vec2(scale_u, scale_v));
	float wisp = value_noise(vec2(u * 8.0 + t * 0.6, v * 6.0 - t * 2.0));

	// Fresnel edge glow gives tubular volumetric depth
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(1.0 - ndv, 2.2);

	// Soft top & bottom fade
	float vertical_fade = smoothstep(0.0, 0.18, v) * (1.0 - smoothstep(0.78, 1.0, v));

	float band_mix = clamp((primary_band + secondary_band * 0.8) * (0.68 + 0.45 * scales) + wisp * 0.18, 0.0, 1.15);
	float energy = (band_mix + fresnel * 0.42) * vertical_fade;

	vec3 col = mix(color_edge.rgb, color_band.rgb, smoothstep(0.15, 0.65, band_mix));
	col = mix(col, color_core.rgb, smoothstep(0.72, 1.25, band_mix + fresnel * 0.25));

	ALBEDO = clamp(col * energy * intensity * env, vec3(0.0), vec3(1.05));
	ALPHA = clamp(energy * env * 0.88, 0.0, 0.88);
}
