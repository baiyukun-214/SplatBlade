shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 fill_color : source_color = vec4(0.95, 0.88, 0.72, 0.02);
uniform vec4 border_color : source_color = vec4(0.98, 0.90, 0.68, 0.32);
uniform float border_width = 0.045;
uniform float pulse_speed = 0.0;

void fragment() {
	float edge_x = min(UV.x, 1.0 - UV.x);
	float edge_y = min(UV.y, 1.0 - UV.y);
	float edge = min(edge_x, edge_y);
	float is_border = 1.0 - smoothstep(border_width * 0.6, border_width, edge);

	float pulse = 1.0 + (pulse_speed > 0.01 ? sin(TIME * pulse_speed) * 0.18 : 0.0);
	vec4 col = mix(fill_color, border_color, is_border);
	ALBEDO = col.rgb;
	ALPHA = clamp(col.a * pulse, 0.0, 0.92);
}
