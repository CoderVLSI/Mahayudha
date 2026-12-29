shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 near_color : source_color = vec3(0.16, 0.10, 0.24);
uniform vec3 far_color : source_color = vec3(1.0, 0.52, 0.18);
uniform vec2 heart = vec2(0.0, -88.0);  // where the light stands in the mist
uniform float speed = 1.0;

varying vec2 p;

void vertex() { p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - MODEL_MATRIX[3].xz; }

void fragment() {
	float a = texture(noise, p * 0.0105 + vec2(TIME * 0.0032, TIME * 0.0011) * speed).r;
	float b = texture(noise, p * 0.023 - vec2(TIME * 0.0024, TIME * 0.0043) * speed).r;
	float m = smoothstep(0.42, 1.02, a + b * 0.55);
	float glow = exp(-length(p - heart) / 34.0);
	ALBEDO = mix(near_color, far_color, clamp(glow * 1.25, 0.0, 1.0)) * (0.10 + 0.32 * m + glow * 0.28);
	ALPHA = clamp(m * 1.15 + glow * 0.4, 0.0, 0.92) * smoothstep(150.0, 60.0, length(p));
}
