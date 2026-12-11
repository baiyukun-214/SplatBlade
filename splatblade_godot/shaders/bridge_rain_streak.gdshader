shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

varying vec3 drop_position;
varying float drop_distance;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 fall_axis = normalize(vec3(-0.31, 1.0, -0.08));
	vec3 across = normalize(cross(fall_axis, CAMERA_POSITION_WORLD - center));
	drop_position = center + (across * VERTEX.x + fall_axis * VERTEX.y) * size;
	drop_distance = distance(center, CAMERA_POSITION_WORLD);
	VERTEX = (VIEW_MATRIX * vec4(drop_position, 1.0)).xyz;
}

void fragment() {
	float floor_y = abs(drop_position.x) < 12.0 && abs(drop_position.z) < 2.8 ? 0.03 : -2.23;
	float end_fade = smoothstep(0.0, 0.18, UV.y) * (1.0 - smoothstep(0.56, 1.0, UV.y));
	float width_fade = 1.0 - smoothstep(0.02, 0.5, abs(UV.x - 0.5));
	float depth_fade = smoothstep(1.6, 5.0, drop_distance) * (1.0 - smoothstep(30.0, 53.0, drop_distance));
	ALBEDO = vec3(0.40, 0.53, 0.65);
	ALPHA = 0.38 * end_fade * width_fade * depth_fade * step(floor_y, drop_position.y);
}
