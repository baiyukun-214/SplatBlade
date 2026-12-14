shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;

uniform sampler2D mountain : source_color, repeat_disable, filter_linear_mipmap;
varying vec3 view_ray;

void vertex() {
	view_ray = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

void fragment() {
	vec3 ray = normalize(view_ray);
	float angle = atan(ray.x, -ray.z);
	// Wrap the mountain ridge from the chapter painting around the real bay.
	// Only sample the snow peaks west of the observatory, above the village.
	float u = 0.025 + 0.526 * abs(fract(angle / 2.0944 + .27) * 2.0 - 1.0);
	float v = 0.226 - ray.y * 1.55;
	vec3 ridge = texture(mountain, vec2(u, clamp(v, .001, .485))).rgb;
	vec3 sky = mix(vec3(.015,.03,.105), ridge * vec3(.66,.82,1.02), smoothstep(-.11, .04, v));
	float phase = angle * 6. + TIME * .122;
	float arc = .072 + .036 * sin(phase) + .012 * sin(phase * 2.7);
	float t = ray.y - arc;
	float curtain = smoothstep(-.015, .008, t) * exp(-max(t, 0.) * 14.);
	float threads = .64 + .21 * sin(phase * 11. + ray.y * 9.) + .15 * sin(angle * 452. + TIME * .55);
	sky += vec3(.055,.56,.42) * curtain * threads;
	ALBEDO = mix(sky, vec3(.16,.32,.49), .42 * smoothstep(.37,.49,v));
}
