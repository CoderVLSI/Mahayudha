shader_type spatial;
// Skin with wrapped, red-shifted terminator (cheap subsurface look) and dual-lobe sheen.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 flash_color : source_color = vec4(1.0, 0.3, 0.2, 0.0);
uniform vec2 tilak_uv = vec2(-1.0);
uniform vec2 mani_uv = vec2(-1.0); // glowing brow gem (Ashwatthama)
uniform float tilak_size = 0.024;
varying vec3 skin_albedo;

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb * tint.rgb;
	if (tilak_uv.x > 0.0) {
		vec2 d = (UV - tilak_uv) / tilak_size; // x: down the face, y: across
		float u_shape = smoothstep(0.16, 0.10, abs(length(vec2(max(d.x - 0.35, 0.0), d.y)) - 0.34)) * step(-1.0, d.x) * step(d.x, 0.75);
		float mid = smoothstep(0.12, 0.07, abs(d.y)) * step(-0.85, d.x) * step(d.x, 0.35);
		a = mix(a, vec3(0.86, 0.80, 0.70), u_shape * 0.9);
		a = mix(a, vec3(0.62, 0.05, 0.03), mid * 0.95);
	}
	vec3 glow = vec3(0.0);
	if (mani_uv.x > 0.0) {
		vec2 g = (UV - mani_uv) / 0.030;
		float r = length(g);
		float ang = atan(g.y, g.x);
		float vein = smoothstep(0.90, 1.0, abs(sin(ang * 4.0 + sin(r * 5.0) * 1.1))) * smoothstep(1.7, 0.5, r);
		float halo = exp(-r * r * 2.2);
		glow = vec3(1.0, 0.16, 0.06) * (halo * 0.75 + vein * 0.55);
	}
	ALBEDO = mix(a, flash_color.rgb, flash_color.a);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = 0.50;
	SPECULAR = 0.42;
	RIM = 0.10;
	RIM_TINT = 0.55;
	EMISSION = flash_color.rgb * flash_color.a * 0.6 + glow;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 wrap = vec3(0.26, 0.12, 0.07);
	vec3 diff = clamp((vec3(ndl) + wrap) / (1.0 + wrap), 0.0, 1.0);
	float sh = ATTENUATION;
	DIFFUSE_LIGHT += diff * mix(vec3(sh), vec3(1.0, sh, sh), 0.05 * step(0.02, sh)) * LIGHT_COLOR / PI;
	vec3 h = normalize(VIEW + LIGHT);
	float ndh = max(dot(NORMAL, h), 0.0);
	float s = pow(ndh, 28.0) * 0.09 + pow(ndh, 90.0) * 0.07;
	SPECULAR_LIGHT += s * max(ndl, 0.0) * sh * LIGHT_COLOR * SPECULAR_AMOUNT;
}
