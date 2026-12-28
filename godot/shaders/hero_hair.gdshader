shader_type spatial;
// Tintable alpha-tested hair with a stretched anisotropic-style highlight.
render_mode cull_disabled, diffuse_burley;
uniform sampler2D hair_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 root_color : source_color = vec4(0.03, 0.022, 0.018, 1.0);
uniform vec4 tip_color : source_color = vec4(0.09, 0.06, 0.045, 1.0);
uniform float cutoff = 0.42;
uniform float spec = 0.35;

void fragment() {
	vec4 t = texture(hair_tex, UV);
	ALBEDO = mix(root_color.rgb, tip_color.rgb, t.r) * (0.35 + 1.1 * t.r);
	ALPHA = clamp((t.a - cutoff) / max(fwidth(t.a), 0.02) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	float dx = dFdx(t.r), dy = dFdy(t.r);
	NORMAL = normalize(NORMAL - vec3(dx, dy, 0.0) * 0.5);
	ROUGHNESS = mix(0.72, 0.38, t.r);
	SPECULAR = spec;
	RIM = 0.35;
	RIM_TINT = 0.6;
}
