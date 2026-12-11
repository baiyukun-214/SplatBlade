shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Style tiers:
// 0 = Ally Hero (Antique gold frame, emerald-jade fill, bottom-left cyan astral SP diamonds)
// 1 = Standard Enemy (Tarnished bronze-iron angular frame, ruby-crimson fill)
// 2 = Elite / Heavy Enemy (Dark-gold & gunmetal frame, left amber-crimson diamond emblem)
// 3 = Boss (Ornate gold & astral-violet winged frame, left crown/star crest, 50% phase notch)
uniform int style_tier : hint_range(0, 3) = 0;
uniform vec2 quad_size = vec2(0.84, 0.21);
uniform float hp_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float trail_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float preview_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float preview_active : hint_range(0.0, 1.0) = 0.0;
uniform float sp_count : hint_range(0.0, 4.0) = 0.0;
uniform float max_sp : hint_range(0.0, 4.0) = 0.0;
uniform float is_active : hint_range(0.0, 1.0) = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 custom_fill_hi = vec3(0.0, 0.0, 0.0);
uniform vec3 custom_fill_lo = vec3(0.0, 0.0, 0.0);
uniform float use_custom_fill : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		MAIN_CAM_INV_VIEW_MATRIX[0],
		MAIN_CAM_INV_VIEW_MATRIX[1],
		MAIN_CAM_INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

// Signed distance to a horizontal bar with 45-degree chamfered corners
float sd_chamfer_box(vec2 p, vec2 b, float c) {
	vec2 q = abs(p) - b;
	float box_d = max(q.x, q.y);
	float diag_d = (q.x + q.y + c) * 0.70710678;
	return max(box_d, diag_d);
}

// Signed distance to a diamond (L1 norm)
float sd_diamond(vec2 p, vec2 r) {
	vec2 q = abs(p) / r;
	return (q.x + q.y - 1.0) * min(r.x, r.y) * 0.70710678;
}

void fragment() {
	// Metric local coordinates centered at (0,0); +y points UP
	vec2 p = vec2((UV.x - 0.5) * quad_size.x, (0.5 - UV.y) * quad_size.y);
	float px = max(fwidth(p.x), fwidth(p.y)) * 1.15;
	px = clamp(px, 0.0025, 0.012);

	bool is_ally = (style_tier == 0);
	bool is_enemy = (style_tier == 1);
	bool is_elite = (style_tier == 2);
	bool is_boss = (style_tier == 3);

	// Layout parameters in local meters
	float bar_cy = (is_ally && max_sp > 0.5) ? (quad_size.y * 0.15) : 0.0;
	float bar_half_h = is_boss ? (quad_size.y * 0.27) : ((is_ally && max_sp > 0.5) ? (quad_size.y * 0.23) : (quad_size.y * 0.31));
	float left_pad = is_boss ? (quad_size.x * 0.11) : (is_elite ? (quad_size.x * 0.09) : (quad_size.x * 0.055));
	float right_pad = is_boss ? (quad_size.x * 0.09) : (quad_size.x * 0.055);

	float bar_x0 = -quad_size.x * 0.5 + left_pad;
	float bar_x1 = quad_size.x * 0.5 - right_pad;
	float bar_cx = (bar_x0 + bar_x1) * 0.5;
	float bar_half_w = (bar_x1 - bar_x0) * 0.5;
	float chamfer = bar_half_h * (is_enemy ? 0.62 : 0.78);

	vec2 bp = vec2(p.x - bar_cx, p.y - bar_cy);
	float d_outer = sd_chamfer_box(bp, vec2(bar_half_w, bar_half_h), chamfer);

	float border_w = is_boss ? (bar_half_h * 0.36) : (bar_half_h * 0.32);
	float outline_w = max(px * 1.9, bar_half_h * 0.24);
	float d_track = sd_chamfer_box(bp, vec2(bar_half_w - border_w, bar_half_h - border_w), max(chamfer * 0.55, 0.004));

	// Frame palette matched to SplatBlade HUD (#162A34 slate + #DEC488 champagne gold, authored in sRGB)
	vec3 frame_hi = vec3(0.96, 0.85, 0.54);
	vec3 frame_lo = vec3(0.56, 0.42, 0.20);
	vec3 outline_col = vec3(0.03, 0.05, 0.08);
	vec3 track_top = vec3(0.06, 0.11, 0.15);
	vec3 track_bot = vec3(0.11, 0.18, 0.23);

	if (is_enemy) {
		frame_hi = vec3(0.70, 0.62, 0.54);
		frame_lo = vec3(0.30, 0.24, 0.20);
	} else if (is_elite) {
		frame_hi = vec3(0.92, 0.76, 0.42);
		frame_lo = vec3(0.46, 0.32, 0.16);
	} else if (is_boss) {
		frame_hi = vec3(1.00, 0.88, 0.50);
		frame_lo = vec3(0.64, 0.44, 0.16);
	}

	// Rich saturated sRGB fill palette (converted to linear at output so colors never wash out)
	vec3 fill_hi = vec3(0.34, 0.94, 0.58); // Rich emerald-jade
	vec3 fill_lo = vec3(0.08, 0.54, 0.32);
	if (is_enemy) {
		fill_hi = vec3(0.94, 0.28, 0.24); // Vivid ruby crimson
		fill_lo = vec3(0.56, 0.07, 0.10);
	} else if (is_elite) {
		fill_hi = vec3(0.98, 0.38, 0.20); // Molten ember crimson
		fill_lo = vec3(0.62, 0.09, 0.12);
	} else if (is_boss) {
		fill_hi = vec3(0.94, 0.22, 0.48); // Royal crimson-amethyst
		fill_lo = vec3(0.42, 0.08, 0.52);
	}
	if (use_custom_fill > 0.5) {
		fill_hi = custom_fill_hi;
		fill_lo = custom_fill_lo;
	}

	vec4 out_col = vec4(0.0);

	// 0. Subtle active-turn outer aura behind the bar
	if (is_active > 0.01) {
		float halo_d = d_outer - outline_w;
		float halo = exp(-max(halo_d, 0.0) / (bar_half_h * 0.95)) * 0.48 * is_active;
		vec3 halo_c = is_ally ? vec3(0.95, 0.84, 0.46) : (is_boss ? vec3(0.84, 0.40, 1.0) : vec3(1.0, 0.40, 0.34));
		out_col = vec4(halo_c, halo);
	}

	// 1. Boss ornate winged filigree behind left/right ends
	if (is_boss) {
		float wing_y = p.y - bar_cy;
		// Right filigree wing
		vec2 rw = vec2(p.x - (bar_x1 + right_pad * 0.18), wing_y);
		float rw_d = sd_diamond(vec2(rw.x * 0.62, rw.y - abs(rw.x) * 0.22), vec2(right_pad * 0.58, bar_half_h * 0.92));
		float rw_m = 1.0 - smoothstep(-px, px, rw_d);
		float rw_out = 1.0 - smoothstep(-px, px, rw_d - outline_w * 0.85);
		if (rw_out > 0.001) {
			vec3 wc = mix(frame_lo, frame_hi, clamp((wing_y / bar_half_h) * 0.5 + 0.6, 0.0, 1.0));
			vec3 wcol = mix(outline_col, wc, rw_m);
			out_col = mix(out_col, vec4(wcol, 0.96), rw_out);
		}
		// Left filigree wing behind crown emblem
		vec2 lw = vec2(p.x - (bar_x0 - left_pad * 0.24), wing_y);
		float lw_d = sd_diamond(vec2(lw.x * 0.62, lw.y - abs(lw.x) * 0.22), vec2(left_pad * 0.52, bar_half_h * 0.98));
		float lw_m = 1.0 - smoothstep(-px, px, lw_d);
		float lw_out = 1.0 - smoothstep(-px, px, lw_d - outline_w * 0.85);
		if (lw_out > 0.001) {
			vec3 wc = mix(frame_lo, frame_hi, clamp((wing_y / bar_half_h) * 0.5 + 0.6, 0.0, 1.0));
			vec3 wcol = mix(outline_col, wc, lw_m);
			out_col = mix(out_col, vec4(wcol, 0.96), lw_out);
		}
	}

	// 2. Main metallic bar frame & dark outline
	float m_outline = 1.0 - smoothstep(-px, px, d_outer - outline_w);
	float m_frame = 1.0 - smoothstep(-px, px, d_outer);
	if (m_outline > 0.001) {
		float bevel_t = clamp((bp.y / bar_half_h) * 0.5 + 0.5, 0.0, 1.0);
		vec3 metal = mix(frame_lo, frame_hi, smoothstep(0.15, 0.88, bevel_t));
		// Subtle horizontal metallic sheen along top rim
		float sheen = smoothstep(0.70, 0.96, bevel_t) * (0.20 + 0.14 * sin((UV.x * 3.14159)));
		metal += vec3(sheen);
		vec3 fcol = mix(outline_col, metal, m_frame);
		out_col = mix(out_col, vec4(fcol, 0.98), m_outline);
	}

	// 3. Recessed inner track, HP fill, delayed damage lag trail, and forecast preview
	float m_track = 1.0 - smoothstep(-px, px, d_track);
	if (m_track > 0.001) {
		float inner_w = (bar_half_w - border_w) * 2.0;
		float tx = clamp((bp.x + (bar_half_w - border_w)) / max(inner_w, 0.001), 0.0, 1.0);
		float ty = clamp((bp.y + (bar_half_h - border_w)) / max((bar_half_h - border_w) * 2.0, 0.001), 0.0, 1.0);

		// Recessed dark slate track
		vec3 col = mix(track_bot, track_top, ty);
		// Subtle inner top drop-shadow inside empty track
		col *= mix(0.68, 1.0, smoothstep(0.0, 0.28, 1.0 - ty));

		// Delayed damage lag trail (cream-gold shrinking smoothly after hit)
		float trail_m = 1.0 - smoothstep(trail_ratio - px / inner_w, trail_ratio + px / inner_w, tx);
		if (trail_m > 0.001 && trail_ratio > hp_ratio + 0.002) {
			vec3 trail_col = mix(vec3(0.94, 0.68, 0.28), vec3(1.0, 0.96, 0.80), ty);
			col = mix(col, trail_col, trail_m * 0.95);
		}

		// Current HP gradient fill
		float hp_m = 1.0 - smoothstep(hp_ratio - px / inner_w, hp_ratio + px / inner_w, tx);
		if (hp_m > 0.001 && hp_ratio > 0.001) {
			// Vertical + slight horizontal luminous gradient
			vec3 bar_grad = mix(fill_lo, fill_hi, smoothstep(0.08, 0.92, ty));
			bar_grad *= mix(0.92, 1.08, tx);
			// Crisp 1px top specular highlight
			float top_hi = smoothstep(0.74, 0.94, ty) * 0.34;
			bar_grad += vec3(top_hi);
			// Subtle bright leading edge on the right end of current HP
			float edge_glow = exp(-abs(tx - hp_ratio) * 42.0) * 0.24;
			bar_grad += vec3(edge_glow);
			col = mix(col, bar_grad, hp_m);
		}

		// Forecast predicted damage flashing zone [preview_ratio .. hp_ratio]
		if (preview_active > 0.01 && preview_ratio < hp_ratio - 0.005) {
			float in_prev = smoothstep(preview_ratio - px / inner_w, preview_ratio + px / inner_w, tx) * hp_m;
			float pulse = 0.45 + 0.45 * sin(TIME * 8.5);
			vec3 prev_col = mix(vec3(1.0, 0.72, 0.24), vec3(1.0, 0.97, 0.84), pulse);
			col = mix(col, prev_col, in_prev * (0.52 + 0.38 * pulse) * preview_active);
		}

		// Subtle 25% tactical division ticks (skip center on boss where phase notch sits)
		for (int i = 1; i <= 3; i++) {
			if (is_boss && i == 2) {
				continue;
			}
			float tick_x = float(i) * 0.25;
			float td = abs(tx - tick_x) * inner_w;
			float tick_m = (1.0 - smoothstep(px * 0.5, px * 1.15, td)) * step(0.18, ty) * step(ty, 0.84);
			col = mix(col, outline_col, tick_m * 0.42);
		}

		// Boss 50% Phase Divider glowing notch
		if (is_boss) {
			float nd = abs(tx - 0.5) * inner_w;
			float notch_m = 1.0 - smoothstep(px * 0.8, px * 1.7, nd);
			vec3 notch_col = mix(vec3(1.0, 0.84, 0.42), vec3(0.95, 0.72, 1.0), 0.35 + 0.25 * sin(TIME * 3.8));
			col = mix(col, notch_col, notch_m * 0.92);
		}

		// Impact hit flash
		col = mix(col, vec3(1.0, 0.97, 0.88), hit_flash * 0.75);
		out_col = mix(out_col, vec4(col, 1.0), m_track);
	}

	// 4. End-cap ornaments & tier crests
	float cap_r = bar_half_h * (is_boss ? 0.62 : 0.48);
	// Right diamond end-cap
	float d_rcap = sd_diamond(p - vec2(bar_x1 + border_w * 0.15, bar_cy), vec2(cap_r, cap_r));
	float m_rcap_out = 1.0 - smoothstep(-px, px, d_rcap - outline_w * 0.75);
	float m_rcap = 1.0 - smoothstep(-px, px, d_rcap);
	if (m_rcap_out > 0.001) {
		vec3 rc = mix(outline_col, frame_hi, m_rcap);
		out_col = mix(out_col, vec4(rc, 0.98), m_rcap_out);
	}

	// Left end-cap: simple diamond for Ally/Standard, gem emblem for Elite, crown-star crest for Boss
	if (is_elite) {
		vec2 ep = p - vec2(bar_x0 - border_w * 0.1, bar_cy);
		float e_outer = sd_diamond(ep, vec2(bar_half_h * 1.22, bar_half_h * 1.22));
		float e_gem = sd_diamond(ep, vec2(bar_half_h * 0.74, bar_half_h * 0.74));
		float m_eo = 1.0 - smoothstep(-px, px, e_outer - outline_w * 0.8);
		float m_ef = 1.0 - smoothstep(-px, px, e_outer);
		float m_eg = 1.0 - smoothstep(-px, px, e_gem);
		if (m_eo > 0.001) {
			vec3 ec = mix(outline_col, mix(frame_lo, frame_hi, clamp((ep.y / bar_half_h) * 0.5 + 0.5, 0.0, 1.0)), m_ef);
			vec3 gem_c = mix(vec3(0.86, 0.18, 0.14), vec3(1.0, 0.74, 0.28), clamp((ep.y / (bar_half_h * 0.74)) * 0.5 + 0.6, 0.0, 1.0));
			ec = mix(ec, gem_c, m_eg);
			out_col = mix(out_col, vec4(ec, 1.0), m_eo);
		}
	} else if (is_boss) {
		vec2 cp = p - vec2(bar_x0 - border_w * 0.1, bar_cy);
		float c_outer = sd_diamond(cp, vec2(bar_half_h * 1.48, bar_half_h * 1.48));
		float c_inner = sd_diamond(cp, vec2(bar_half_h * 0.92, bar_half_h * 0.92));
		// 4-point astral star highlight inside boss crest
		float star_v = max(abs(cp.x) * 2.4, abs(cp.y) * 0.95) - bar_half_h * 0.68;
		float star_h = max(abs(cp.y) * 2.4, abs(cp.x) * 0.95) - bar_half_h * 0.68;
		float c_star = min(star_v, star_h);
		float m_co = 1.0 - smoothstep(-px, px, c_outer - outline_w * 0.85);
		float m_cf = 1.0 - smoothstep(-px, px, c_outer);
		float m_ci = 1.0 - smoothstep(-px, px, c_inner);
		float m_cs = 1.0 - smoothstep(-px, px, c_star);
		if (m_co > 0.001) {
			vec3 cc = mix(outline_col, mix(frame_lo, frame_hi, clamp((cp.y / bar_half_h) * 0.5 + 0.55, 0.0, 1.0)), m_cf);
			vec3 core_c = mix(vec3(0.32, 0.10, 0.46), vec3(0.76, 0.34, 0.98), clamp((cp.y / bar_half_h) * 0.5 + 0.5, 0.0, 1.0));
			cc = mix(cc, core_c, m_ci);
			cc = mix(cc, vec3(1.0, 0.95, 0.72), m_cs);
			out_col = mix(out_col, vec4(cc, 1.0), m_co);
		}
	} else {
		float d_lcap = sd_diamond(p - vec2(bar_x0 - border_w * 0.15, bar_cy), vec2(cap_r, cap_r));
		float m_lcap_out = 1.0 - smoothstep(-px, px, d_lcap - outline_w * 0.75);
		float m_lcap = 1.0 - smoothstep(-px, px, d_lcap);
		if (m_lcap_out > 0.001) {
			vec3 lc = mix(outline_col, frame_hi, m_lcap);
			out_col = mix(out_col, vec4(lc, 0.98), m_lcap_out);
		}
	}

	// 5. Ally Micro Astral-Diamond SP Pips tucked cleanly underneath the left edge
	if (is_ally && max_sp > 0.5) {
		float pip_r = bar_half_h * 0.72;
		float pip_spacing = pip_r * 2.55;
		float pip_y = bar_cy - bar_half_h - pip_r * 1.18;
		float pip_x0 = bar_x0 + pip_r * 1.35;
		int count_i = int(round(max_sp));
		for (int i = 0; i < 4; i++) {
			if (i >= count_i) {
				break;
			}
			vec2 pp = p - vec2(pip_x0 + float(i) * pip_spacing, pip_y);
			float d_po = sd_diamond(pp, vec2(pip_r * 1.15, pip_r * 1.15));
			float d_pi = sd_diamond(pp, vec2(pip_r * 0.78, pip_r * 0.78));
			float m_po = 1.0 - smoothstep(-px, px, d_po - outline_w * 0.6);
			float m_pf = 1.0 - smoothstep(-px, px, d_po);
			float m_pi = 1.0 - smoothstep(-px, px, d_pi);
			if (m_po > 0.001) {
				bool filled = (float(i) + 0.5) <= sp_count;
				vec3 rim_c = filled ? vec3(0.94, 0.84, 0.56) : vec3(0.42, 0.48, 0.52);
				vec3 gem_c = filled
					? mix(vec3(0.18, 0.72, 0.96), vec3(0.76, 0.98, 1.0), clamp((pp.y / pip_r) * 0.5 + 0.62, 0.0, 1.0))
					: vec3(0.08, 0.14, 0.19);
				vec3 pc = mix(outline_col, rim_c, m_pf);
				pc = mix(pc, gem_c, m_pi);
				out_col = mix(out_col, vec4(pc, 0.98), m_po);
			}
		}
	}

	if (out_col.a < 0.01) {
		discard;
	}
	// Convert sRGB palette to Godot 4 linear ALBEDO so dark outlines & rich gold/emerald/crimson never wash out
	ALBEDO = pow(clamp(out_col.rgb, vec3(0.0), vec3(1.0)), vec3(2.2));
	ALPHA = out_col.a;
}
