shader_type sky;

uniform vec3 sun_dir = vec3(0.35, 0.38, -0.85);
uniform vec4 day_zenith : source_color = vec4(0.16, 0.34, 0.68, 1.0);
uniform vec4 day_horizon : source_color = vec4(0.90, 0.74, 0.50, 1.0);
uniform vec4 dusk_zenith : source_color = vec4(0.10, 0.08, 0.22, 1.0);
uniform vec4 dusk_horizon : source_color = vec4(0.92, 0.38, 0.16, 1.0);
uniform vec4 ground_color : source_color = vec4(0.30, 0.20, 0.13, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.90, 0.62, 1.0);
uniform float dusk_factor : hint_range(0.0, 1.0) = 0.22;
uniform vec4 storm_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float storm_amount : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.48;
uniform float cloud_speed : hint_range(0.0, 0.2) = 0.015;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += noise(p) * a;
		p = p * 2.04 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sdir = normalize(sun_dir);

	float h = clamp(dir.y, -1.0, 1.0);
	float up = clamp(h, 0.0, 1.0);

	// Blend daylight to golden Kurukshetra dusk
	vec3 zenith = mix(day_zenith.rgb, dusk_zenith.rgb, dusk_factor);
	vec3 horizon = mix(day_horizon.rgb, dusk_horizon.rgb, dusk_factor);

	// Darken & tint dramatically during ultimate Astra casts (like twilight eclipse)
	float s_amt = clamp(storm_amount, 0.0, 1.0);
	zenith = mix(zenith, zenith * storm_tint.rgb * 0.16, s_amt);
	horizon = mix(horizon, horizon * storm_tint.rgb * 0.34, s_amt);

	vec3 sky_col = mix(horizon, zenith, pow(up, 0.48));

	// Warm atmospheric haze near horizon
	float haze = exp(-abs(h) * 5.2);
	sky_col += horizon * haze * mix(0.20, 0.09, s_amt);

	// Sun disc & glowing Mie halo (controlled so mobile GLES3 doesn't blow out)
	float sun_dot = max(dot(dir, sdir), 0.0);
	float sun_halo = pow(sun_dot, 8.0) * 0.22 + pow(sun_dot, 48.0) * 0.42;
	float sun_disc = smoothstep(0.9965, 0.9990, sun_dot);
	vec3 active_sun_col = mix(sun_color.rgb, storm_tint.rgb, s_amt * 0.75);
	sky_col += active_sun_col * (sun_halo + sun_disc * 1.15) * (1.0 - s_amt * 0.72);

	// Procedural drifting clouds on upper hemisphere
	if (dir.y > 0.01) {
		vec2 cloud_uv = dir.xz / (dir.y + 0.16);
		cloud_uv = cloud_uv * 0.85 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.38);
		float c1 = fbm(cloud_uv);
		float c2 = fbm(cloud_uv * 2.1 - vec2(TIME * cloud_speed * 0.45, 0.0));
		float cloud_density = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + 0.38, c1 * 0.72 + c2 * 0.28);
		cloud_density *= smoothstep(0.01, 0.18, dir.y);

		vec3 cloud_shadow = mix(vec3(0.28, 0.27, 0.34), storm_tint.rgb * 0.14, s_amt);
		vec3 cloud_lit = mix(horizon * 1.18 + active_sun_col * 0.22, storm_tint.rgb * 0.62, s_amt * 0.7);
		float sun_rim = pow(sun_dot, 4.0);
		vec3 cloud_col = mix(cloud_shadow, cloud_lit, clamp(c2 * 0.75 + sun_rim * 0.55, 0.0, 1.0));

		sky_col = mix(sky_col, cloud_col, cloud_density * 0.78);
	}

	// Ground hemisphere
	if (dir.y < 0.0) {
		float g_fade = smoothstep(0.0, -0.22, dir.y);
		vec3 g_col = mix(ground_color.rgb, ground_color.rgb * storm_tint.rgb * 0.35, s_amt);
		sky_col = mix(sky_col, g_col, g_fade);
	}

	COLOR = sky_col;
}
