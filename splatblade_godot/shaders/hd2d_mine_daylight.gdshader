shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// A sheet of dusty light across the rear gallery, behind the playable tiles.
void fragment() {
	float width = mix(0.22, 0.49, UV.y);
	float across = (UV.x - 0.5) / width;
	float edge = 1.0 - smoothstep(0.24, 1.0, abs(across));
	float falloff = smoothstep(0.0, 0.15, UV.y) * (1.0 - smoothstep(0.24, 1.0, UV.y));
	float ribbons = 0.7 + 0.18 * sin(13.0 * across + TIME * 0.28)
		+ 0.08 * sin(27.0 * across - TIME * 0.36);
	ALBEDO = vec3(0.30, 0.68, 0.79);
	ALPHA = edge * falloff * ribbons * 0.34 * abs(dot(NORMAL, VIEW));
}
