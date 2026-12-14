shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D cobble_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 plaza_center = vec2(0.0, 1.6);
uniform float plaza_radius = 4.15;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = world_pos.xz;
	vec2 rel = wp - plaza_center;
	float dist = length(rel);
	float angle = atan(rel.y, rel.x);

	vec3 tex_col = texture(cobble_albedo, wp * 0.62).rgb;
	vec3 tex_nrm = texture(cobble_normal, wp * 0.62).rgb;
	float lum = dot(tex_col, vec3(0.299, 0.587, 0.114));
	float fine_tex = mix(0.84, 1.04, smoothstep(0.25, 0.78, lum));
	float wear = value_noise(wp * 0.85 + vec2(4.2, 1.7));

	// Concentric ring geometry: 5 rings + outer curb border + central 8-point stone medallion
	float ring_step = 0.72;
	float r_norm = max(dist - 0.52, 0.0);
	float ring_idx = floor(r_norm / ring_step);

	// Ring seams at r = 0.52, 1.24, 1.96, 2.68, 3.40, 3.88
	float ring_seam = 0.0;
	for (int k = 0; k <= 4; k++) {
		float rk = 0.52 + float(k) * ring_step;
		ring_seam = max(ring_seam, 1.0 - smoothstep(0.018, 0.055, abs(dist - rk)));
	}
	float outer_kerb_seam = 1.0 - smoothstep(0.022, 0.065, abs(dist - (plaza_radius - 0.28)));
	ring_seam = max(ring_seam, outer_kerb_seam);

	// Radial masonry stone joints staggered per ring
	float spoke_count = 12.0 + ring_idx * 6.0;
	float sector_coord = (angle / 6.2831853 + 0.5) * spoke_count + ring_idx * 0.43;
	float sector_f = fract(sector_coord);
	float arc_dist = min(sector_f, 1.0 - sector_f) * max(dist * 6.2831853 / spoke_count, 0.18);
	float radial_seam = (1.0 - smoothstep(0.014, 0.046, arc_dist)) * step(0.52, dist) * (1.0 - step(plaza_radius - 0.28, dist));

	// Outer border masonry blocks
	float kerb_coord = (angle / 6.2831853 + 0.5) * 36.0;
	float kerb_f = fract(kerb_coord);
	float kerb_arc = min(kerb_f, 1.0 - kerb_f) * max(dist * 6.2831853 / 36.0, 0.2);
	float kerb_seam = (1.0 - smoothstep(0.015, 0.048, kerb_arc)) * step(plaza_radius - 0.28, dist);

	// Muted cool slate-charcoal concentric rings blended naturally into surrounding weathered street cobbles
	float band_alt = mod(ring_idx, 2.0);
	float block_var = value_noise(vec2(ring_idx * 5.7, floor(sector_coord)));
	vec3 stone_light = vec3(0.35, 0.36, 0.40);
	vec3 stone_dark = vec3(0.27, 0.29, 0.34);
	vec3 stone_col = mix(stone_light, stone_dark, band_alt) * mix(0.92, 1.06, block_var);

	// Central carved compass stone disc
	if (dist < 0.52) {
		float star_sector = abs(fract((angle / 6.2831853) * 8.0) - 0.5) * 2.0;
		float star_mask = 1.0 - smoothstep(0.28, 0.42, dist + star_sector * 0.16);
		stone_col = mix(vec3(0.28, 0.30, 0.35), vec3(0.37, 0.38, 0.42), star_mask);
	}

	// Outer curb ring softly weathered to match surrounding cobble street
	if (dist >= plaza_radius - 0.28) {
		stone_col = vec3(0.34, 0.36, 0.39);
	}
	float rim_blend = smoothstep(plaza_radius - 0.18, plaza_radius, dist);
	stone_col = mix(stone_col, vec3(0.34, 0.35, 0.39), rim_blend * 0.45);

	// The foundry seal is set into the paving, with worn brass teeth and a star inlay.
	float phase = angle * 8.0;
	float tooth = smoothstep(0.25, 0.40, cos(phase * 3.0));
	float rim = 1.0 - smoothstep(0.035, 0.060, abs(dist - 3.38));
	float teeth = tooth * (1.0 - smoothstep(0.09, 0.125, abs(dist - 3.53)));
	float tip = pow(max(0.0, 0.5 + cos(phase) * 0.5), 5.0);
	float star = 1.0 - smoothstep(0.02, 0.070, abs(dist - 1.14 - tip * 1.30));
	float inlay = max(rim, max(teeth, star));
	stone_col *= vec3(0.27, 0.34, 0.40) * fine_tex * mix(0.64, 1.10, wear);
	stone_col = mix(stone_col, vec3(0.40, 0.22, 0.082), inlay * mix(0.42, 0.95, wear));

	// Soft natural mortar joints (muted slate-charcoal, never stark black or glowing white)
	float seam = clamp(max(ring_seam, max(radial_seam, kerb_seam)), 0.0, 1.0);
	stone_col = mix(stone_col, stone_col * 0.58, seam * 0.72);

	ALBEDO = stone_col;
	NORMAL_MAP = tex_nrm;
	NORMAL_MAP_DEPTH = 0.44;
	ROUGHNESS = mix(0.76, 0.46, inlay);
	METALLIC = 0.44 * inlay;
	SPECULAR = 0.24;
}
