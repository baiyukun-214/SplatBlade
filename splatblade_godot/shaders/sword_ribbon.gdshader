shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 tint : source_color;
uniform float fade = 1.0;
void fragment() {
	// Fine hot edge, broad translucent wake and two detached filaments.
	float falloff = sin(UV.x * PI);
	float d = UV.y + 0.012 * sin(31.0 * UV.x);
	float core = 1.0 - smoothstep(0.024, 0.10, abs(d - 0.12));
	float wake = pow(max(0.0, 1.0 - d), 3.0);
	float lines = 1.0 - smoothstep(0.005, 0.021, min(abs(d - 0.59), abs(d - 0.91)));
	ALBEDO = tint * (1.9 * wake + 0.82 * lines) + vec3(1.65,1.65,1.38) * core;
	ALPHA = fade * smoothstep(0.0, 0.34, falloff);
}
