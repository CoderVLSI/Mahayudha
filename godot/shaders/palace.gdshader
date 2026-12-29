shader_type spatial;
// The hall's light is already in its picture (tools/world/make_palace.py).
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D baked : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float light = 2.1;
varying float flicker;

void vertex() {
	flicker = 1.0 + 0.025 * sin(TIME * 7.0 + VERTEX.z) * sin(TIME * 4.3 + VERTEX.x);
}

void fragment() {
	vec3 c = texture(baked, UV).rgb * 1.275; // see finish_palace.py
	c *= c;
	c = c / max(vec3(0.05), 1.0 - c * 0.25);
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.86);
	c = pow(c, vec3(0.86)) * light; // the tone curve of the game darkens shadows; and the sun must not burn out
	ALBEDO = c / (1.0 + 0.22 * max(c.r, max(c.g, c.b))) * flicker;
}
