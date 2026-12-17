shader_type canvas_item;

// Never's End inspired 3D-world pixel-grid snapping + luminous split-toning + smooth perceptual color steps.
// Lives on CanvasLayer(layer=0): runs AFTER all 3D geometry, flames, particles & sprites, BEFORE crisp HUD layers.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;

uniform float pixel_scale : hint_range(1.0, 6.0) = 3.0;
uniform float color_steps : hint_range(6.0, 24.0) = 11.5;
uniform float quantize_mix : hint_range(0.0, 1.0) = 0.44;
uniform float saturation_scale : hint_range(0.7, 1.2) = 0.96;
uniform float contrast_boost : hint_range(0.9, 1.2) = 1.04;
uniform float shadow_lift : hint_range(0.0, 0.15) = 0.034;
uniform vec3 shadow_tint : source_color = vec3(0.14, 0.19, 0.34);
uniform vec3 warm_tint : source_color = vec3(1.05, 0.98, 0.88);

void fragment() {
	vec2 vp_size = vec2(1.0) / SCREEN_PIXEL_SIZE;
	vec2 v_res = max(floor(vp_size / max(pixel_scale, 1.0)), vec2(1.0));
	vec2 v_coord = floor(SCREEN_UV * v_res);
	vec2 snap_uv = (v_coord + vec2(0.5)) / v_res;

	vec3 col = texture(screen_tex, snap_uv).rgb;

	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float glow_mask = smoothstep(0.68, 0.96, luma);

	col = mix(vec3(luma), col, mix(saturation_scale, 1.08, glow_mask));

	float sh_w = (1.0 - smoothstep(0.02, 0.38, luma));
	col = col + shadow_tint * (sh_w * shadow_lift * 2.2);

	float hi_w = smoothstep(0.35, 0.88, luma) * 0.18;
	col = mix(col, col * warm_tint, hi_w);

	float p_luma = pow(max(dot(col, vec3(0.299, 0.587, 0.114)), 0.0001), 0.72);
	float q_p = floor(p_luma * color_steps + 0.5) / color_steps;
	float target_luma = pow(max(q_p, 0.0001), 1.0 / 0.72);
	float cur_luma = max(dot(col, vec3(0.299, 0.587, 0.114)), 0.0001);
	float blended_luma = mix(cur_luma, target_luma, quantize_mix * (1.0 - glow_mask * 0.85));
	col *= (blended_luma / cur_luma);

	col = (col - 0.5) * contrast_boost + 0.5;

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
