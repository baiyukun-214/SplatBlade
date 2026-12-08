shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 shadow_color : source_color = vec4(0.07, 0.04, 0.10, 0.54);

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	// Slightly wider oval matching character stance
	centered.y *= 1.35;
	float dist = length(centered);
	float alpha = (1.0 - smoothstep(0.18, 0.95, dist)) * shadow_color.a;
	ALBEDO = shadow_color.rgb;
	ALPHA = alpha;
}
