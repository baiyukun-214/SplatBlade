shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// Soft drifting volumetric-style twilight river mist ribbons over the gorge
uniform vec3 mist_color : source_color = vec3(0.34, 0.29, 0.42);
uniform vec3 warm_tint : source_color = vec3(0.72, 0.48, 0.42);
uniform float opacity = 0.24;
uniform float drift_speed = 0.028;
uniform float noise_scale = 3.2;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p = p * 2.05 + vec2(11.3, 27.9);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * drift_speed;
	float n1 = fbm(vec2(uv.x * noise_scale + t, uv.y * 2.4));
	float n2 = fbm(vec2(uv.x * noise_scale * 1.8 - t * 0.65, uv.y * 3.8 + 4.1));
	float wisp = smoothstep(0.28, 0.78, n1 * 0.62 + n2 * 0.38);

	// Soft feathering on all 4 edges so mist ribbons never show hard quad borders
	float edge_x = smoothstep(0.0, 0.22, uv.x) * smoothstep(1.0, 0.78, uv.x);
	float edge_y = smoothstep(0.0, 0.36, uv.y) * smoothstep(1.0, 0.30, uv.y);

	vec3 col = mix(mist_color, warm_tint, smoothstep(0.35, 0.78, uv.x) * 0.32);
	ALBEDO = col;
	ALPHA = wisp * edge_x * edge_y * opacity;
}
