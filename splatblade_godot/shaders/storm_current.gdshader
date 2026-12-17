shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// UV.x follows the bolt, UV.y measures the width. The current only sweeps
// forward once. No on/off flicker or per-segment lights for secondary jumps.
uniform float head = 0.0;
uniform vec3 glow : source_color = vec3(0.26,0.67,1.0);
void fragment() {
	float tail = head - UV.x;
	float d = abs(UV.y * 2.0 - 1.0);
	float pulse = 1.0 - smoothstep(0.0,0.14,abs(tail));
	float width = 0.082 + 0.105 * pulse;
	float core = 1.0 - smoothstep(width, width+0.083, d);
	float halo = (1.0-d)*(1.0-d);
	float wake = smoothstep(-0.045,0.02,tail) * (1.0-smoothstep(0.20,1.20,tail));
	ALBEDO = glow * (1.42*halo + 0.75*core) + vec3(0.74,1.18,1.48)*core
		+ vec3(0.66,0.86,1.0)*pulse*halo;
	ALPHA = wake;
}
