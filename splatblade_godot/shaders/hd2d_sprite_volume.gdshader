shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform float frame_count = 1.0;
uniform float current_frame = 0.0;
uniform vec3 rim_color : source_color = vec3(1.0, 0.84, 0.56);
uniform float rim_strength = 0.20;
uniform float normal_bend = 0.30;
uniform float stride_lean = 0.0;
uniform float tilt_follow = 0.72;
uniform float hit_flash = 0.0;
// Tactics: the unit already acted this phase and is greyed out on the board.
uniform float spent_dim = 0.0;
// Opt-in presentation for the stepped mine. All other scenes use the defaults.
uniform bool shaft_light = false;
uniform float mine_light = 0.0;
uniform float ledge_clearance = 0.0;
uniform float cinder_fade = 0.0;

void vertex() {
	// Anchor the stride at the soles before camera-facing alignment.
	VERTEX.x += stride_lean * max(VERTEX.y + 0.70, 0.0);
	// Route A HD-2D tilted billboard (Octopath Traveler II / Triangle Strategy style)
	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 tilted_up = normalize(mix(vec3(0.0, 1.0, 0.0), cam_up, tilt_follow));
	vec3 tilted_fwd = normalize(cross(cam_right, tilted_up));
	tilted_up = normalize(cross(tilted_fwd, cam_right));

	mat4 basis_mat = mat4(
		vec4(cam_right, 0.0),
		vec4(tilted_up, 0.0),
		vec4(tilted_fwd, 0.0),
		MODEL_MATRIX[3]
	);
	mat4 modified_model_view = VIEW_MATRIX * basis_mat;
	modified_model_view[0] *= length(MODEL_MATRIX[0].xyz);
	modified_model_view[1] *= length(MODEL_MATRIX[1].xyz);
	modified_model_view[2] *= length(MODEL_MATRIX[2].xyz);
	// Move the sprite slightly towards the eye along its own camera rays.
	// Preserve its projected size and foot position, even while orbiting.
	if (ledge_clearance > 0.0 && PROJECTION_MATRIX[3].w == 0.0) {
		float k = 1.0 - ledge_clearance / max(3.0, -modified_model_view[3].z);
		for (int i = 0; i < 4; i++) {
			modified_model_view[i].xyz *= k;
		}
	}
	MODELVIEW_MATRIX = modified_model_view;
}

void fragment() {
	vec4 tex = texture(sprite_tex, UV);
	if (tex.a < 0.5) {
		discard;
	}

	float local_u = fract(UV.x * max(frame_count, 1.0));
	float local_v = UV.y;

	// Cylindrical view-space normal bending for subtle 3D volumetric shading
	vec2 centered = vec2((local_u - 0.5) * 2.0, (0.5 - local_v) * 2.0);
	vec3 bent_normal = normalize(vec3(centered.x * normal_bend, centered.y * (normal_bend * 0.65), 1.0));
	NORMAL = normalize(mix(NORMAL, bent_normal, 0.48));

	// Gentle Route A grounding AO + soft sky-to-ground hemisphere bounce for sculptural HD-2D presence
	float vertical_ao = mix(1.05, 0.89, smoothstep(0.24, 0.98, local_v));
	vec3 sky_bounce = mix(vec3(0.97, 0.99, 1.04), vec3(1.03, 0.98, 0.93), smoothstep(0.15, 0.88, local_v));
	vec3 base_col = tex.rgb * vertical_ao * sky_bounce;

	// Restrained sunlit upper rim highlight (preserves 1px dark pixel ink outlines on 80px grid)
	vec2 tex_size = vec2(textureSize(sprite_tex, 0));
	vec2 px = vec2(1.0) / max(tex_size, vec2(1.0));
	float a_up = texture(sprite_tex, UV + vec2(0.0, -px.y)).a;
	float a_right = texture(sprite_tex, UV + vec2(px.x, 0.0)).a;
	float a_left = texture(sprite_tex, UV + vec2(-px.x, 0.0)).a;
	float edge_mask = clamp((1.0 - a_up) * 0.76 + (1.0 - a_right) * 0.56 + (1.0 - a_left) * 0.28, 0.0, 1.0);
	float top_bias = smoothstep(0.92, 0.12, local_v);

	float f = clamp(hit_flash, 0.0, 1.0);
	float tex_luma = dot(base_col, vec3(0.299, 0.587, 0.114));
	float flash_detail_mask = mix(0.22, 0.92, smoothstep(0.08, 0.55, tex_luma)) + edge_mask * 0.45;
	vec3 final_albedo = mix(base_col, max(base_col, vec3(0.92, 0.88, 0.80)), f * 0.48);
	float spent = clamp(spent_dim, 0.0, 1.0);
	final_albedo = mix(final_albedo, mix(vec3(dot(final_albedo, vec3(0.299, 0.587, 0.114))), final_albedo, 0.42) * 0.60 + vec3(0.03, 0.045, 0.085), spent);
	vec3 rim_em = rim_color * edge_mask * top_bias * (rim_strength * 1.15);
	vec3 flash_em = vec3(1.0, 0.94, 0.82) * f * clamp(flash_detail_mask, 0.0, 1.15) * 0.46;

	vec3 cinders = vec3(0.0);
	if (cinder_fade > 0.0) {
		vec2 block = floor(vec2(local_u, local_v) * 44.0);
		float noise = fract(sin(dot(block, vec2(17.17, 43.31))) * 2048.0);
		float front = local_v * 0.68 + noise * 0.32 - cinder_fade;
		if (front <= 0.0) { discard; }
		cinders = vec3(2.2, 0.66, 0.1) * (1.0 - smoothstep(0.0, 0.085, front));
	}
	if (shaft_light) {
		// Cool overhead shaft light, reflected copper at the boots. Keep the
		// original sprite's dark ink intact rather than outlining every pixel.
		float lit = smoothstep(0.018,0.2,tex_luma);
		float crown = 1.0 - smoothstep(0.14,0.64,local_v);
		rim_em *= 0.25 + 0.75 * lit;
		rim_em += vec3(0.17,0.36,0.48) * crown * edge_mask * lit;
		final_albedo *= mix(vec3(0.90,0.73,0.67),vec3(0.87,1.01,1.13),1.0 - smoothstep(0.52,0.98,local_v));
		final_albedo *= 1.0 - 0.27 * smoothstep(0.7,0.94,local_v);
	}
	ALBEDO = final_albedo;
	ROUGHNESS = 0.76;
	SPECULAR = 0.24;
	EMISSION = rim_em + flash_em + base_col * mine_light + cinders;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
