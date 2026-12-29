shader_type spatial;
// Warriors streaming into the burning mouths, "as the many currents of rivers run to the ocean" (Gita 11.28).
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 mouth = vec3(0.0, 44.0, -84.0);
uniform float flow = 0.0;

varying vec3 paint;
varying float burn;

vec3 way(float t, float stream, float kink) {
	float s = mod(stream, 2.0) < 0.5 ? 1.0 : -1.0;
	float row = floor(stream * 0.5);
	vec3 a = vec3(s * (17.0 + row * 21.0), -8.0 + row * 2.0, 40.0 - row * 26.0);
	vec3 b = vec3(s * (24.0 + row * 9.0), -5.0 + row * 7.0, -18.0 - row * 9.0);
	vec3 c = vec3(s * (15.0 + row * 8.0), 17.0 + row * 3.0, -40.0);
	vec3 e = mouth + vec3(s * 0.8, 0.0, 0.0);
	float u = 1.0 - t;
	return a * u * u * u + b * 3.0 * u * u * t + c * 3.0 * u * t * t + e * t * t * t;
}

void vertex() {
	vec4 r = INSTANCE_CUSTOM;  // where on its way, which river, place in the river
	float t = fract(r.x + TIME * 0.066);
	float stream = floor(r.y * 5.99);
	vec3 p = way(t, stream, 0.0);
	vec3 q = way(min(t + 0.02, 1.02), stream, 0.0);
	vec3 f = normalize(q - p);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	vec3 top = cross(f, side);
	float wide = mix(6.5, 1.7, smoothstep(0.05, 0.92, t));
	float a = r.z * TAU + TIME * 0.25 + t * 5.0;
	p += (side * cos(a) + top * sin(a)) * wide * sqrt(r.w);
	float size = mix(2.5, 1.5, smoothstep(0.45, 0.95, t)) * smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.96, 1.0, t)) * flow;
	// They run, lean into the stream, and tumble towards the end.
	float roll = sin(TIME * 3.0 + r.z * 30.0) * 0.35 + smoothstep(0.30, 1.0, t) * (r.z * 9.0 - 4.5 + TIME * 1.1 * (r.w - 0.5));
	vec3 v = VERTEX - vec3(0.0, 1.0, 0.0);
	v.xy = mat2(vec2(cos(roll), sin(roll)), vec2(-sin(roll), cos(roll))) * v.xy;
	v.y += abs(sin(TIME * 7.0 + r.x * 90.0)) * 0.12;
	VERTEX = p + (side * v.x + top * v.y - f * v.z) * size;
	burn = smoothstep(0.62, 1.0, t);
	float lit = 0.35 + 0.65 * max(0.0, dot(normalize(side * NORMAL.x + top * NORMAL.y - f * NORMAL.z), normalize(mouth - p)));
	paint = pow(COLOR.rgb, vec3(2.2)) * lit * vec3(1.6, 1.15, 0.8) + vec3(0.10, 0.045, 0.02) * lit;
}

void fragment() {
	ALBEDO = mix(paint, vec3(0.95, 0.30, 0.05), burn * 0.55);
}
