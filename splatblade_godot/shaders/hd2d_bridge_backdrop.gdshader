shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;

// Commercial HD-2D Twilight Gorge & Morningstar Citadel Cyclorama Backdrop
// Supports an optional painted 21:9 matte texture (vista_tex); when not provided,
// renders a multi-layered painterly twilight sky, 4 atmospheric mountain ridges,
// gothic Morningstar Citadel silhouette with warm flickering windows, a slowly
// rotating broken celestial astrolabe ring, and drifting river-gorge mist.

uniform bool use_vista_tex = false;
uniform sampler2D vista_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float time_scale = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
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
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * noise2(p);
		p = p * 2.03 + vec2(17.1, 31.7);
		amp *= 0.5;
	}
	return v;
}

float ridge1d(float x, float seed) {
	float h = 0.0;
	float amp = 0.52;
	float freq = 1.0;
	for (int i = 0; i < 4; i++) {
		float n = noise2(vec2(x * freq + seed, seed * 0.37 + float(i) * 3.1));
		float r = 1.0 - abs(n * 2.0 - 1.0);
		h += r * r * amp;
		freq *= 2.15;
		amp *= 0.48;
	}
	return h;
}

// Helper for crisp gothic spire/tower silhouette
float spire_profile(vec2 p, float cx, float base_y, float w, float h, float roof_h) {
	float dx = abs(p.x - cx);
	float body = step(dx, w * 0.5) * step(base_y, p.y) * step(p.y, base_y + h);
	float roof_t = clamp((p.y - (base_y + h)) / max(roof_h, 0.001), 0.0, 1.0);
	float roof = step(dx, (w * 0.56) * (1.0 - roof_t)) * step(base_y + h, p.y) * step(p.y, base_y + h + roof_h);
	return max(body, roof);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * time_scale;

	if (use_vista_tex) {
		vec3 tex_col = texture(vista_tex, uv).rgb;
		// Subtle twinkling star shimmer in upper sky
		vec2 star_cell = floor(uv * vec2(220.0, 95.0));
		float star_rnd = hash21(star_cell);
		if (star_rnd > 0.992 && uv.y < 0.36) {
			float tw = 0.55 + 0.45 * sin(t * (2.2 + star_rnd * 4.0) + star_rnd * 40.0);
			tex_col += vec3(0.95, 0.90, 0.78) * tw * 0.35 * (1.0 - uv.y / 0.36);
		}
		// Seamless zenith fade at very top so cyclorama never shows a hard upper edge
		float top_fade = smoothstep(0.14, 0.0, uv.y);
		tex_col = mix(tex_col, vec3(0.055, 0.075, 0.16), top_fade * 0.92);
		// Soft bottom river-mist blend matching water horizon_fog_color so horizon seam vanishes
		float mist_n = fbm(vec2(uv.x * 7.5 + t * 0.018, uv.y * 5.0));
		float bottom_mist = smoothstep(0.72, 0.98, uv.y) * (0.62 + 0.38 * mist_n);
		vec3 mist_col = vec3(0.12, 0.12, 0.20);
		tex_col = mix(tex_col, mist_col, bottom_mist * 0.92);
		ALBEDO = tex_col;
		ALPHA = 1.0;
	} else {
		// y_up: 0.0 at bottom (river horizon), 1.0 at top (zenith)
		float y_up = 1.0 - uv.y;
		float x = uv.x;

		// 1. Rich HD-2D Twilight Sky Gradient
		vec3 col_zenith = vec3(0.065, 0.085, 0.185);
		vec3 col_mid_sky = vec3(0.20, 0.17, 0.31);
		vec3 col_sunset = vec3(0.74, 0.42, 0.33);
		vec3 col_amber = vec3(0.96, 0.65, 0.38);

		vec3 sky = mix(col_mid_sky, col_zenith, smoothstep(0.42, 0.96, y_up));
		float horizon_band = exp(-pow((y_up - 0.36) * 4.8, 2.0));
		float sun_glow = exp(-pow((x - 0.56) * 2.6, 2.0)) * exp(-pow((y_up - 0.38) * 4.2, 2.0));
		sky = mix(sky, col_sunset, horizon_band * 0.62);
		sky += col_amber * sun_glow * 0.42;

		// 2. Painterly drifting twilight cloud wisps
		vec2 cloud_uv = vec2(x * 5.2 + t * 0.008, y_up * 7.0);
		float c1 = fbm(cloud_uv);
		float c2 = fbm(cloud_uv * 2.1 - vec2(t * 0.012, 0.0));
		float cloud_mask = smoothstep(0.46, 0.76, c1 * 0.65 + c2 * 0.35) * smoothstep(0.28, 0.54, y_up) * smoothstep(0.94, 0.56, y_up);
		vec3 cloud_lit = mix(vec3(0.28, 0.22, 0.36), vec3(0.88, 0.54, 0.42), clamp(sun_glow * 1.4 + horizon_band * 0.55, 0.0, 1.0));
		sky = mix(sky, cloud_lit, cloud_mask * 0.55);

		// 3. Crisp twinkling twilight stars in upper sky
		vec2 s_grid = vec2(210.0, 90.0);
		vec2 s_id = floor(uv * s_grid);
		vec2 s_local = fract(uv * s_grid) - 0.5;
		float s_rnd = hash21(s_id);
		if (s_rnd > 0.986 && y_up > 0.52) {
			float dist = length(s_local);
			float star = smoothstep(0.24, 0.02, dist);
			float twinkle = 0.55 + 0.45 * sin(t * (2.0 + s_rnd * 5.0) + s_rnd * 62.8);
			sky += vec3(0.98, 0.93, 0.80) * star * twinkle * smoothstep(0.52, 0.78, y_up) * 0.85;
		}

		// 4. Ancient Broken Golden Celestial Astrolabe Ring behind Morningstar Citadel
		vec2 ring_center = vec2(0.625, 0.54);
		vec2 rp = (vec2(x, y_up) - ring_center) * vec2(2.33, 1.0);
		float r_dist = length(rp);
		float r_ang = atan(rp.y, rp.x);
		// Outer fractured golden astrolabe ring
		float ring1 = exp(-pow((r_dist - 0.225) / 0.0055, 2.0));
		float gap1 = smoothstep(-0.15, 0.15, sin(r_ang * 1.0 + 0.9));
		float ticks1 = 0.65 + 0.35 * smoothstep(0.3, 0.9, sin(r_ang * 24.0 + t * 0.15));
		// Inner tilted orbital ring (elliptical)
		vec2 rp2 = vec2(rp.x * 0.88 - rp.y * 0.47, (rp.x * 0.47 + rp.y * 0.88) * 1.75);
		float r_dist2 = length(rp2);
		float ring2 = exp(-pow((r_dist2 - 0.26) / 0.0045, 2.0));
		// Soft celestial halo glow
		float halo = exp(-r_dist * 5.2) * 0.28;
		vec3 gold_col = vec3(1.0, 0.84, 0.52);
		float ring_vis = (ring1 * gap1 * ticks1 * 0.72 + ring2 * 0.48 + halo) * smoothstep(0.32, 0.48, y_up);
		sky += gold_col * ring_vis * (0.85 + 0.15 * sin(t * 1.2));

		vec3 col = sky;

		// 5. Far Atmospheric Mountain Range (Layer 1 — misty lavender-blue)
		float m1_h = 0.26 + ridge1d(x * 4.2, 1.7) * 0.24;
		if (y_up < m1_h) {
			float depth_t = clamp((m1_h - y_up) / 0.18, 0.0, 1.0);
			vec3 m1_col = mix(vec3(0.27, 0.23, 0.36), vec3(0.16, 0.15, 0.26), depth_t);
			col = m1_col;
		}

		// 6. Mid-Far Mountain Ridge & Citadel Crag (Layer 2)
		float crag_bump = exp(-pow((x - 0.625) / 0.11, 2.0)) * 0.14;
		float m2_h = 0.21 + ridge1d(x * 5.8, 7.3) * 0.17 + crag_bump;
		if (y_up < m2_h) {
			float depth_t = clamp((m2_h - y_up) / 0.16, 0.0, 1.0);
			vec3 m2_col = mix(vec3(0.19, 0.17, 0.28), vec3(0.11, 0.11, 0.19), depth_t);
			// Subtle warm rim light along ridge crest near sunset
			float rim = exp(-(m2_h - y_up) * 42.0) * 0.22;
			col = m2_col + vec3(0.75, 0.46, 0.38) * rim * (0.4 + 0.6 * sun_glow);
		}

		// 7. Distant Morningstar Citadel Gothic Silhouette (perched on right-center crag x ~ 0.625)
		vec2 cp = vec2(x, y_up);
		float base_c = 0.365;
		float cit = 0.0;
		// Curtain walls & viaducts
		cit = max(cit, spire_profile(cp, 0.625, base_c - 0.04, 0.15, 0.065, 0.0));
		cit = max(cit, spire_profile(cp, 0.545, base_c - 0.05, 0.024, 0.095, 0.025));
		cit = max(cit, spire_profile(cp, 0.705, base_c - 0.05, 0.024, 0.088, 0.025));
		// Secondary keep towers
		cit = max(cit, spire_profile(cp, 0.585, base_c, 0.036, 0.11, 0.055));
		cit = max(cit, spire_profile(cp, 0.662, base_c, 0.038, 0.105, 0.050));
		// Grand central cathedral spire
		cit = max(cit, spire_profile(cp, 0.625, base_c, 0.046, 0.145, 0.115));
		// Slender flanking needle spires
		cit = max(cit, spire_profile(cp, 0.604, base_c + 0.04, 0.014, 0.09, 0.065));
		cit = max(cit, spire_profile(cp, 0.646, base_c + 0.04, 0.014, 0.085, 0.060));

		if (cit > 0.5) {
			float cit_grad = clamp((y_up - base_c) / 0.24, 0.0, 1.0);
			vec3 cit_col = mix(vec3(0.11, 0.10, 0.17), vec3(0.19, 0.16, 0.25), cit_grad);
			// Warm sunset edge glint on left-facing spire surfaces
			cit_col += vec3(0.24, 0.14, 0.12) * smoothstep(0.68, 0.56, x) * 0.45;
			// Tiny warm glowing palace windows inside the citadel silhouette
			vec2 win_grid = vec2(260.0, 115.0);
			vec2 w_id = floor(cp * win_grid);
			vec2 w_loc = fract(cp * win_grid);
			float w_rnd = hash21(w_id);
			if (w_rnd > 0.74 && y_up > base_c - 0.01 && y_up < base_c + 0.145) {
				float w_shape = step(0.32, w_loc.x) * step(w_loc.x, 0.68) * step(0.24, w_loc.y) * step(w_loc.y, 0.78);
				float flicker = 0.82 + 0.18 * sin(t * 2.6 + w_rnd * 30.0);
				cit_col = mix(cit_col, vec3(1.0, 0.80, 0.44) * flicker, w_shape * 0.92);
			}
			col = cit_col;
		}

		// 8. Valley Mist Band between far crag and closer gorge hills
		float valley_mist_n = fbm(vec2(x * 8.5 + t * 0.016, y_up * 12.0));
		float valley_mist = exp(-pow((y_up - 0.24) * 11.0, 2.0)) * (0.45 + 0.55 * valley_mist_n);
		col = mix(col, vec3(0.30, 0.26, 0.38), valley_mist * 0.58);

		// 9. Framing Dark Gorge Cliffs & Pine Silhouettes on Far Left / Far Right
		float edge_frame = smoothstep(0.30, 0.02, x) + smoothstep(0.74, 0.98, x);
		float m3_h = 0.14 + ridge1d(x * 7.4, 14.1) * 0.11 + edge_frame * 0.22;
		// Subtle pine treetop serration along cliff shoulders
		float pine_teeth = sin(x * 165.0) * sin(x * 73.0) * 0.014 * smoothstep(0.15, 0.45, edge_frame);
		if (y_up < m3_h + pine_teeth) {
			float d3 = clamp((m3_h - y_up) / 0.16, 0.0, 1.0);
			col = mix(vec3(0.11, 0.11, 0.18), vec3(0.06, 0.07, 0.12), d3);
		}

		// 10. Lower River Mist & Seamless Water Horizon Fade
		float low_mist_n = fbm(vec2(x * 6.0 - t * 0.022, y_up * 9.0));
		float low_mist = smoothstep(0.24, 0.02, y_up) * (0.55 + 0.45 * low_mist_n);
		vec3 horizon_mist = mix(vec3(0.19, 0.17, 0.27), vec3(0.32, 0.24, 0.32), sun_glow * 0.65);
		col = mix(col, horizon_mist, low_mist * 0.88);

		ALBEDO = col;
		ALPHA = 1.0;
	}
}
