shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.08, 0.20, 0.26);
uniform vec3 deep_color : source_color = vec3(0.018, 0.052, 0.112);
uniform vec3 sunset_glint_color : source_color = vec3(0.98, 0.72, 0.36);
uniform vec3 sky_reflect_color : source_color = vec3(0.32, 0.38, 0.54);
uniform vec3 foam_color : source_color = vec3(0.82, 0.86, 0.90);
uniform float canal_center_z = 12.6;
uniform float canal_half_width = 2.6;
uniform float wave_speed = 0.48;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.51);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

// Multi-layer flowing anisotropic canal wave height (real meters scale)
float river_height(vec2 wp, float t, out float micro_ripple) {
	float w1 = noise(vec2(wp.x * 0.65 + t * 0.75, wp.y * 2.40 - t * 0.18));
	float w2 = noise(vec2(wp.x * 1.45 - t * 0.52, wp.y * 4.80 + t * 0.26));
	float w3 = noise(vec2(wp.x * 3.10 + t * 1.10, wp.y * 8.60 - t * 0.40));
	float w4 = noise(vec2(wp.x * 5.80 - t * 1.55, wp.y * 14.00 + t * 0.55));
	micro_ripple = w3 * 0.55 + w4 * 0.45;
	return w1 * 0.44 + w2 * 0.28 + w3 * 0.18 + w4 * 0.10;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	float ripple = sin(world_pos.x * 0.95 + t * 1.9) * 0.014 + cos(world_pos.z * 1.8 - t * 1.4) * 0.011;
	VERTEX.y += ripple;
	world_pos.y += ripple;
}

void fragment() {
	vec2 wp = world_pos.xz;
	float t = TIME * wave_speed;

	float micro_r = 0.0;
	float micro_dummy = 0.0;
	float h = river_height(wp, t, micro_r);
	float eps = 0.06;
	float hx = river_height(wp + vec2(eps, 0.0), t, micro_dummy);
	float hz = river_height(wp + vec2(0.0, eps), t, micro_dummy);

	// True finite-difference slope gradient -> crisp visible multi-layered water ripples
	float gx = (hx - h) / eps;
	float gz = (hz - h) / eps;
	vec3 wave_nrm = normalize(vec3(-gx * 0.44, 1.0, -gz * 0.50));
	NORMAL = normalize((VIEW_MATRIX * vec4(wave_nrm, 0.0)).xyz);

	// Shore proximity for natural shallow-teal to deep-navy center gradient
	float edge_dist = max(0.0, canal_half_width - abs(wp.y - canal_center_z));
	float depth_t = smoothstep(0.06, 1.05, edge_dist);
	vec3 water_col = mix(shallow_color, deep_color, depth_t * 0.90 + h * 0.10);

	// Dusk sky reflection along tilted water facets
	vec3 world_view = normalize(CAMERA_POSITION_WORLD - world_pos);
	float fresnel = pow(1.0 - clamp(dot(wave_nrm, world_view), 0.0, 1.0), 3.0);
	water_col = mix(water_col, sky_reflect_color, fresnel * 0.48);

	// Directional crushed-gold sunset glints sparkling along wave crests
	vec3 sun_dir = normalize(vec3(-0.55, 0.30, -0.78));
	vec3 half_vec = normalize(sun_dir + world_view);
	float ndh = max(dot(wave_nrm, half_vec), 0.0);
	float sun_glint = pow(ndh, 48.0) * smoothstep(0.48, 0.80, micro_r);
	float crest_glint = smoothstep(0.68, 0.88, h) * pow(max(wave_nrm.z, 0.0), 1.5) * 0.35;

	// Warm shattered reflections from bridge lanterns along north/south embankments
	vec2 lamp_coords[6] = vec2[6](
		vec2(-15.95, 9.85), vec2(-12.05, 15.45),
		vec2(-6.20, 9.85),  vec2(2.65, 15.45),
		vec2(12.05, 9.85),  vec2(15.95, 15.45)
	);
	float lamp_ref = 0.0;
	for (int k = 0; k < 6; k++) {
		vec2 lp = lamp_coords[k];
		float dx = abs(wp.x + wave_nrm.x * 0.72 - lp.x);
		float dz = abs(wp.y + wave_nrm.z * 0.55 - lp.y);
		float streak = exp(-dx * 1.45) * exp(-dz * 0.42);
		lamp_ref = max(lamp_ref, streak * smoothstep(0.42, 0.76, micro_r + wave_nrm.z * 0.25));
	}

	vec3 glint_sum = sunset_glint_color * clamp(sun_glint * 0.85 + crest_glint + lamp_ref * 0.65, 0.0, 0.95);
	vec3 final_col = water_col + glint_sum * 0.52;

	// Subtle shoreline lapping wavelets along stone quays
	float shore_wave = sin(edge_dist * 24.0 - t * 3.6 + wp.x * 1.4) * 0.5 + 0.5;
	float bank_mask = (1.0 - smoothstep(0.02, 0.42, edge_dist)) * smoothstep(0.62, 0.92, shore_wave);
	final_col = mix(final_col, foam_color, bank_mask * 0.32);

	ALBEDO = final_col;
	ALPHA = mix(0.68, 0.94, depth_t);
	ROUGHNESS = mix(0.06, 0.14, micro_r);
	METALLIC = 0.05;
	SPECULAR = 0.56;
	EMISSION = sunset_glint_color * clamp(sun_glint * 0.32 + lamp_ref * 0.28, 0.0, 0.42);
}
