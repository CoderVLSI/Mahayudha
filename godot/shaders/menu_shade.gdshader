shader_type canvas_item;
uniform float side = 0.80; // how dark the lettering side is
// Darkens the menu side and the corners so lettering reads over any shot.
void fragment() {
	float left = pow(1.0 - smoothstep(0.0, 0.62, UV.x), 1.25) * side;
	vec2 c = UV - 0.5;
	float corner = smoothstep(0.38, 0.85, length(c * vec2(1.0, 1.05))) * 0.65;
	float base = smoothstep(0.78, 1.0, UV.y) * 0.45;
	base = max(base, smoothstep(0.55, 0.0, length((vec2(1.0, 1.0) - UV) * vec2(1.0, 1.35))) * 0.75); // behind the caption
	COLOR = vec4(0.035, 0.018, 0.022, 1.0 - (1.0 - left) * (1.0 - corner) * (1.0 - base));
}
