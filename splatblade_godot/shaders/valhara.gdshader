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
varying float sail_u;

float hash21(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

// Stagger the curved seam across adjacent rows. There is no horizontal
// boundary at fract(y) = 0: both sides use the same nearest arch.
vec3 dragon_scale_2d(vec2 p) {
	p.y += 0.12*sin(p.x*1.37);
	float row = floor(p.y);
	float x = fract(p.x+mod(row,2.0)*0.5)-0.5;
	float y = fract(p.y);
	float x1 = fract(x)-0.5;
	float arch = 0.62 - 1.48*x*x;
	float next = 0.62 - 1.48*x1*x1;
	float d0 = y-arch;
	float d1 = y-next;
	float d = abs(d0) < (1.0-abs(d1)) ? d0 : d1-sign(d1);
	float slope = abs(d0) < (1.0-abs(d1)) ? x : x1;
	float occlusion = 1.0-smoothstep(0.008,0.145,abs(d));
	float lip = 1.0-smoothstep(0.0,0.14,abs(d+0.13));
	float bevel = lip*0.34-occlusion*0.28;
	return vec3(0.9-0.34*occlusion+0.1*lip,2.7*slope*bevel,bevel);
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

void vertex() {
	v_local_pos = VERTEX;
	v_local_nrm = normalize(NORMAL);
	v_mv_x = normalize((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	v_mv_y = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	v_mv_z = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	v_region = int(round(UV.x * 16.0));
	// UV.x is quantised by the mesh importer. Reconstruct the sail's coordinates
	// in the vertex stage, with zero flutter at the wrist and each finger.
	sail_u = clamp((UV.x*16.0 - 10.0)*1.25+0.5,0.0,1.0);
	float open = v_region == 10 ? sin(PI*sail_u)*UV.y : UV.y;
	VERTEX.z += open * (0.07 + 0.045 * charge) * sin(3.4 * TIME + 3.6 * abs(VERTEX.x) - 2.3 * VERTEX.y);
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
		// Iridescence follows the webbing. The dark folds and rose band sit
		// on the material as it moves, without an animated screen-space overlay.
		float reach = UV.y;
		float arch = max(sin(PI*sail_u),0.0);
		float edge = smoothstep(0.0,0.24,arch);
		float light = smoothstep(0.06,0.97,reach) * (0.44+0.56*arch);
		float rib = (1.0-smoothstep(0.015,0.055,abs(arch-0.28))) * reach;
		float flow = 0.5+0.5*sin(sail_u*11.0 + reach*4.6 + 0.64*sin(5.2*reach));
		float film = smoothstep(0.25,0.93,flow) * light;
		vec3 dusk = mix(vec3(0.035,0.061,0.131),vec3(0.145,0.035,0.065),fury);
		vec3 ice = mix(vec3(0.49,0.81,0.86),vec3(1.0,0.51,0.38),fury);
		vec3 blush = mix(vec3(0.79,0.55,0.67),vec3(0.61,0.20,0.32),fury);
		vec3 prism = mix(ice,blush,film);
		vec3 cloth = mix(dusk,prism,light * (0.51 + 0.49*edge));
		cloth = mix(dusk,cloth,0.48+edge*0.52);
		float threads = cos(71.0*sail_u+reach*5.1);
		float aa = 1.0-smoothstep(0.008,0.026,fwidth(sail_u));
		cloth *= 1.0 + (0.045*threads*aa + 0.15*rib)*light;
		vec2 p = vec2(abs(v_local_pos.x),v_local_pos.y)+v_local_pos.z*0.13;
		float dust = star_sparks(p*4.2,0.092);
		float surge = smoothstep(0.64,0.95,0.5+0.5*cos(8.0*reach-3.2*TIME));
		base = cloth * 0.52;
		emit = cloth * (0.17+0.13*charge) + prism*(0.13*charge*surge*light)
			+ vec3(0.72,0.88,0.96)*dust*(0.35+0.43*charge)*edge;
		METALLIC = 0.035;
		ROUGHNESS = 0.66;
	} else if (region >= 6 && region <= 9) {
		// === WARM PEARLESCENT IVORY-CHAMPAGNE HORNS & VENTRAL SCUTES ===
		float ring_etch = 0.5 + 0.5 * sin((v_local_pos.y + v_local_pos.z) * 26.0);
		float aa_horn = 1.0 - smoothstep(0.12, 0.45, length(fwidth(v_local_pos * 18.0)));
		vec3 bump_l = vec3(0.0, (ring_etch - 0.5) * 0.08 * aa_horn, 0.0);
		vec3 bump_v = v_mv_x * bump_l.x + v_mv_y * bump_l.y + v_mv_z * bump_l.z;
		n_view = normalize(n_view + bump_v * 0.25);
		float rim = pow(1.0 - clamp(dot(n_view, VIEW), 0.0, 1.0), 2.8);

		bool is_ivory = (region == 9);
		METALLIC = is_ivory ? 0.08 : 0.16;
		ROUGHNESS = is_ivory ? 0.47 : 0.54;
		base *= vec3(0.83,0.81,0.76) * (0.86 + 0.14 * ring_etch);
		base = mix(base, base * vec3(1.04, 0.86, 0.72), fury * 0.65);
		vec3 edge_glow = mix(vec3(0.16, 0.26, 0.38), vec3(0.55, 0.24, 0.08), fury);
		emit = base * 0.03 + edge_glow * rim * (0.36 + charge * 0.38);
	} else if (region == 13) {
		// === LUMINOUS STARLIGHT AMBER-GOLD DRAGON EYE ===
		METALLIC = 0.0;
		ROUGHNESS = 0.12;
		emit = mix(vec3(1.18, 0.77, 0.19), vec3(1.72, 0.29, 0.035), fury) * (1.0 + charge * 0.45);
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
		float freq = 7.1;
		float aa = 1.0 - smoothstep(0.14, 0.52, length(fwidth(v_local_pos * freq)));
		vec3 s_xy = dragon_scale_2d(v_local_pos.xy * freq);
		vec3 s_zy = dragon_scale_2d(v_local_pos.zy * freq);
		vec3 s_xz = dragon_scale_2d(v_local_pos.xz * freq);
		float scale_ao = clamp(mix(0.88, s_xy.x * blend.z + s_zy.x * blend.x + s_xz.x * blend.y, aa),0.0,1.0);

		vec3 bump_l = vec3(
			s_xy.y * blend.z + s_xz.y * blend.y,
			s_xy.z * blend.z + s_zy.z * blend.x,
			s_zy.y * blend.x + s_xz.z * blend.y
		) * aa;
		vec3 bump_v = v_mv_x * bump_l.x + v_mv_y * bump_l.y + v_mv_z * bump_l.z;
		n_view = normalize(n_view + bump_v * 0.28);
		float rim = pow(1.0 - clamp(dot(n_view, VIEW), 0.0, 1.0), 2.6);

		bool is_frost = (region == 4 || region == 5);
		METALLIC = is_frost ? 0.24 : 0.09;
		ROUGHNESS = is_frost ? 0.42 : (0.57 + (1.0 - scale_ao) * 0.19);

		// Sculpted cool steel-blue shading in scale seams & crevices for rich 3D volume
		vec3 phase_base = mix(base, base * vec3(0.92, 0.74, 0.72), fury * 0.75);
		vec3 seam_tint = mix(vec3(0.56, 0.70, 0.88), vec3(1.0), scale_ao);
		// Keep undersides blue-black. The relief should be readable without
		// relying on screen-space occlusion on mobile.
		float sky = smoothstep(-0.38,0.83,ln.y);
		float enamel = mix(0.79,1.0,sky);
		float carved = mix(0.79,1.0,smoothstep(0.55,0.98,scale_ao));
		base = phase_base * seam_tint * enamel * carved * (is_frost ? 0.94 : 0.85);

		// Subtle moonlit silver iridescence; organic warm rose-gold veins only in phase 2
		float irid = 0.5 + 0.5 * cos(v_local_pos.y * 4.8 + v_local_pos.x * 3.2 + v_local_pos.z * 3.8);
		vec3 sheen = mix(vec3(0.08, 0.16, 0.28), vec3(0.22, 0.36, 0.52), irid);
		float vein_wave = sin(v_local_pos.y * 2.2 + sin(v_local_pos.z * 2.8 - v_local_pos.x * 2.4) * 1.3 - TIME * 1.2);
		float vein_mask = smoothstep(0.70, 0.96, 0.5 + 0.5 * vein_wave);
		vec3 groove_ember = vec3(1.05, 0.30, 0.08) * pow(1.0 - scale_ao, 1.3) * vein_mask * fury * 0.50;
		emit = base * 0.025 + sheen * (0.012 + rim * (0.16 + charge * 0.20)) * (1.0 - fury * 0.55) + groove_ember;
	}

	NORMAL = n_view;
	ALBEDO = base;
	float global_rim = pow(1.0 - clamp(dot(n_view, VIEW), 0.0, 1.0), 3.0);
	vec3 aura_rim = mix(vec3(0.22, 0.44, 0.68), vec3(0.80, 0.28, 0.10), fury);
	// Keep the wing membrane, scale shading and dark sockets legible under
	// multiple hits. Concentrate the warm reaction along grazing edges.
	float hit_edge = (region == 11 ? 0.0 : 0.06 + 0.57 * global_rim);
	EMISSION = emit + aura_rim * global_rim * (0.042 + charge * 0.12)
		+ vec3(0.94, 0.42, 0.23) * wound * hit_edge;
}
