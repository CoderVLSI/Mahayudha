shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque;
// The lake where Duryodhana hid. Round, deep in the middle, clear at the shore.
uniform sampler2D ripple : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.02, 0.055, 0.075);
uniform vec3 shore : source_color = vec3(0.05, 0.075, 0.08);
uniform vec3 sky : source_color = vec3(0.62, 0.42, 0.50);
varying vec2 p;
void vertex() { p = VERTEX.xz; }
void fragment() {
	float d = length(p) + sin(atan(p.y, p.x) * 5.0) * 0.35 + sin(atan(p.y, p.x) * 3.0 + 1.0) * 0.45;
	vec3 a = texture(ripple, p * 0.16 + TIME * vec2(0.011, 0.007)).rgb;
	vec3 b = texture(ripple, p * 0.29 - TIME * vec2(0.008, 0.013)).rgb;
	// The sky in it, brighter the flatter one looks, broken by the ripples.
	float flat_look = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 3.0);
	float glint = smoothstep(0.54, 0.66, a.x * 0.5 + b.y * 0.5);
	ALBEDO = mix(deep, shore, smoothstep(3.0, 7.2, d)) + sky * (flat_look * 0.30 + glint * 0.22);
	ALPHA = smoothstep(7.5, 6.6, d) * 0.96;
}
