shader_type sky;

uniform vec3 sun_dir = vec3(0.35, 0.38, -0.85);
uniform vec4 ground_color : source_color = vec4(0.30, 0.20, 0.13, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.90, 0.62, 1.0);
uniform sampler2D panorama : filter_linear, repeat_enable; // upper half, sqrt(value / 2.5)
uniform float panorama_turn = 0.0;
uniform float sunset : hint_range(0.0, 1.0) = 0.0; // 1 = the sun is going down
uniform vec4 storm_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float storm_amount : hint_range(0.0, 1.0) = 0.0;

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sdir = normalize(sun_dir);

	float h = clamp(dir.y, -1.0, 1.0);
	float up = clamp(h, 0.0, 1.0);

	float s_amt = clamp(storm_amount, 0.0, 1.0);

	// Photographed evening sky, warmed towards the horizon
	vec2 uv = vec2(atan(dir.x, -dir.z) / TAU + 0.5 + panorama_turn, 1.0 - asin(clamp(dir.y, 0.004, 0.996)) / (PI * 0.5));
	vec3 pano = textureLod(panorama, uv, 0.0).rgb;
	vec3 sky_col = pano * pano * 1.35;
	vec3 horizon = vec3(0.98, 0.70, 0.44);
	float haze = exp(-up * 6.5);
	sky_col = mix(sky_col * vec3(0.92, 0.94, 1.0), horizon * (0.55 + 0.35 * dot(sky_col, vec3(0.33))), haze * 0.72);

	// Low sun: ember horizon under a violet dusk, clouds lit from below
	float near_sun = pow(max(dot(normalize(vec3(dir.x, 0.0, dir.z) + 1e-4), normalize(vec3(sdir.x, 0.0, sdir.z))), 0.0), 3.0);
	vec3 dusk = mix(mix(vec3(0.72, 0.27, 0.14), vec3(1.0, 0.50, 0.16), near_sun), vec3(0.13, 0.11, 0.24), smoothstep(0.0, 0.52, up));
	float cloud = clamp(dot(pano, vec3(0.33)), 0.0, 1.0);
	dusk *= 0.70 + 0.75 * smoothstep(0.45, 1.0, cloud);
	sky_col = mix(sky_col, dusk, sunset);

	// Darken & tint dramatically during ultimate Astra casts (like twilight eclipse)
	sky_col = mix(sky_col, sky_col * storm_tint.rgb * 0.22, s_amt);

	// Sun disc & glowing Mie halo (controlled so mobile GLES3 doesn't blow out)
	float sun_dot = max(dot(dir, sdir), 0.0);
	float sun_halo = pow(sun_dot, 8.0) * 0.22 + pow(sun_dot, 48.0) * 0.42;
	float sun_disc = smoothstep(0.9965, 0.9990, sun_dot);
	vec3 active_sun_col = mix(sun_color.rgb, storm_tint.rgb, s_amt * 0.75);
	sky_col += active_sun_col * (sun_halo + sun_disc * 1.15) * (1.0 - s_amt * 0.72);

	// Ground hemisphere
	if (dir.y < 0.0) {
		float g_fade = smoothstep(0.0, -0.22, dir.y);
		vec3 g_col = mix(ground_color.rgb, ground_color.rgb * storm_tint.rgb * 0.35, s_amt);
		sky_col = mix(sky_col, g_col, g_fade);
	}

	COLOR = sky_col;
}
