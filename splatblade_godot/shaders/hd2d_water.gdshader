shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.20, 0.36, 0.44);
uniform vec3 deep_color : source_color = vec3(0.07, 0.14, 0.24);
uniform vec3 sunset_glint_color : source_color = vec3(1.0, 0.70, 0.36);
uniform vec3 foam_color : source_color = vec3(0.96, 0.90, 0.80);
uniform float wave_speed = 0.55;
uniform float wave_scale = 5.5;
uniform float pixel_snap = 180.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	float t = TIME * wave_speed;
	float ripple = sin(VERTEX.x * 0.9 + t * 2.0) * 0.028 + cos(VERTEX.z * 1.4 - t * 1.6) * 0.024;
	VERTEX.y += ripple;
}

void fragment() {
	// Elongated horizontal flow UVs for natural river current
	vec2 flow_uv = vec2(UV.x * 1.6, UV.y * 0.75);
	vec2 snapped_uv = floor(flow_uv * pixel_snap) / pixel_snap;
	float t = TIME * wave_speed;

	float n1 = noise(snapped_uv * wave_scale * 3.2 + vec2(t * 1.15, t * 0.25));
	float n2 = noise(snapped_uv * wave_scale * 6.8 - vec2(t * 0.75, -t * 0.45));
	float streak = noise(vec2(snapped_uv.x * 14.0 + t * 1.4, snapped_uv.y * 42.0));
	float combined = n1 * 0.45 + n2 * 0.35 + streak * 0.20;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);
	vec3 base_col = mix(deep_color, shallow_color, smoothstep(0.28, 0.76, combined));

	// Fine shimmering sunset highlights on river ripples
	float sparkle = smoothstep(0.70, 0.84, combined) * (0.35 + 0.65 * fresnel);
	vec3 final_col = mix(base_col, sunset_glint_color, fresnel * 0.48 + sparkle * 0.72);

	// Delicate current foam lines
	float foam = smoothstep(0.83, 0.92, n1 * 0.55 + streak * 0.45);
	final_col = mix(final_col, foam_color, foam * 0.38);

	ALBEDO = final_col;
	ROUGHNESS = mix(0.16, 0.05, fresnel);
	METALLIC = 0.14;
	SPECULAR = 0.90;
	EMISSION = sunset_glint_color * sparkle * 0.42;
}
