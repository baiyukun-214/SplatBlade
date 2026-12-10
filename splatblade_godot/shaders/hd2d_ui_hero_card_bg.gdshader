shader_type canvas_item;

// Starry midnight-navy constellation & luminous astrolabe backdrop for the Hero Pillar card
uniform vec4 top_color : source_color = vec4(0.045, 0.072, 0.145, 0.96);
uniform vec4 mid_color : source_color = vec4(0.115, 0.172, 0.285, 0.96);
uniform vec4 bot_color : source_color = vec4(0.032, 0.048, 0.098, 0.98);
uniform vec4 gold_color : source_color = vec4(0.98, 0.84, 0.48, 1.0);
uniform vec4 star_tint : source_color = vec4(0.78, 0.90, 1.0, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float ring_line(vec2 p, float r, float w) {
	return smoothstep(w, 0.0, abs(length(p) - r));
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	vec2 uv = UV;
	// Deep twilight navy gradient with luminous nebula halo behind the hero bust
	vec3 col = mix(top_color.rgb, bot_color.rgb, smoothstep(0.0, 1.0, uv.y));
	float bust_glow = exp(-length((uv - vec2(0.50, 0.36)) * vec2(1.35, 1.10)) * 1.95);
	col = mix(col, mid_color.rgb, bust_glow * 0.95);

	// Diagonal celestial nebula band
	float band = exp(-pow((uv.y - (0.60 - uv.x * 0.38)) * 3.4, 2.0));
	col += vec3(0.10, 0.15, 0.25) * band * 0.65;

	// Aspect-corrected coordinates for crisp circular astrolabe filigree in upper-left & upper-right
	vec2 p_tl = (uv - vec2(0.12, 0.22)) * vec2(0.68, 1.0);
	float rings_tl = ring_line(p_tl, 0.28, 0.0026) * 0.36
		+ ring_line(p_tl, 0.20, 0.0020) * 0.24
		+ ring_line(p_tl, 0.11, 0.0018) * 0.20;
	float ang_tl = atan(p_tl.y, p_tl.x);
	float spoke_tl = smoothstep(0.014, 0.0, abs(sin(ang_tl * 4.0))) * step(length(p_tl), 0.30) * step(0.04, length(p_tl));

	vec2 p_tr = (uv - vec2(0.90, 0.18)) * vec2(0.68, 1.0);
	float rings_tr = ring_line(p_tr, 0.25, 0.0024) * 0.28
		+ ring_line(p_tr, 0.16, 0.0018) * 0.18;

	// Delicate constellation lines on upper-right (matching reference mockup)
	float c_line = 0.0;
	c_line += smoothstep(0.0026, 0.0005, seg_dist(uv, vec2(0.74, 0.12), vec2(0.86, 0.17)));
	c_line += smoothstep(0.0026, 0.0005, seg_dist(uv, vec2(0.86, 0.17), vec2(0.82, 0.26)));
	c_line += smoothstep(0.0026, 0.0005, seg_dist(uv, vec2(0.82, 0.26), vec2(0.92, 0.31)));
	c_line += smoothstep(0.0026, 0.0005, seg_dist(uv, vec2(0.10, 0.34), vec2(0.20, 0.40)));
	float c_dots = 0.0;
	c_dots += smoothstep(0.008, 0.001, length((uv - vec2(0.74, 0.12)) * vec2(0.68, 1.0)));
	c_dots += smoothstep(0.008, 0.001, length((uv - vec2(0.86, 0.17)) * vec2(0.68, 1.0)));
	c_dots += smoothstep(0.008, 0.001, length((uv - vec2(0.82, 0.26)) * vec2(0.68, 1.0)));
	c_dots += smoothstep(0.008, 0.001, length((uv - vec2(0.92, 0.31)) * vec2(0.68, 1.0)));

	col += gold_color.rgb * (rings_tl + rings_tr + spoke_tl * 0.11);
	col += star_tint.rgb * (c_line * 0.22 + c_dots * 0.65);

	// Rich twinkling stardust field
	vec2 sg = floor(uv * vec2(46.0, 64.0));
	vec2 sf = fract(uv * vec2(46.0, 64.0)) - 0.5;
	float h = hash21(sg);
	if (h > 0.960) {
		float d = length(sf);
		float star = smoothstep(0.26, 0.02, d);
		float twinkle = 0.65 + 0.35 * sin(TIME * 1.5 + h * 42.0);
		vec3 sc = mix(star_tint.rgb, gold_color.rgb, fract(h * 17.3));
		col += sc * star * twinkle * 0.66 * (1.0 - smoothstep(0.60, 0.92, uv.y));
	}

	// Luminous warm golden aura radiating upward from the rune stone pedestal
	float ped_core = exp(-length((uv - vec2(0.50, 0.66)) * vec2(2.2, 3.6)) * 2.2);
	float ped_beam = exp(-pow((uv.x - 0.50) * 4.2, 2.0)) * smoothstep(0.74, 0.54, uv.y) * smoothstep(0.30, 0.64, uv.y);
	col += gold_color.rgb * (ped_core * 0.30 + ped_beam * 0.14);

	// Gentle edge vignette
	float vig = smoothstep(0.98, 0.24, length((uv - 0.5) * vec2(1.12, 1.02)));
	col *= mix(0.74, 1.0, vig);

	COLOR = vec4(col, 0.96);
}
