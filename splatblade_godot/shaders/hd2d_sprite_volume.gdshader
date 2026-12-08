shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform float frame_count = 1.0;
uniform float current_frame = 0.0;
uniform vec3 rim_color : source_color = vec3(1.0, 0.78, 0.44);
uniform float rim_strength = 0.42;
uniform float normal_bend = 0.28;

void vertex() {
	// Y-axis cylindrical billboard preserving node scale
	mat4 modified_model_view = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0],
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z, 0.0),
		MODEL_MATRIX[3]
	);
	modified_model_view[0] *= length(MODEL_MATRIX[0].xyz);
	modified_model_view[1] *= length(MODEL_MATRIX[1].xyz);
	modified_model_view[2] *= length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = modified_model_view;
}

void fragment() {
	vec4 tex = texture(sprite_tex, UV);
	if (tex.a < 0.5) {
		discard;
	}

	// Local UV within the active animation frame (0..1)
	float local_u = fract(UV.x * max(frame_count, 1.0));
	float local_v = UV.y;

	// Soft cylindrical view-space normal wrap so sunset & lantern lights wrap smoothly
	vec2 centered = vec2((local_u - 0.5) * 2.0, (0.5 - local_v) * 2.0);
	vec3 bent_normal = normalize(vec3(centered.x * normal_bend, centered.y * (normal_bend * 0.6), 1.0));
	NORMAL = normalize(mix(NORMAL, bent_normal, 0.45));

	// Delicate golden sunset rim light along the upper-right silhouette edge
	vec2 tex_size = vec2(textureSize(sprite_tex, 0));
	vec2 px = vec2(1.0) / max(tex_size, vec2(1.0));
	float a_up = texture(sprite_tex, UV + vec2(0.0, -px.y * 1.5)).a;
	float a_right = texture(sprite_tex, UV + vec2(px.x * 1.5, 0.0)).a;
	float edge_mask = clamp((1.0 - a_up) * 0.72 + (1.0 - a_right) * 0.60, 0.0, 1.0);
	float top_bias = smoothstep(0.90, 0.14, local_v);

	ALBEDO = tex.rgb;
	ROUGHNESS = 0.76;
	SPECULAR = 0.22;
	EMISSION = rim_color * edge_mask * top_bias * rim_strength;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
