shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled;

uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform float dim = 1.0;

varying vec3 d;

void vertex() { d = VERTEX; }

void fragment() {
	vec3 v = normalize(d);
	float a = TIME * 0.0022;
	vec2 uv = vec2(atan(v.x, -v.z) / TAU + 0.5 + a, acos(v.y) / PI);
	vec3 c = textureLod(sky, uv, 0.0).rgb;
	float l = dot(c, vec3(0.3, 0.5, 0.2));
	c = c * mix(0.07, 0.42, smoothstep(0.03, 0.55, l)) + smoothstep(0.55, 0.95, l) * 0.35;  // deep between the clouds
	c = mix(c, vec3(0.050, 0.018, 0.012), smoothstep(0.10, -0.28, v.y) * 0.85);  // the glow of the mist below
	ALBEDO = c * dim;
}
