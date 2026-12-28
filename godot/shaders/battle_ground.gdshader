shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Trampled earth and dry grass, blended by large soft patches. Two scales hide the tiling.
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float clearing = 9.0; // bare earth inside this radius
varying vec2 wp;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float patch = noise(wp * 0.075) * 0.62 + noise(wp * 0.23 + 7.0) * 0.38;
	vec2 near_uv = wp * 0.26;
	vec2 far_uv = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wp * 0.071;
	vec3 d = texture(dirt, near_uv).rgb;
	vec3 g = texture(grass, near_uv * 0.9).rgb;
	float open_field = smoothstep(clearing, clearing + 9.0, length(wp) + (patch - 0.5) * 9.0);
	// The grass grows between the stones first: darker dirt gives way earlier.
	float m = smoothstep(0.44, 0.60, patch + (0.32 - dot(d, vec3(0.33))) * 0.35) * open_field;
	vec3 c = mix(d, g, m);
	c *= vec3(0.66, 0.68, 0.72) * (0.55 + 0.9 * dot(texture(dirt, far_uv).rgb, vec3(0.36)));
	c *= 0.86 + 0.28 * noise(wp * 0.031 + 3.0);
	ALBEDO = c;
	NORMAL_MAP = mix(texture(dirt_n, near_uv).rgb, texture(grass_n, near_uv * 0.9).rgb, m);
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = 0.96;
	SPECULAR = 0.2;
}
