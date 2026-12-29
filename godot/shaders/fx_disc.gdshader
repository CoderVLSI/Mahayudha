shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, unshaded, skip_vertex_transform, shadows_disabled, fog_disabled;
// One round picture, flat on the ground or facing the camera.
#include "fx_common.gdshaderinc"

uniform int kind = 0;  // 0 ring 1 chakra 2 lotus 3 sun 4 ripples 5 cracks 6 spiral 7 glow 8 star flare 9 leafy mandala
uniform bool facing = false;
uniform vec4 hot : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.3;
uniform float gain = 1.3;
uniform float spin = 0.0;
uniform float age : hint_range(0.0, 1.0) = 0.5;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	mat4 m = MODELVIEW_MATRIX;
	if (facing) {
		float s = length(MODEL_MATRIX[0].xyz);
		m = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	}
	VERTEX = (m * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float ring(float r, float at, float w) {
	return smoothstep(w, 0.0, abs(r - at));
}

float petals(float r, float a, float n, float from, float to) {
	float k = abs(fract(a / 6.28318 * n) - 0.5) * 2.0;          // 0 at a petal's middle line
	float len = mix(to, from, pow(k, 1.6));
	float inside = smoothstep(len, len - 0.05, r) * smoothstep(from * 0.6, from, r);
	float rim = smoothstep(0.07, 0.0, abs(r - len)) * step(from * 0.8, r);
	return inside * (0.25 + 0.35 * (1.0 - k)) + rim * 0.9;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) + TIME * spin;
	float v = 0.0;   // strength
	float h = 0.0;   // how hot
	float d = density;
	if (kind == 0) {
		float n = noise(vec2(a * 3.0, r * 6.0 - age * 6.0));
		v = (0.45 * pow(smoothstep(0.55, 0.93, r), 2.0) + 0.75 * smoothstep(0.86, 0.94, r)) * smoothstep(1.0, 0.94, r) * (0.6 + 0.6 * n);
		h = smoothstep(0.86, 0.95, r) * 0.8;
	} else if (kind == 1) {
		float k = fract(a / 6.28318 * 12.0);
		float tooth = 0.80 + 0.17 * k;
		float blade = smoothstep(tooth, tooth - 0.02, r) * smoothstep(0.66, 0.70, r);
		float spoke = smoothstep(0.10, 0.02, abs(fract(a / 6.28318 * 8.0) - 0.5) * r * 1.6) * step(0.2, r) * step(r, 0.68);
		v = blade + spoke * 0.7 + ring(r, 0.62, 0.05) + ring(r, 0.2, 0.06) + smoothstep(0.16, 0.0, r);
		h = ring(r, tooth, 0.07) + smoothstep(0.3, 0.0, r);
		v += 0.16 * smoothstep(0.7, 0.0, r);
	} else if (kind == 2) {
		v = petals(r, a, 12.0, 0.45, 0.97) * 0.8 + petals(r, a + 0.26, 8.0, 0.26, 0.66) + smoothstep(0.24, 0.05, r) * 0.9;
		h = smoothstep(0.55, 0.05, r) + 0.4 * ring(r, 0.45, 0.04);
	} else if (kind == 3) {
		float ray = noise(vec2(a * 4.0, 1.0)) * 0.6 + 0.4 * pow(abs(cos(a * 8.0)), 6.0);
		float corona = smoothstep(1.0, 0.36, r / (0.45 + 0.55 * ray)) * smoothstep(1.0, 0.7, r);
		float disc = smoothstep(0.40, 0.37, r);
		v = max(disc * (0.8 + 0.25 * fbm(p * 5.0 + TIME * 0.6)), corona * 0.75);
		h = disc * (0.15 + 0.9 * fbm(p * 7.0 - TIME * 0.8)) + smoothstep(0.6, 0.38, r) * 0.35 * (1.0 - disc);
		d = mix(density, 0.95, disc);
	} else if (kind == 4) {
		float w = sin((r - age * 0.9) * 40.0) * 0.5 + 0.5;
		float n = noise(vec2(a * 2.0, r * 8.0 - age * 5.0));
		v = pow(w, 3.0) * smoothstep(1.0, 0.75, r) * (0.5 + 0.7 * n) + 0.25 * smoothstep(0.95, 0.3, r);
		h = pow(w, 6.0) * n;
	} else if (kind == 5) {
		float bend = (noise(vec2(r * 7.0, floor(a / 6.28318 * 9.0))) - 0.5) * 0.5;
		float k = abs(fract((a + bend) / 6.28318 * 9.0) - 0.5);
		float crack = smoothstep(0.10 * (1.0 - r * 0.8), 0.0, k * r) * smoothstep(0.98, 0.55, r + 0.35 * hash21(vec2(floor((a + bend) / 6.28318 * 9.0), 3.0)));
		float n = fbm(p * 6.0);
		float scorch = smoothstep(0.95, 0.1, r + n * 0.4);
		v = crack * 1.3 * (1.0 - age * 0.6);
		h = crack * (1.0 - age);
		ALBEDO = mix(body.rgb, hot.rgb, h) * v * gain * fade;
		ALPHA = clamp(scorch * density * fade + v * fade * 0.6, 0.0, 0.92);
	} else if (kind == 6) {
		float s = sin(a * 2.0 + log(max(r, 0.02)) * 7.0 - TIME * 5.0) * 0.5 + 0.5;
		v = smoothstep(0.35, 0.75, s) * smoothstep(1.0, 0.7, r) * smoothstep(0.0, 0.12, r);
		h = smoothstep(0.75, 1.0, s);
	} else if (kind == 7) {
		v = pow(max(0.0, 1.0 - r), 2.0);
		h = pow(max(0.0, 1.0 - r), 3.0);
	} else if (kind == 8) {
		vec2 q = abs(vec2(p.x * cos(TIME * spin) - p.y * sin(TIME * spin), p.x * sin(TIME * spin) + p.y * cos(TIME * spin)));
		float cross_ = 0.012 / (q.x + 0.012) * smoothstep(1.0, 0.1, q.y) + 0.012 / (q.y + 0.012) * smoothstep(1.0, 0.1, q.x);
		v = cross_ * smoothstep(1.0, 0.6, r) + pow(max(0.0, 1.0 - r), 4.0);
		h = clamp(v, 0.0, 1.0);
	} else {
		v = ring(r, 0.95, 0.03) + ring(r, 0.88, 0.015) + petals(r, a, 24.0, 0.74, 0.88) * 0.7 + ring(r, 0.72, 0.02)
			+ petals(r, -a, 8.0, 0.3, 0.70) * 0.7 + ring(r, 0.28, 0.025) + 0.08 * smoothstep(1.0, 0.9, r);
		h = ring(r, 0.72, 0.05) + smoothstep(0.4, 0.1, r);
	}
	if (kind != 5) {
		v *= fade * smoothstep(1.0, 0.985, r);
		ALBEDO = mix(body.rgb, hot.rgb, clamp(h, 0.0, 1.0)) * v * gain;
		ALPHA = clamp(v * d, 0.0, 1.0);
	}
}
