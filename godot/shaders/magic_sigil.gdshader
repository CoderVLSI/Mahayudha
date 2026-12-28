shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform vec4 color_primary : source_color = vec4(0.04, 0.72, 0.28, 1.0);
uniform vec4 color_secondary : source_color = vec4(0.45, 0.92, 0.44, 1.0);
uniform float intensity : hint_range(0.0, 3.0) = 1.25;
uniform float rotation_speed : hint_range(-4.0, 4.0) = 0.45;
uniform float crack_strength : hint_range(0.0, 2.0) = 0.9;
uniform float ring_count : hint_range(2.0, 6.0) = 4.0;
uniform float time_scale : hint_range(0.0, 4.0) = 1.0;

const float TAU_VAL = 6.28318530718;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float ring_mask(float r, float radius, float thickness) {
	return smoothstep(thickness, thickness * 0.22, abs(r - radius));
}

float polygon_sdf(vec2 p, float sides, float radius) {
	float a = atan(p.x, p.y) + 3.14159265;
	float slice = TAU_VAL / sides;
	float d = cos(floor(0.5 + a / slice) * slice - a) * length(p);
	return d - radius;
}

vec2 rotate2d(vec2 p, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float star_lattice(vec2 p, float radius, float sides, float rot) {
	vec2 p1 = rotate2d(p, rot);
	vec2 p2 = rotate2d(p, rot + TAU_VAL / (sides * 2.0));
	float d1 = abs(polygon_sdf(p1, sides, radius));
	float d2 = abs(polygon_sdf(p2, sides, radius));
	float d = min(d1, d2);
	return smoothstep(0.022, 0.005, d);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float t = TIME * time_scale;

	// Envelope: fast expand & fade-in, sustained bright middle, graceful fade-out
	float fade_in = smoothstep(0.0, 0.14, progress);
	float fade_out = 1.0 - smoothstep(0.72, 1.0, progress);
	float env = fade_in * fade_out;

	float expand = mix(0.28, 1.0, smoothstep(0.0, 0.22, progress));
	vec2 sp = p / max(expand, 0.05);
	float sr = length(sp);
	float ang = atan(sp.y, sp.x);

	// Concentric arcane rings
	float outer_ring = ring_mask(sr, 0.90, 0.032) + ring_mask(sr, 0.84, 0.016) * 0.8;
	float mid_ring = ring_mask(sr, 0.62, 0.026) + ring_mask(sr, 0.56, 0.013) * 0.65;
	float inner_ring = ring_mask(sr, 0.30, 0.024);

	float extra_rings = 0.0;
	float step_r = 0.72 / max(ring_count, 2.0);
	for (int i = 1; i <= 5; i++) {
		if (float(i) <= ring_count) {
			float rr = 0.18 + float(i) * step_r;
			extra_rings += ring_mask(sr, rr, 0.009) * 0.45;
		}
	}

	// Geometric double-star lattice
	float rot_main = t * rotation_speed;
	float star_outer = star_lattice(sp, 0.68, 4.0, rot_main);
	float star_inner = star_lattice(sp, 0.44, 3.0, -rot_main * 1.45);
	float lattice = (star_outer + star_inner * 0.9) * step(sr, 0.92);

	// Rotating arcane glyphs / segmented ticks
	float a_rot_o = ang - rot_main * 1.1;
	float glyph_band_o = smoothstep(0.095, 0.045, abs(sr - 0.74));
	float seg_o = floor((a_rot_o + 3.14159265) / (TAU_VAL / 24.0));
	float frac_o = fract((a_rot_o + 3.14159265) / (TAU_VAL / 24.0));
	float glyph_o = step(0.32, hash11(seg_o + 3.7)) * smoothstep(0.18, 0.32, frac_o) * smoothstep(0.82, 0.68, frac_o);
	float sub_bar = smoothstep(0.028, 0.006, abs(sr - (0.71 + 0.06 * hash11(seg_o * 2.1))));
	float glyphs_outer = glyph_band_o * glyph_o * (0.55 + sub_bar * 0.8);

	float a_rot_i = ang + rot_main * 1.8;
	float glyph_band_i = smoothstep(0.07, 0.03, abs(sr - 0.43));
	float seg_i = floor((a_rot_i + 3.14159265) / (TAU_VAL / 16.0));
	float frac_i = fract((a_rot_i + 3.14159265) / (TAU_VAL / 16.0));
	float glyph_i = step(0.28, hash11(seg_i + 11.3)) * smoothstep(0.22, 0.38, frac_i) * smoothstep(0.78, 0.62, frac_i);
	float glyphs_inner = glyph_band_i * glyph_i;

	// Radial energy cracks bursting outward
	float spoke_freq = 12.0;
	float jag = sin(sr * 34.0 - t * 2.8) * 0.14 + cos(sr * 62.0 + ang * 3.0) * 0.06;
	float crack_wave = abs(sin((ang + jag) * spoke_freq * 0.5));
	float crack_core = smoothstep(0.10, 0.008, crack_wave);
	float crack_fade = smoothstep(0.08, 0.25, sr) * (1.0 - smoothstep(0.45, 0.98, sr));
	float crack_flicker = 0.72 + 0.28 * sin(t * 9.0 + ang * 5.0);
	float cracks = crack_core * crack_fade * crack_strength * crack_flicker;

	// Center radiant core & pulse wave
	float pulse_r = fract(progress * 2.2);
	float pulse_ring = ring_mask(sr, pulse_r * 0.95, 0.05) * (1.0 - pulse_r) * 0.85;
	float core_glow = exp(-sr * sr * 9.0) * (0.9 + 0.25 * sin(t * 6.5));
	float ambient_disc = (1.0 - smoothstep(0.0, 0.96, sr)) * 0.16;

	float pattern = outer_ring + mid_ring + inner_ring + extra_rings + lattice * 0.95 + glyphs_outer + glyphs_inner * 0.8 + cracks + pulse_ring;
	float hot = clamp(inner_ring + core_glow + lattice * 0.65 + pulse_ring * 0.6, 0.0, 1.0);
	float breathe = 0.88 + 0.12 * sin(t * 5.2 + sr * 4.0);
	float edge_clip = 1.0 - smoothstep(0.92, 1.0, r);

	vec3 col = mix(color_primary.rgb, color_secondary.rgb, hot) * (pattern + core_glow * 0.72 + ambient_disc * 0.55);
	float alpha = clamp((pattern * 0.85 + core_glow * 0.65 + ambient_disc * 0.5) * env * edge_clip, 0.0, 0.90);

	ALBEDO = clamp(col * intensity * breathe * env * edge_clip, vec3(0.0), vec3(1.15));
	ALPHA = alpha;
}
