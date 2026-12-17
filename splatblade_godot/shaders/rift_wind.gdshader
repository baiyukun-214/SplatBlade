shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color;
uniform float strength;
void fragment() {
	float u = UV.x;
	float y = UV.y - .5;
	float bend = sin(u * 5.4) * .17;
	float tail = smoothstep(0., .74, u);
	float core = abs(y - bend);
	float line = 1. - smoothstep(.035, .079, core / (.33 + tail));
	float thread = 1. - smoothstep(.014, .03, abs(y - bend * .67 - .18 * (1. - u)));
	float tip = 1. - smoothstep(.018,.06,abs(abs(y-bend) - max(0.,.94-u)*1.9));
	float arrow = tip * smoothstep(.815,.89,u) * (1. - smoothstep(.94,.97,u));
	ALBEDO = tint.rgb * (1. + .46 * line);
	ALPHA = strength * max(arrow, tail * (line + .44 * thread)) * (1. - smoothstep(.94,.98,u));
}
