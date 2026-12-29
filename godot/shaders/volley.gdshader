shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Hundreds of arrows on their arcs. INSTANCE_CUSTOM: delay, sideways, depth, height (all 0..1).
uniform vec3 from;
uniform vec3 to;
uniform vec3 across;
uniform float width = 14.0;
uniform float arc = 16.0;
uniform float flight = 2.4;
uniform float spread = 2.2; // seconds between the first and the last arrow
uniform float age = 0.0;
uniform vec4 tint : source_color = vec4(0.10, 0.07, 0.05, 1.0);
void vertex() {
	float t = (age - INSTANCE_CUSTOM.x * spread) / flight;
	vec3 side = across * (INSTANCE_CUSTOM.y - 0.5) * width;
	vec3 a = from + side;
	vec3 b = to + side * 1.2 + normalize(to - from) * (INSTANCE_CUSTOM.z - 0.5) * 12.0;
	float h = arc * (0.75 + 0.5 * INSTANCE_CUSTOM.w);
	float k = clamp(t, 0.0, 1.0);
	vec3 p = mix(a, b, k) + vec3(0.0, 4.0 * h * k * (1.0 - k), 0.0);
	vec3 v = normalize(b - a + vec3(0.0, 4.0 * h * (1.0 - 2.0 * k), 0.0));
	vec3 s = normalize(cross(v, vec3(0.0, 1.0, 0.0)));
	vec3 u = cross(s, v);
	VERTEX = p + (t < 0.0 || t > 1.0 ? vec3(0.0, -50.0, 0.0) : s * VERTEX.x + u * VERTEX.y - v * VERTEX.z);
}
void fragment() {
	ALBEDO = tint.rgb;
}
