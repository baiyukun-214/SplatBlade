shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform vec3 shallow_color : source_color = vec3(0.06, 0.14, 0.22);
uniform vec3 deep_color : source_color = vec3(0.015, 0.038, 0.085);
uniform vec3 sky_reflect_color : source_color = vec3(0.26, 0.28, 0.44);
uniform vec3 sunset_glint_color : source_color = vec3(0.95, 0.64, 0.34);
uniform vec3 horizon_fog_color : source_color = vec3(0.24, 0.21, 0.30);
uniform float wave_speed = 0.45;

varying vec3 world_pos;

// Smooth non-grid rotated multi-octave water height (zero lattice Nyquist aliasing)
float river_wave(vec2 wp, float t, out float micro) {
	float a = sin(wp.x * 0.42 + wp.y * 0.95 + t * 1.15);
	float b = cos(wp.x * 0.78 - wp.y * 1.35 - t * 0.92);
	float c = sin(wp.x * 1.65 + wp.y * 2.40 + t * 1.60) * 0.55;
	float d = cos(wp.x * 2.95 - wp.y * 3.85 + t * 2.05) * 0.35;
	float e = sin(wp.x * 4.70 + wp.y * 6.20 - t * 2.40) * 0.22;
	micro = clamp((c + d + e) * 0.45 + 0.5, 0.0, 1.0);
	return (a * 0.38 + b * 0.32 + c * 0.18 + d * 0.12) * 0.5 + 0.5;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = world_pos.xz;
	float t = TIME * wave_speed;

	float micro = 0.0;
	float dummy = 0.0;
	float h = river_wave(wp, t, micro);
	float eps = 0.08;
	float hx = river_wave(wp + vec2(eps, 0.0), t, dummy);
	float hz = river_wave(wp + vec2(0.0, eps), t, dummy);

	// Distance-attenuated normal slope so distant water never sparkles into bokeh/moire grids
	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	float dist_atten = 1.0 / (1.0 + max(0.0, dist - 12.0) * 0.065);
	float gx = (hx - h) / eps;
	float gz = (hz - h) / eps;
	vec3 wave_nrm = normalize(vec3(-gx * 0.18 * dist_atten, 1.0, -gz * 0.22 * dist_atten));
	NORMAL = normalize((VIEW_MATRIX * vec4(wave_nrm, 0.0)).xyz);

	// Gorge depth gradient: deeper in the channel center (x in -10..10), slightly shallower near rocky banks
	float bank_prox = clamp((abs(wp.x) - 8.5) / 10.0, 0.0, 1.0);
	vec3 water_col = mix(deep_color, shallow_color, bank_prox * 0.72 + h * 0.12);

	// Soft stone-arch shadow directly beneath the border bridge
	float under_x = 1.0 - smoothstep(10.5, 13.5, abs(wp.x));
	float under_z = 1.0 - smoothstep(2.2, 4.6, abs(wp.y));
	float bridge_shadow = under_x * under_z;
	water_col *= mix(1.0, 0.34, bridge_shadow);

	// Dusk sky Fresnel reflection
	vec3 world_view = normalize(CAMERA_POSITION_WORLD - world_pos);
	float fresnel = pow(1.0 - clamp(dot(wave_nrm, world_view), 0.0, 1.0), 3.4);
	water_col = mix(water_col, sky_reflect_color, fresnel * 0.42 * (1.0 - bridge_shadow * 0.6));

	// Gentle crushed-gold evening glint strictly attenuated at range (no bright bokeh dots)
	vec3 sun_dir = normalize(vec3(0.45, 0.38, -0.80));
	vec3 half_vec = normalize(sun_dir + world_view);
	float ndh = max(dot(wave_nrm, half_vec), 0.0);
	float sun_glint = pow(ndh, 20.0) * smoothstep(0.55, 0.88, micro) * dist_atten * (1.0 - bridge_shadow);
	vec3 glint_col = sunset_glint_color * sun_glint * 0.34;

	vec3 final_col = water_col + glint_col;

	// Blend smoothly into dusk horizon fog toward far Z so the distant river edge disappears naturally
	float far_fog = smoothstep(-26.0, -56.0, wp.y);
	float side_fog = smoothstep(28.0, 56.0, abs(wp.x));
	float fog_t = clamp(max(far_fog, side_fog), 0.0, 0.92);
	final_col = mix(final_col, horizon_fog_color, fog_t);

	ALBEDO = final_col;
	ALPHA = mix(0.88, 0.98, 1.0 - bank_prox * 0.35);
	ROUGHNESS = mix(0.14, 0.28, micro);
	METALLIC = 0.04;
	SPECULAR = 0.38;
	EMISSION = horizon_fog_color * fog_t * 0.28 + glint_col * 0.25;
}
