shader_type spatial;
// The terrible face: lit from within its own mouth. See tools/characters/kala.py for the channels.
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform float rage : hint_range(0.0, 1.0) = 1.0;
uniform float show = 1.0;  // it comes out of white light
uniform vec3 hue : source_color = vec3(0.10, 0.13, 0.26);
uniform vec3 key = vec3(-0.35, 0.72, -0.60);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

varying vec3 p;
varying vec3 n;
varying vec3 eye;

void vertex() {
	p = VERTEX;
	n = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	vec3 N = normalize(n);
	vec3 V = normalize(eye);
	if (dot(N, V) < 0.0) { N = -N; }
	float beat = 0.86 + 0.14 * sin(TIME * 5.1) * sin(TIME * 2.3);
	float metal = UV.x;
	vec3 paint = COLOR.rgb;
	float l = dot(paint, vec3(0.3, 0.5, 0.2));
	float blue = smoothstep(1.15, 1.7, paint.b / max(paint.r, 0.01)) * (1.0 - metal);
	paint = mix(paint, hue * (0.45 + l * 2.2), blue);
	// Fire within: a lamp in the mouth, its light climbing over the lips, the cheeks and the brow.
	vec3 lamp = vec3(0.0, -0.030, -0.050) - p;
	float d = length(lamp);
	float lit = clamp((dot(N, lamp / d) + 0.35) / 1.35, 0.0, 1.0) / (1.0 + d * d * 210.0);
	vec3 K = normalize(key);
	float wrap = clamp((dot(N, K) + 0.2) / 1.2, 0.0, 1.0);
	float rim = pow(1.0 - max(dot(N, V), 0.0), 2.4);
	vec3 fire = vec3(1.0, 0.40, 0.09);
	vec3 light = vec3(1.00, 0.86, 0.82) * wrap * 0.95 + vec3(0.12, 0.09, 0.20) + fire * lit * 3.4 * rage * beat;
	float glint = pow(max(dot(reflect(-V, N), K), 0.0), mix(46.0, 7.0, UV.y));
	vec3 c = paint * light + vec3(1.0, 0.85, 0.7) * glint * 0.16 * (1.0 - metal);
	c = mix(c, paint * (vec3(0.10, 0.07, 0.08) + glint * 2.6 + wrap * 0.75 + fire * (lit * 5.0 + 0.35 * smoothstep(0.3, -0.7, N.y)) * rage), metal);
	c += fire * rim * (0.38 + 0.30 * rage) * beat;
	if (UV2.x > 2.5) {
		c = paint * (0.35 + wrap * 0.6) + fire * lit * 0.8 * rage + vec3(0.12, 0.03, 0.0);
	} else if (UV2.x > 1.5) {
		float f = texture(noise, vec2(p.x * 9.0, p.y * 7.0 + p.z * 9.0 + TIME * 0.35)).r * 0.6 + texture(noise, vec2(p.x * 21.0 + 0.4, p.z * 17.0 + TIME * 0.7)).r * 0.4;
		vec3 blaze = mix(vec3(0.75, 0.06, 0.01), vec3(1.0, 0.62, 0.18), smoothstep(0.34, 0.66, f + UV2.y * 0.25)) * (0.35 + 1.7 * UV2.y);
		c = mix(paint * light, blaze, rage * smoothstep(0.05, 0.45, UV2.y));
	} else if (UV2.x > 0.5) {
		// The eyes: sun and fire.
		c = mix(c, mix(vec3(0.55, 0.02, 0.0), vec3(1.0, 0.46, 0.08), smoothstep(0.03, 0.55, l)) * (0.10 + 1.15 * smoothstep(0.004, 0.10, l)) * beat, rage * 0.95);
	}
	ALBEDO = c + vec3(1.0, 0.70, 0.36) * (1.0 - show) * (2.0 + rim * 2.0);
}
