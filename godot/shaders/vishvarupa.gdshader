shader_type spatial;
// The form of the universe: painted by its vertices, lit by the light it gives off itself. No lamp of
// the scene is asked, so it costs a phone little. See tools/characters/vishvarupa.py for the channels.
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform float unfold : hint_range(0.0, 1.0) = 1.0;  // the arms open, the faces come forth
uniform float blaze = 0.0;  // white fire: for its coming and going
uniform vec3 key = vec3(-0.42, 0.55, -0.72);  // towards the light, in its own space (it faces -z)
uniform vec3 gold : source_color = vec3(1.0, 0.80, 0.50);
uniform vec3 deep : source_color = vec3(0.20, 0.12, 0.42);

varying vec3 n;
varying vec3 eye;
varying float solid;
varying float up;

float open(float late) { return smoothstep(0.0, 1.0, clamp(unfold * 1.7 - late * 0.7, 0.0, 1.0)); }

void vertex() {
	float kind = UV2.x;
	if (abs(kind) >= 1.0 && abs(kind) < 2.0) {
		float side = sign(kind);
		float late = fract(abs(kind));
		float o = open(late);
		float a = (-1.35 - UV2.y) * (1.0 - o) + sin(TIME * (0.42 + late * 0.35) + late * 40.0) * 0.035;
		a *= side;
		vec2 hub = vec2(0.185 * side, 1.425);
		mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX.xy = hub + r * (VERTEX.xy - hub) * mix(0.55, 1.0, o);
		NORMAL.xy = r * NORMAL.xy;
	} else if (kind >= 2.5) {
		float o = open((kind - 3.0) / 14.0);
		vec3 heart = vec3(0.0, 1.66, 0.05);
		VERTEX = heart + (VERTEX - heart) * mix(0.35, 1.0, o);
	}
	VERTEX.y += sin(TIME * 0.8) * 0.004 * smoothstep(0.9, 1.5, VERTEX.y);
	n = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
	solid = COLOR.a;
	up = VERTEX.y;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	// The film of this game pulls gold to red and blue to black: paint it paler here.
	float l = dot(COLOR.rgb, vec3(0.30, 0.55, 0.15));
	COLOR.rgb = mix(vec3(l), COLOR.rgb, 0.74) * vec3(1.0, 1.10, 1.06) + vec3(0.020, 0.026, 0.040);
	float blue = smoothstep(1.25, 2.0, COLOR.b / max(COLOR.r, 0.01)) * (1.0 - UV.x);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.23, 0.28, 0.44) * (0.35 + l * 6.0), blue * 0.62);
}

void fragment() {
	vec3 N = normalize(n);
	vec3 V = normalize(eye);
	if (dot(N, V) < 0.0) { N = -N; }
	float metal = UV.x;
	float rough = UV.y;
	vec3 K = normalize(key);
	float wrap = clamp((dot(N, K) + 0.25) / 1.25, 0.0, 1.0);
	float sky = 0.5 + 0.5 * N.y;
	// Warm light on the front, the violet of space from the sides, the fire of the halo round the edges.
	vec3 light = vec3(1.42, 1.28, 1.10) * wrap + deep * (0.55 + 0.75 * (1.0 - sky)) + gold * 0.16 * sky;
	vec3 body = COLOR.rgb * light;
	vec3 R = reflect(-V, N);
	float band = smoothstep(-0.25, 0.75, R.y) * 0.75 + pow(max(dot(R, K), 0.0), mix(60.0, 6.0, rough)) * 2.4 + smoothstep(0.35, 0.9, abs(R.x)) * 0.45;
	vec3 shine = COLOR.rgb * (vec3(0.16, 0.10, 0.13) + band * vec3(0.86, 0.82, 0.66));
	vec3 c = mix(body, shine, metal);
	c += vec3(1.0, 0.92, 0.80) * pow(max(dot(normalize(K + V), N), 0.0), mix(90.0, 14.0, rough)) * 0.20 * (1.0 - metal);
	float rim = pow(1.0 - max(dot(N, V), 0.0), 2.6);
	c += gold * rim * (0.34 + 0.12 * sin(TIME * 0.9 + up * 3.0));
	// The rows behind are half light already.
	c = mix(gold * (0.10 + 0.22 * wrap + 0.4 * rim), c, smoothstep(0.25, 1.0, solid));
	ALBEDO = c + vec3(1.0, 0.86, 0.62) * blaze * (0.6 + rim);
}
