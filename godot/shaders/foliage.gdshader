shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Grass and leaf cards. Lit as if facing the sky, so no card turns black from behind.
uniform sampler2D card : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway = 0.06;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.7 + w.x * 0.6 + w.z * 0.4) * sway * (1.0 - UV.y);
}

void fragment() {
	vec4 t = texture(card, UV);
	// Mipmaps spread alpha into solid blocks far away; ask for more of it there.
	if (t.a < mix(0.35, 0.72, clamp(-VERTEX.z / 45.0, 0.0, 1.0))) discard;
	ALBEDO = t.rgb / max(t.a, 0.35) * tint.rgb * COLOR.rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
