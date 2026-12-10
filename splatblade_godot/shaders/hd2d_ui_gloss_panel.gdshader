shader_type canvas_item;

// Commercial JRPG beveled metallic gradient panel / pill button shader
uniform vec4 col_top : source_color = vec4(0.14, 0.18, 0.27, 0.95);
uniform vec4 col_bot : source_color = vec4(0.06, 0.08, 0.14, 0.96);
uniform vec4 col_right : source_color = vec4(0.08, 0.10, 0.16, 0.95);
uniform float horizontal_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec4 gloss_tint : source_color = vec4(1.0, 0.94, 0.78, 0.22);
uniform float gloss_strength : hint_range(0.0, 1.0) = 0.26;
uniform float inner_vignette : hint_range(0.0, 1.0) = 0.24;

void fragment() {
	vec2 uv = UV;
	vec4 v_grad = mix(col_top, col_bot, smoothstep(0.0, 1.0, uv.y));
	vec4 base = mix(v_grad, col_right, smoothstep(0.25, 1.0, uv.x) * horizontal_mix);

	// Soft upper specular sheen (like glazed enamel / burnished metal)
	float top_sheen = exp(-uv.y * 5.2) * gloss_strength;
	// Delicate center-top spotlight
	float spot = exp(-pow((uv.x - 0.5) * 1.9, 2.0)) * exp(-uv.y * 3.0) * gloss_strength * 0.55;
	// Top 1.5% crisp specular highlight hairline
	float hairline = smoothstep(0.045, 0.0, uv.y) * gloss_strength * 0.75;

	// Subtle bottom bevel shadow for 3D depth
	float bot_shade = smoothstep(0.76, 1.0, uv.y) * inner_vignette;
	float edge_shade = smoothstep(0.45, 0.98, abs(uv.x - 0.5) * 2.0) * inner_vignette * 0.45;

	vec3 rgb = base.rgb;
	rgb += gloss_tint.rgb * (top_sheen + spot + hairline);
	rgb *= (1.0 - bot_shade - edge_shade);

	COLOR = vec4(rgb, base.a);
}
