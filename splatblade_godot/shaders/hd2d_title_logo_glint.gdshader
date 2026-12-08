shader_type canvas_item;

uniform vec4 glint_color : source_color = vec4(1.0, 0.92, 0.68, 1.0);
uniform float speed = 0.55;
uniform float band_width = 0.14;
uniform float intensity = 0.65;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float sweep = fract(TIME * speed) * 2.2 - 0.6;
	float diag = UV.x * 0.85 + UV.y * 0.35;
	float band = smoothstep(sweep - band_width, sweep, diag) * (1.0 - smoothstep(sweep, sweep + band_width, diag));
	vec3 col = mix(tex.rgb, glint_color.rgb, band * intensity);
	COLOR = vec4(col, tex.a);
}
