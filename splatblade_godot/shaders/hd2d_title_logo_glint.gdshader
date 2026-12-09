shader_type canvas_item;

uniform vec4 glint_color : source_color = vec4(1.0, 0.96, 0.80, 1.0);
uniform float cycle_seconds = 4.8;
uniform float sweep_fraction = 0.28;
uniform float band_width = 0.11;
uniform float intensity = 0.58;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float phase = fract(TIME / max(cycle_seconds, 0.5));
	float band = 0.0;
	if (phase < sweep_fraction) {
		float progress = phase / sweep_fraction;
		float sweep = progress * 1.75 - 0.35;
		float diag = UV.x * 0.88 + UV.y * 0.26;
		band = smoothstep(sweep - band_width, sweep, diag) * (1.0 - smoothstep(sweep, sweep + band_width, diag));
	}
	vec3 col = mix(tex.rgb, glint_color.rgb, band * intensity * tex.a);
	COLOR = vec4(col, tex.a);
}
