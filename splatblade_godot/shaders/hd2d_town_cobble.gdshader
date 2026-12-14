shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D cobble_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cobble_uv_scale = 0.56;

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
	vec2 uv_fine = wp * cobble_uv_scale;
	vec2 uv_macro = wp * 0.14;

	vec3 tex_col = texture(cobble_albedo, uv_fine).rgb;
	vec3 tex_nrm = texture(cobble_normal, uv_fine).rgb;

	// Preserve weathered cobblestone masonry texture while avoiding harsh pitch-black grids
	float lum = dot(tex_col, vec3(0.299, 0.587, 0.114));
	float soft_lum = mix(0.46, 0.94, smoothstep(0.26, 0.72, lum));

	float dust = value_noise(uv_macro * 2.1);
	float grime = value_noise(wp * 0.65 + vec2(7.3, 2.9));
	float stone_grain = value_noise(wp * 3.8);

	// Grounded cool slate-taupe palette (never chalky white, lets warm lanterns & hero silhouettes pop)
	vec3 cool_stone_a = vec3(0.33, 0.35, 0.39);
	vec3 cool_stone_b = vec3(0.41, 0.42, 0.45);
	vec3 base_stone = mix(cool_stone_a, cool_stone_b, dust) * soft_lum;
	base_stone *= mix(0.90, 1.07, grime) * mix(0.95, 1.05, stone_grain);

	// Soot collects around the hearth and along the ore tramway.
	float yard = 1.0 - smoothstep(6.0, 12.0, length(wp * vec2(0.8, 1.0)));
	float soot = (1.0 - smoothstep(0.32, 1.35, abs(wp.y + 1.36))) * yard;
	ALBEDO = base_stone * mix(vec3(0.70), vec3(0.35, 0.44, 0.52), yard) * (1.0 - 0.40 * soot);
	NORMAL_MAP = tex_nrm;
	NORMAL_MAP_DEPTH = 0.52;
	ROUGHNESS = clamp(0.85 + grime * 0.06, 0.82, 0.92);
	METALLIC = 0.0;
	SPECULAR = 0.22;
}
