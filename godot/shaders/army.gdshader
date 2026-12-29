shader_type spatial;
render_mode specular_disabled, cull_disabled;
// One of many: a man whose bones come from the table `moves`, or (move below 0) a thing that keeps still.
// UV: the vertex's two bones, UV2.x: the weight of the first. tools/world/make_soldiers.py writes both.
// INSTANCE_CUSTOM: when he began (0 to 1), how bright, which move, how many metres he runs before he starts again.
uniform sampler2D moves : filter_nearest, repeat_disable;
uniform vec2 table[9];  // first frame, frames
uniform float cheer = 0.0;
uniform float advance = 0.0;  // metres that the whole army has run forward
uniform vec4 clear[2];  // a chariot, or one who fights on foot: x, z, and how wide a berth he is given
uniform float fill = 0.10;
const float FPS = 30.0;
const float RUN = 5.2;

mat4 bone(int b, int frame) {
	b *= 3;
	return transpose(mat4(texelFetch(moves, ivec2(b, frame), 0), texelFetch(moves, ivec2(b + 1, frame), 0), texelFetch(moves, ivec2(b + 2, frame), 0), vec4(0.0, 0.0, 0.0, 1.0)));
}

void vertex() {
	int move = int(round(INSTANCE_CUSTOM.z));
	if (move >= 0) {
		if (move == 0 && advance > 0.0) move = 2;
		if (move == 0 && cheer > INSTANCE_CUSTOM.x * 0.35 + 0.02) move = 1;
		vec2 aside = vec2(0.0);
		if (move != 7) {
			vec2 here = (MODEL_MATRIX * vec4(0.0, 0.0, -INSTANCE_CUSTOM.w * 0.5 * float(move == 2), 1.0)).xz;
			for (int i = 0; i < 2; i++) {
				vec2 d = here - clear[i].xy;
				float l = max(length(d), 0.01);
				aside += d / l * clear[i].z * pow(clamp(1.0 - l / (clear[i].z * 1.8), 0.0, 1.0), 0.8);
			}
			if (dot(aside, aside) > 0.6 && move != 6) move = 2;  // they run for it
		}
		vec2 m = table[move];
		float at = mod(TIME * FPS * (0.94 + 0.12 * (move == 1 ? INSTANCE_CUSTOM.y : 0.5)) + INSTANCE_CUSTOM.x * m.y, m.y);
		int frame = int(m.x) + int(min(at, m.y - 1.0));
		mat4 k = bone(int(round(UV.x)), frame) * UV2.x + bone(int(round(UV.y)), frame) * (1.0 - UV2.x);
		VERTEX = (k * vec4(VERTEX, 1.0)).xyz;
		NORMAL = normalize(mat3(k) * NORMAL);
		if (move == 6) {  // the next man comes running; who lies there sinks away
			VERTEX.z += RUN * max(0.0, 0.9 - at / FPS);
			VERTEX *= smoothstep(0.0, 6.0, at);
			VERTEX.y -= 0.6 * smoothstep(m.y - 14.0, m.y, at);
		}
		if (INSTANCE_CUSTOM.w > 0.0) {
			float gone = mod(TIME * RUN + INSTANCE_CUSTOM.x * INSTANCE_CUSTOM.w, INSTANCE_CUSTOM.w);
			VERTEX *= smoothstep(0.0, 1.0, gone) * smoothstep(INSTANCE_CUSTOM.w, INSTANCE_CUSTOM.w - 1.0, gone);
			VERTEX.z -= gone;
		}
		VERTEX += transpose(mat3(MODEL_MATRIX)) * vec3(aside.x, 0.0, aside.y);
		VERTEX.z -= advance * (0.9 + 0.2 * INSTANCE_CUSTOM.x);
	}
	COLOR.rgb *= 0.85 + 0.6 * INSTANCE_CUSTOM.y;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * fill; // the far ranks would sink into black
	ROUGHNESS = 0.9;
}
