shader_type canvas_item;

// Commercial Dark-Gold Astrolabe Velvet Backdrop for PartyMenuOverlay
// Renders a rich twilight-obsidian radial gradient, faint rotating celestial
// astrolabe rings & degree ticks, subtle star-dust shimmer, and warm gilt vignette.

uniform vec4 center_color : source_color = vec4(0.085, 0.095, 0.165, 0.96);
uniform vec4 edge_color : source_color = vec4(0.028, 0.030, 0.058, 0.98);
uniform vec4 gold_color : source_color = vec4(0.92, 0.76, 0.44, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// 1. Deep velvet-indigo radial gradient with warm top-center spotlight
	vec2 centered = (uv - vec2(0.5, 0.42)) * vec2(1.45, 1.0);
	float d = length(centered);
	vec4 col = mix(center_color, edge_color, smoothstep(0.08, 0.95, d));

	// Subtle warm amber top-header glow
	float top_glow = exp(-pow((uv.x - 0.5) * 2.2, 2.0)) * exp(-uv.y * 5.0);
	col.rgb += gold_color.rgb * top_glow * 0.075;

	// 2. Delicate rotating celestial astrolabe filigree watermark
	vec2 ap = (uv - vec2(0.50, 0.52)) * vec2(1.77, 1.0);
	float r = length(ap);
	float ang = atan(ap.y, ap.x);

	float ring_outer = exp(-pow((r - 0.56) / 0.0022, 2.0));
	float ring_mid = exp(-pow((r - 0.42) / 0.0018, 2.0));
	float ring_inner = exp(-pow((r - 0.24) / 0.0016, 2.0));
	float ticks = smoothstep(0.86, 0.98, cos(ang * 36.0 + t * 0.05)) * exp(-pow((r - 0.53) / 0.016, 2.0));
	float spokes = smoothstep(0.996, 1.0, abs(cos(ang * 4.0 - t * 0.025))) * smoothstep(0.22, 0.28, r) * smoothstep(0.58, 0.52, r);
	float astrolabe = (ring_outer * 0.42 + ring_mid * 0.32 + ring_inner * 0.24 + ticks * 0.28 + spokes * 0.22);
	col.rgb += gold_color.rgb * astrolabe * 0.14;

	// 3. Subtle floating twilight stardust motes
	vec2 sg = floor(uv * vec2(96.0, 54.0));
	vec2 sl = fract(uv * vec2(96.0, 54.0)) - 0.5;
	float sr = hash21(sg);
	if (sr > 0.984) {
		float star = smoothstep(0.26, 0.02, length(sl));
		float tw = 0.5 + 0.5 * sin(t * (1.8 + sr * 3.0) + sr * 50.0);
		col.rgb += gold_color.rgb * star * tw * 0.16;
	}

	// 4. Soft inner border vignette
	float border_d = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float inner_bevel = smoothstep(0.022, 0.0, border_d);
	col.rgb += gold_color.rgb * inner_bevel * 0.06;

	COLOR = col;
}
