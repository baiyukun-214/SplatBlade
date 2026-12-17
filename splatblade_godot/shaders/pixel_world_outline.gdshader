shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, blend_mix;

// Never's End inspired 1-virtual-pixel silhouette outline & subtle convex rim catchlight.
// Zero screen_tex copy: renders with pure alpha blending at low render_priority so transparent
// flames, smoke, embers, sprites and 3D labels draw cleanly on top.
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

uniform float pixel_scale : hint_range(1.0, 6.0) = 3.0;
uniform float depth_edge_threshold : hint_range(0.05, 1.5) = 0.32;
uniform float dark_outline_strength : hint_range(0.0, 1.0) = 0.50;
uniform float light_highlight_strength : hint_range(0.0, 0.5) = 0.15;
uniform vec3 outline_tint : source_color = vec3(0.06, 0.07, 0.15);
uniform vec3 rim_tint : source_color = vec3(1.0, 0.90, 0.72);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 get_view_pos(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
	vec4 view = inv_proj * vec4(ndc, 1.0);
	return view.xyz / max(view.w, 0.00001);
}

void fragment() {
	vec2 vp_size = VIEWPORT_SIZE;
	vec2 v_res = max(floor(vp_size / max(pixel_scale, 1.0)), vec2(1.0));
	vec2 v_coord = floor(SCREEN_UV * v_res);
	vec2 px_step = 1.0 / v_res;
	vec2 snap_uv = (v_coord + vec2(0.5)) * px_step;

	vec3 pC = get_view_pos(snap_uv, INV_PROJECTION_MATRIX);
	vec3 pL = get_view_pos(clamp(snap_uv + vec2(-px_step.x, 0.0), vec2(0.001), vec2(0.999)), INV_PROJECTION_MATRIX);
	vec3 pR = get_view_pos(clamp(snap_uv + vec2( px_step.x, 0.0), vec2(0.001), vec2(0.999)), INV_PROJECTION_MATRIX);
	vec3 pU = get_view_pos(clamp(snap_uv + vec2(0.0, -px_step.y), vec2(0.001), vec2(0.999)), INV_PROJECTION_MATRIX);
	vec3 pD = get_view_pos(clamp(snap_uv + vec2(0.0,  px_step.y), vec2(0.001), vec2(0.999)), INV_PROJECTION_MATRIX);

	float zC = -pC.z;
	float zL = -pL.z;
	float zR = -pR.z;
	float zU = -pU.z;
	float zD = -pD.z;

	float dist_fade = 1.0 - smoothstep(24.0, 56.0, zC);

	float rel_thresh = depth_edge_threshold * (0.40 + zC * 0.055);
	float d_max = max(max(zL - zC, zR - zC), max(zU - zC, zD - zC));
	float depth_edge = smoothstep(rel_thresh, rel_thresh * 2.2, d_max) * dist_fade;

	float avg_z = 0.25 * (zL + zR + zU + zD);
	float lap = avg_z - zC;
	float ridge_thresh = 0.075 + zC * 0.010;
	float convex_edge = smoothstep(ridge_thresh, ridge_thresh * 2.8, lap) * (1.0 - depth_edge) * dist_fade;

	float dark_a = depth_edge * dark_outline_strength;
	float rim_a = convex_edge * light_highlight_strength;

	if (dark_a >= rim_a) {
		ALBEDO = outline_tint;
		ALPHA = dark_a;
	} else {
		ALBEDO = rim_tint;
		ALPHA = rim_a;
	}
}
