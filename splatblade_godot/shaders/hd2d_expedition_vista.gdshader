shader_type canvas_item;
render_mode unshaded;

// Dissolve the painted valley into the page. Leave the foreground ridge dark
// enough to seat the pixel actors without a separate box or border.
void fragment() {
	vec2 p = UV;
	vec3 valley = texture(TEXTURE, vec2(p.x, 0.12 + p.y * 0.76)).rgb;
	float ridge = 0.803 + 0.017 * sin(p.x * 11.0) + 0.008 * sin(p.x * 87.0);
	vec3 night = vec3(0.035, 0.080, 0.102);
	vec3 lit = mix(valley * vec3(0.86, 0.87, 0.98), night, smoothstep(ridge - 0.045, ridge, p.y));
	float border = smoothstep(0.0, 0.16, min(p.x, 1.0 - p.x));
	border *= smoothstep(0.0, 0.28, p.y) * (1.0 - smoothstep(0.83, 1.0, p.y));
	COLOR = vec4(lit, 0.87 * border);
}
