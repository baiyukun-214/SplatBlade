shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// U follows the arc from the furnace to the broken crown.
void fragment() {
	float s = UV.x;
	float bead = pow(0.5 + 0.5 * cos(6.2831853 * (s * 5.0 - TIME * 1.85)), 6.0);
	float edge = abs(UV.y * 2.0 - 1.0);
	float line = 1.0 - smoothstep(0.04, 0.23, edge);
	float plume = (1.0 - smoothstep(0.1, 1.0, edge)) * (0.24 + bead);
	ALBEDO = mix(vec3(1.5, 0.04, 0.16), vec3(2.1, 1.2, 0.45), bead * line);
	ALPHA = (line * 0.62 + plume * 0.48) * smoothstep(0.0, 0.08, s) * (1.0 - smoothstep(0.95, 1.0, s));
}
