shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float fury : hint_range(0.0, 1.0) = 0.0;
uniform float wound : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local_pos;
varying vec3 v_local_nrm;
varying vec3 v_mv_x;
varying vec3 v_mv_y;
varying vec3 v_mv_z;
// Flat region ID prevents cross-triangle UV.x interpolation between material families!
varying flat int v_region;

float hash21(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

vec2 hash22(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.xx + a.yz) * a.zy);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
	return length(pa - ba * h);
}

// Fully smooth, alias-free overlapping arched dragon scales (no hard step() dots!)
vec3 dragon_scale_2d(vec2 uv) {
	vec2 p = uv;
	float row = floor(p.y);
	p.x += mod(row, 2.0) * 0.5;
	vec2 f = fract(p) - vec2(0.5, 0.0);
	float d1 = length(vec2(f.x * 1.12, max(0.0, f.y - 0.16)));
	float groove1 = smoothstep(0.40, 0.54, d1) * (1.0 - smoothstep(0.76, 0.94, f.y));

	vec2 p2 = vec2(uv.x + mod(row + 1.0, 2.0) * 0.5, uv.y);
	vec2 f2 = vec2(fract(p2.x) - 0.5, fract(p2.y) + 0.84);
	float d2 = length(vec2(f2.x * 1.12, max(0.0, f2.y - 0.16)));
	float groove2 = smoothstep(0.40, 0.54, d2) * smoothstep(0.68, 0.88, fract(p2.y));

	float groove = clamp(max(groove1, groove2), 0.0, 1.0);
	// Smooth sinusoidal cushion slope inside each scale
	float gx = -sin(f.x * 3.14159) * (1.0 - groove) * 0.55;
	float gy = -sin((f.y - 0.48) * 3.14159) * (1.0 - groove) * 0.45;
	return vec3(1.0 - groove * 0.42, gx, gy);
}

float star_sparks(vec2 p, float radius) {
	vec2 k = floor(p);
	float seed = hash21(k);
	vec2 q = fract(p) - 0.18 - 0.64 * vec2(seed, hash21(k.yx + 13.91));
	float d = length(q);
	float glow = exp(-d * 10.5) * 0.25;
	float sz = max(radius, 0.45 * length(fwidth(p)));
	float twinkle = 1.0 + 0.40 * cos(TIME * 2.1 + seed * 83.0);
	return step(0.72, seed) * twinkle * (glow + (1.0 - smoothstep(0.0, sz, d)) * radius / sz);
}

vec2 constellation_layer(vec2 p) {
	vec2 g = floor(p);
	vec2 f = fract(p);
	float stars = 0.0;
	float lines = 0.0;
	vec2 c_node = hash22(g) * 0.66 + 0.17;
	float c_has = step(0.45, hash21(g + 7.1));
	if (c_has > 0.5) {
		float d = length(f - c_node);
		stars += exp(-d * 14.0) * 0.55 + (1.0 - smoothstep(0.015, 0.055, d));
		vec2 q = abs(f - c_node);
		float cross_star = exp(-q.x * 38.0) * exp(-q.y * 8.0) + exp(-q.y * 38.0) * exp(-q.x * 8.0);
		stars += cross_star * 0.45 * step(0.72, hash21(g + 19.3));
	}
	for (int ox = -1; ox <= 1; ox++) {
		for (int oy = -1; oy <= 1; oy++) {
			if (ox == 0 && oy == 0) continue;
			vec2 nb = g + vec2(float(ox), float(oy));
			if (hash21(nb + 7.1) <= 0.45) continue;
			vec2 n_pos = vec2(float(ox), float(oy)) + hash22(nb) * 0.66 + 0.17;
			float nd = length(f - n_pos);
			stars += exp(-nd * 16.0) * 0.30;
			if (c_has > 0.5) {
				float dist_pair = length(n_pos - c_node);
				if (dist_pair < 1.28) {
					float seg = sd_segment(f, c_node, n_pos);
					float lw = max(0.014, length(fwidth(p)) * 0.85);
					lines = max(lines, (1.0 - smoothstep(0.004, lw, seg)) * (1.0 - dist_pair / 1.35));
				}
			}
		}
	}
	return vec2(stars, lines);
}

void vertex() {
	v_local_pos = VERTEX;
	v_local_nrm = normalize(NORMAL);
	v_mv_x = normalize((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	v_mv_y = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	v_mv_z = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	v_region = int(round(UV.x * 16.0));
	// Gentle wing-membrane aerodynamic ripple along free trailing edge
	VERTEX.z += UV.y * (0.075 + 0.075 * charge) * sin(3.4 * TIME + 3.6 * abs(VERTEX.x) - 2.3 * VERTEX.y);
}

void fragment() {
	vec3 n_view = normalize(NORMAL);
	if (dot(n_view, VIEW) < 0.0) {
		n_view = -n_view;
	}
	vec3 ln = normalize(v_local_nrm);
	vec3 blend = abs(ln);
	blend = pow(blend, vec3(3.0));
	blend /= max(blend.x + blend.y + blend.z, 1e-4);

	int region = v_region;
	vec3 base = COLOR.rgb;

	METALLIC = 0.20;
	ROUGHNESS = 0.42;
	vec3 emit = vec3(0.0);

	if (region == 10) {
		// === OPENING CG PEARLESCENT PRISMATIC STARLIGHT WING MEMBRANE ===
		vec2 p = vec2(abs(v_local_pos.x), v_local_pos.y) + vec2(0.06, 0.12) * v_local_pos.z;
		float wave = sin(p.y * 3.2 + p.x * 2.5 + sin(p.y * 1.7 - p.x * 2.8) + TIME * 0.34);
		float veil = pow(0.5 + 0.5 * wave, 2.2) * (0.48 + 0.52 * (0.5 + 0.5 * sin(p.y * 2.1 - 0.55 * TIME)));
		float dust = star_sparks(p * vec2(4.4, 4.6), 0.105) + 0.45 * star_sparks(p * 10.2, 0.085);
		vec2 constell = constellation_layer(p * 1.65);
		float rim = pow(1.0 - clamp(dot(n_view, VIEW), 0.0, 1.0), 2.2);

		// Opalescent mother-of-pearl prism shimmer over translucent midnight-silver blue (cg_myth_dragons match!)
		float phase = p.x * 1.45 - p.y * 1.25 + TIME * 0.30 + rim * 2.4;
		vec3 opalescent = 0.5 + 0.5 * cos(phase + vec3(0.2, 2.0, 3.8));
		vec3 prism = mix(vec3(0.28, 0.66, 0.90), opalescent * vec3(0.78, 0.72, 1.0), 0.56);

		base = mix(vec3(0.14, 0.24, 0.42), vec3(0.46, 0.64, 0.82), UV.y * 0.72 + veil * 0.25);
		vec3 cool_light = mix(vec3(0.06, 0.14, 0.28), vec3(0.24, 0.40, 0.58), UV.y)
			+ prism * (0.26 * veil + 0.20 * UV.y + 0.34 * rim)
			+ vec3(0.78, 0.94, 1.08) * (dust * 0.85 + constell.x * 0.55)
			+ vec3(0.60, 0.84, 0.98) * constell.y * 0.42;

		// Phase 2 (fury): eclipse rose-gold & solar-prism aurora wings
		vec3 blaze = mix(vec3(0.20, 0.08, 0.15), vec3(0.56, 0.24, 0.20), UV.y)
			+ vec3(0.84, 0.32, 0.16) * veil * 0.52
			+ vec3(1.50, 0.88, 0.38) * (dust + constell.x * 0.55)
			+ vec3(1.15, 0.62, 0.24) * constell.y * 0.45
			+ vec3(0.88, 0.38, 0.20) * rim * 0.62;

		float pulse = smoothstep(0.25, 0.75, fract(length(p) * 0.42 - 0.40 * TIME));
		emit = mix(cool_light, blaze, fury) * (0.54 + charge * 0.55 + 0.12 * pulse);
		METALLIC = 0.12;
		ROUGHNESS = 0.34;
	} else if (region >= 6 && region <= 9) {
		// === WARM PEARLESCENT IVORY-CHAMPAGNE HORNS & VENTRAL SCUTES ===
		float ring_etch = 0.5 + 0.5 * sin((v_local_pos.y + v_local_pos.z) * 26.0);
		float aa_horn = 1.0 - smoothstep(0.12, 0.45, length(fwidth(v_local_pos * 18.0)));
		vec3 bump_l = vec3(0.0, (ring_etch - 0.5) * 0.08 * aa_horn, 0.0);
		vec3 bump_v = v_mv_x * bump_l.x + v_mv_y * bump_l.y + v_mv_z * bump_l.z;
		n_view = normalize(n_view + bump_v * 0.25);
		float rim = pow(1.0 - clamp(dot(n_view, VIEW), 0.0, 1.0), 2.8);

		bool is_ivory = (region == 9);
		METALLIC = is_ivory ? 0.18 : 0.32;
		ROUGHNESS = is_ivory ? 0.36 : 0.34;
		base *= (0.94 + 0.06 * ring_etch);
		base = mix(base, base * vec3(1.04, 0.86, 0.72), fury * 0.65);
		vec3 edge_glow = mix(vec3(0.16, 0.26, 0.38), vec3(0.55, 0.24, 0.08), fury);
		emit = base * 0.03 + edge_glow * rim * (0.36 + charge * 0.38);
	} else if (region == 13) {
		// === LUMINOUS STARLIGHT AMBER-GOLD DRAGON EYE ===
		METALLIC = 0.0;
		ROUGHNESS = 0.12;
		emit = mix(vec3(2.15, 1.18, 0.18), vec3(2.9, 0.45, 0.06), fury) * (1.0 + charge * 0.45);
	} else if (region == 14 || region == 15) {
		// === PURE STARLIGHT CHEST CORE (15) & BREATH / WING RIM GLOW (14) ===
		METALLIC = 0.04;
		ROUGHNESS = 0.16;
		float pulse = 0.92 + 0.14 * sin(TIME * 3.8 + v_local_pos.y * 5.0);
		vec3 astral = (region == 15) ? vec3(1.55, 2.35, 2.85) : vec3(0.38, 1.18, 1.68);
		vec3 solar = (region == 15) ? vec3(2.75, 1.15, 0.26) : vec3(1.75, 0.50, 0.12);
		emit = mix(astral, solar, fury) * pulse * (1.0 + charge * 1.10);
	} else if (region == 12) {
		// === CRYSTALLINE SILVER-BLUE FIN & CREST ACCENTS ===
		float rib = pow(abs(cos(v_local_pos.y * 14.0 + v_local_pos.z * 7.0)), 4.0);
		float rim = pow(1.0 - clamp(dot(n_view, VIEW), 0.0, 1.0), 2.5);
		METALLIC = 0.28;
		ROUGHNESS = 0.32;
		vec3 cool_fin = vec3(0.20, 0.46, 0.72) * (0.55 + 0.45 * rib) + vec3(0.48, 0.74, 0.96) * rim * 0.52;
		vec3 hot_fin = vec3(0.90, 0.30, 0.12) * (0.55 + 0.45 * rib) + vec3(1.15, 0.58, 0.20) * rim * 0.52;
		emit = mix(cool_fin, hot_fin, fury) * (0.48 + charge * 0.48);
	} else if (region == 11) {
		// === DEEP SHADOW PUPIL / SOCKET ===
		METALLIC = 0.0;
		ROUGHNESS = 0.92;
		base = vec3(0.018, 0.025, 0.045);
		emit = vec3(0.0);
	} else {
		// === STARLIGHT SILVER-WHITE MYTH DRAGON SCALES (ALIAS-FREE SMOOTH BUMP!) ===
		float freq = 9.5;
		float aa = 1.0 - smoothstep(0.08, 0.34, length(fwidth(v_local_pos * freq)));
		vec3 s_xy = dragon_scale_2d(v_local_pos.xy * freq);
		vec3 s_zy = dragon_scale_2d(v_local_pos.zy * freq);
		vec3 s_xz = dragon_scale_2d(v_local_pos.xz * freq);
		float scale_ao = mix(0.88, s_xy.x * blend.z + s_zy.x * blend.x + s_xz.x * blend.y, aa);

		vec3 bump_l = vec3(
			s_xy.y * blend.z + s_xz.y * blend.y,
			s_xy.z * blend.z + s_zy.z * blend.x,
			s_zy.y * blend.x + s_xz.z * blend.y
		) * aa;
		vec3 bump_v = v_mv_x * bump_l.x + v_mv_y * bump_l.y + v_mv_z * bump_l.z;
		n_view = normalize(n_view + bump_v * 0.28);
		float rim = pow(1.0 - clamp(dot(n_view, VIEW), 0.0, 1.0), 2.6);

		bool is_frost = (region == 4 || region == 5);
		METALLIC = is_frost ? 0.36 : 0.26;
		ROUGHNESS = is_frost ? 0.32 : (0.40 + (1.0 - scale_ao) * 0.22);

		// Sculpted cool steel-blue shading in scale seams & crevices for rich 3D volume
		vec3 phase_base = mix(base, base * vec3(0.92, 0.74, 0.72), fury * 0.75);
		vec3 seam_tint = mix(vec3(0.56, 0.70, 0.88), vec3(1.0), scale_ao);
		base = phase_base * seam_tint;

		// Subtle moonlit silver iridescence; organic warm rose-gold veins only in phase 2
		float irid = 0.5 + 0.5 * cos(v_local_pos.y * 4.8 + v_local_pos.x * 3.2 + v_local_pos.z * 3.8);
		vec3 sheen = mix(vec3(0.08, 0.16, 0.28), vec3(0.22, 0.36, 0.52), irid);
		float vein_wave = sin(v_local_pos.y * 2.2 + sin(v_local_pos.z * 2.8 - v_local_pos.x * 2.4) * 1.3 - TIME * 1.2);
		float vein_mask = smoothstep(0.70, 0.96, 0.5 + 0.5 * vein_wave);
		vec3 groove_ember = vec3(1.05, 0.30, 0.08) * pow(1.0 - scale_ao, 1.3) * vein_mask * fury * 0.50;
		emit = base * 0.025 + sheen * (0.06 + rim * (0.34 + charge * 0.36)) * (1.0 - fury * 0.55) + groove_ember;
	}

	NORMAL = n_view;
	ALBEDO = base;
	float global_rim = pow(1.0 - clamp(dot(n_view, VIEW), 0.0, 1.0), 3.0);
	vec3 aura_rim = mix(vec3(0.22, 0.44, 0.68), vec3(0.80, 0.28, 0.10), fury);
	EMISSION = emit + aura_rim * global_rim * (0.12 + charge * 0.38) + vec3(0.94, 0.42, 0.23) * wound;
}
