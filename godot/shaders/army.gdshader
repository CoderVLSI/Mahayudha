shader_type spatial;
render_mode specular_disabled, cull_disabled;
// A far soldier: colours in the vertices, 1 - alpha says how far a vertex rises in a cheer: the right arm and its weapon. INSTANCE_CUSTOM: phase, brightness.
uniform float cheer = 0.0;
uniform float fill = 0.10;
void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.283;
	float spear = 1.0 - COLOR.a;
	VERTEX.x += sin(TIME * 1.3 + ph) * 0.018 * VERTEX.y;
	float shout = cheer * (0.5 + 0.5 * sin(TIME * (6.5 + INSTANCE_CUSTOM.y) + ph));
	VERTEX.y += shout * (0.10 + 0.42 * spear);
	COLOR.rgb *= 0.85 + 0.6 * INSTANCE_CUSTOM.y;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * fill; // the far ranks would sink into black
	ROUGHNESS = 0.9;
}
