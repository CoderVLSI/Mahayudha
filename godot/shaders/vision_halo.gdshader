shader_type spatial;
// Three rings of light turning against each other, from one picture (tools/world/make_cosmos.py).
render_mode unshaded, blend_add, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D rings : filter_linear_mipmap, repeat_disable;
uniform vec3 hot : source_color = vec3(1.0, 0.86, 0.58);
uniform vec3 ember : source_color = vec3(1.0, 0.48, 0.16);
uniform float power = 0.0;

vec2 turn(vec2 p, float a) { return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p * 0.5 + 0.5; }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = atan(p.y, p.x);
	float grow = smoothstep(0.0, 1.0, power);
	p /= mix(0.55, 1.0, grow);
	float inner = texture(rings, turn(p, TIME * 0.05)).r;
	float middle = texture(rings, turn(p, -TIME * 0.032)).g;
	float outer = texture(rings, turn(p * (1.0 - 0.02 * sin(TIME * 1.7)), TIME * 0.018)).b;
	float beat = 0.86 + 0.14 * sin(TIME * 1.3);
	vec3 c = hot * inner * 0.42 + mix(ember, hot, 0.45) * middle * 0.34 + mix(ember, hot, clamp(1.3 - d * 1.1, 0.0, 1.0) * 0.5) * outer * 0.34;
	// Rays, and the light in the middle.
	float rays = pow(0.5 + 0.5 * sin(a * 17.0 + TIME * 0.11), 3.0) * pow(0.5 + 0.5 * sin(a * 29.0 - TIME * 0.17), 2.0);
	c += hot * exp(-d * d * 9.0) * 0.16 + ember * rays * smoothstep(1.0, 0.15, d) * 0.10 + ember * exp(-d * 3.4) * 0.10;
	ALBEDO = c * beat * smoothstep(1.0, 0.86, d) * grow * (1.0 + 2.2 * max(0.0, power - 1.0));
}
