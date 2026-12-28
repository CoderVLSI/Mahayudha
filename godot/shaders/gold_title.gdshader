shader_type canvas_item;
// Hammered gold lettering with a slow glint.
uniform float height = 90.0;
varying vec2 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	float y = clamp(p.y / height, 0.0, 1.0);
	vec3 top = vec3(1.0, 0.95, 0.74);
	vec3 mid = vec3(0.93, 0.66, 0.25);
	vec3 low = vec3(0.60, 0.29, 0.08);
	vec3 gold = y < 0.52 ? mix(top, mid, smoothstep(0.18, 0.52, y)) : mix(vec3(1.0, 0.84, 0.48), low, smoothstep(0.52, 0.86, y));
	float glint = smoothstep(26.0, 0.0, abs(p.x + p.y * 0.6 - mod(TIME * 190.0, 1500.0)));
	COLOR.rgb *= gold + glint * 0.7;
}
