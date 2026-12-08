shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec3 crack_glow_color : source_color = vec3(1.0, 0.55, 0.16);
uniform vec3 char_color : source_color = vec3(0.05, 0.04, 0.07);
uniform float intensity = 1.0;
uniform float fade = 1.0;
uniform float pixel_snap = 48.0;
uniform float seed_offset = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7) + seed_offset);
	p += dot(p, p + 34.2);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = floor(UV * pixel_snap) / pixel_snap;
	vec2 p = (uv - vec2(0.5)) * 2.0;
	float r = length(p);
	float angle = atan(p.y, p.x);

	// 7 jagged radial fissure branches
	float branch_freq = 7.0;
	float sector = floor((angle + 3.1415926) / (6.2831853 / branch_freq));
	float jitter = (hash21(vec2(floor(r * 10.0), sector)) - 0.5) * 0.42;
	float spoke = abs(sin((angle + jitter) * branch_freq * 0.5));

	// Crack width tapers outward from center
	float crack_mask = 1.0 - smoothstep(0.04, 0.17 * (1.0 - r * 0.55), spoke);
	float inner_glow = 1.0 - smoothstep(0.01, 0.08 * (1.0 - r * 0.5), spoke);

	// Center impact crater ring + radial falloff
	float crater = 1.0 - smoothstep(0.10, 0.36, r);
	float radial_mask = 1.0 - smoothstep(0.45, 0.96, r);

	float total_crack = clamp((crack_mask + crater * 0.65) * radial_mask, 0.0, 1.0);
	float glow_mask = clamp((inner_glow + crater * 0.45) * radial_mask, 0.0, 1.0);

	vec3 col = mix(char_color, crack_glow_color * (1.6 * intensity), glow_mask);
	float alpha = clamp(total_crack * 0.92 * fade, 0.0, 1.0);

	if (alpha < 0.04) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
