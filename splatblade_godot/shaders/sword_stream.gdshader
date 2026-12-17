shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 tint : source_color;
uniform float head = 0.0;

void fragment() {
	// Three trails drawn together. Each carries a small four-point travelling spark.
	float x = UV.x;
	float y = abs(UV.y - 0.5) * 2.0;
	float lag = head - x;
	float tail = smoothstep(-0.04,0.03,lag)*(1.0-smoothstep(0.0,0.82,lag));
	float streak = (0.35*pow(1.0-y,3.0)+1.5*(1.0-smoothstep(0.014,0.095,y)))*tail;
	vec2 cross_uv = vec2(abs(lag)*8.0,y);
	float star = 1.0 - smoothstep(0.0,1.0,dot(sqrt(cross_uv),vec2(1.0)));
	ALBEDO = tint * (streak + 2.6*star) + vec3(1.5,1.35,1.1)*star;
	ALPHA = 1.0 - smoothstep(1.0,1.65,head);
}
