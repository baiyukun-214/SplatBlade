shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

// Commercial HD-2D Twilight Gorge River Water Shader
// Uses non-orthogonal rotated multi-octave FBM noise (zero sin/cos checkerboard grid!),
// deep twilight obsidian-indigo water body, anisotropic horizontal sunset & lantern
// reflection streaks, and seamless horizon mist dissolve.

uniform vec3 shallow_color : source_color = vec3(0.045, 0.078, 0.135);
uniform vec3 deep_color : source_color = vec3(0.016, 0.026, 0.062);
uniform vec3 sky_reflect_color : source_color = vec3(0.14, 0.15, 0.26);
uniform vec3 sunset_glint_color : source_color = vec3(0.95, 0.62, 0.36);
uniform vec3 horizon_fog_color : source_color = vec3(0.12, 0.12, 0.20);
uniform float wave_speed = 0.42;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Non-orthogonal rotated FBM for organic river currents & fine horizontal ripples (zero grid!)
float fbm_water(vec2 p) {
	float v = 0.0;
	float amp = 0.50;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p = rot * p * 2.08 + vec2(13.7, 29.3);
		amp *= 0.50;
	}
	return v;
}

float river_height(vec2 wp, float t, out float fine_ripple) {
	// Stretch horizontally along the bridge so water reads like natural flowing river currents
	vec2 p1 = vec2(wp.x * 0.24 - t * 0.45, wp.y * 0.62 + t * 0.18);
	vec2 p2 = vec2(wp.x * 0.52 + t * 0.28, wp.y * 1.35 - t * 0.32);
	float broad = fbm_water(p1);
	float detail = fbm_water(p2 + vec2(broad * 0.85, -broad * 0.45));
	fine_ripple = detail;
	return broad * 0.62 + detail * 0.38;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = world_pos.xz;
	float t = TIME * wave_speed;

	float fine = 0.0;
	float dummy = 0.0;
	float h = river_height(wp, t, fine);
	float eps = 0.14;
	float hx = river_height(wp + vec2(eps, 0.0), t, dummy);
	float hz = river_height(wp + vec2(0.0, eps), t, dummy);

	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	float dist_atten = 1.0 / (1.0 + max(0.0, dist - 8.0) * 0.065);
	float gx = (hx - h) / eps;
	float gz = (hz - h) / eps;
	vec3 wave_nrm = normalize(vec3(-gx * 0.24 * dist_atten, 1.0, -gz * 0.34 * dist_atten));
	NORMAL = normalize((VIEW_MATRIX * vec4(wave_nrm, 0.0)).xyz);

	// Deep twilight channel vs slightly lighter rocky bank water
	float bank_prox = clamp((abs(wp.x) - 9.5) / 11.0, 0.0, 1.0);
	vec3 water_col = mix(deep_color, shallow_color, bank_prox * 0.60 + h * 0.18);

	// Soft stone-arch shadow directly beneath the border bridge
	float under_x = 1.0 - smoothstep(10.5, 13.8, abs(wp.x));
	float under_z = 1.0 - smoothstep(2.2, 5.2, abs(wp.y));
	float bridge_shadow = under_x * under_z;
	water_col *= mix(1.0, 0.30, bridge_shadow);

	// Subtle cool twilight Fresnel sky sheen
	vec3 world_view = normalize(CAMERA_POSITION_WORLD - world_pos);
	float fresnel = pow(1.0 - clamp(dot(wave_nrm, world_view), 0.0, 1.0), 3.6);
	water_col = mix(water_col, sky_reflect_color, fresnel * 0.48 * (1.0 - bridge_shadow * 0.7));

	// Broken horizontal sunset & distant Morningstar Citadel amber reflection streaks
	float sunset_band = exp(-pow((wp.x - 4.5) / 16.0, 2.0)) * smoothstep(-3.0, -30.0, wp.y);
	float streak_wave = smoothstep(0.54, 0.78, fine) * smoothstep(0.42, 0.72, h);
	vec3 sunset_ref = sunset_glint_color * sunset_band * streak_wave * 0.48 * (1.0 - bridge_shadow);

	// Warm golden bridge lantern water shimmer pools
	float lamp_z = exp(-pow((wp.y + 4.8) / 3.8, 2.0));
	float lamp_x = exp(-pow((wp.x + 6.0) / 1.8, 2.0)) + exp(-pow(wp.x / 1.8, 2.0)) + exp(-pow((wp.x - 6.0) / 1.8, 2.0));
	vec3 lamp_ref = vec3(1.0, 0.74, 0.36) * lamp_z * lamp_x * smoothstep(0.38, 0.76, fine) * 0.34;

	// Subtle pale foam ripples near bridge piers
	float pier_d = min(length(wp - vec2(-6.0, -2.5)), length(wp - vec2(6.0, -2.5)));
	float pier_foam = smoothstep(3.2, 1.4, pier_d) * smoothstep(0.52, 0.74, fine) * 0.24;

	vec3 final_col = water_col + sunset_ref + lamp_ref + vec3(0.48, 0.54, 0.66) * pier_foam;

	// Smooth horizon mist blend so water dissolves organically into the distant twilight gorge
	float far_fog = smoothstep(-20.0, -48.0, wp.y);
	float side_fog = smoothstep(26.0, 52.0, abs(wp.x));
	float fog_t = clamp(max(far_fog, side_fog), 0.0, 0.96);
	final_col = mix(final_col, horizon_fog_color, fog_t);

	ALBEDO = final_col;
	ALPHA = 0.98;
	ROUGHNESS = mix(0.24, 0.42, fine);
	METALLIC = 0.02;
	SPECULAR = 0.20;
	EMISSION = sunset_ref * 0.42 + lamp_ref * 0.55 + horizon_fog_color * fog_t * 0.22;
}
