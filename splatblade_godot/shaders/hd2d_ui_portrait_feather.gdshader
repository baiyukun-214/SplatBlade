shader_type canvas_item;

// Smoothly feathers the bottom edge of half-body hero portraits so they blend
// organically into the glowing rune pedestal & starry mist without a hard cut line.
uniform float fade_start : hint_range(0.4, 0.95) = 0.68;
uniform float fade_end : hint_range(0.5, 1.0) = 0.96;
uniform float warm_rim : hint_range(0.0, 0.4) = 0.08;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float v_mask = 1.0 - smoothstep(fade_start, fade_end, UV.y);
	// Slight side softness near very bottom corners to blend cloak edges
	float side_d = min(UV.x, 1.0 - UV.x);
	float side_soft = mix(1.0, smoothstep(0.0, 0.14, side_d), smoothstep(fade_start - 0.08, fade_end, UV.y));
	float a = tex.a * v_mask * side_soft;

	// Subtle warm golden uplight from the rune pedestal beneath the portrait
	float uplight = smoothstep(0.42, 0.92, UV.y) * (1.0 - smoothstep(0.86, 1.0, UV.y));
	vec3 rgb = tex.rgb + vec3(1.0, 0.84, 0.46) * uplight * warm_rim * tex.a;
	COLOR = vec4(rgb, a) * COLOR;
}
