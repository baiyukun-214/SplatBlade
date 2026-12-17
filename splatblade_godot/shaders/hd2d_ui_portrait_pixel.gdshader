shader_type canvas_item;

// Hi-bit pixel-art stylization for HD character portraits in menu overlays.
// Quantizes UV into crisp square pixels (with 2x2 sub-cell box sampling to preserve
// fine facial lineart) plus gentle Bayer 4x4 ordered dithering so portraits blend
// naturally with HD-2D pixel sprites and bitmap fonts without looking blurry.
uniform float pixel_resolution : hint_range(48.0, 256.0, 1.0) = 104.0;
uniform float color_levels : hint_range(8.0, 64.0, 1.0) = 22.0;
uniform float dither_strength : hint_range(0.0, 0.08, 0.002) = 0.024;

float bayer4(vec2 cell) {
	vec2 p = mod(floor(cell), 4.0);
	vec2 lo = mod(p, 2.0);
	vec2 hi = floor(p * 0.5);
	float b_lo = 2.0 * abs(lo.x - lo.y) + lo.y;
	float b_hi = 2.0 * abs(hi.x - hi.y) + hi.y;
	return ((4.0 * b_lo + b_hi) / 16.0) - 0.5;
}

void fragment() {
	vec2 tex_sz = vec2(textureSize(TEXTURE, 0));
	float aspect = tex_sz.x / max(tex_sz.y, 1.0);
	vec2 grid = vec2(max(16.0, round(pixel_resolution * aspect)), max(16.0, round(pixel_resolution)));
	vec2 cell = floor(UV * grid);

	// 2x2 sub-cell box average inside the quantized cell keeps edges razor-sharp
	// while preventing thin eyes/eyebrows/outlines from dropping out.
	vec2 uv00 = (cell + vec2(0.25, 0.25)) / grid;
	vec2 uv10 = (cell + vec2(0.75, 0.25)) / grid;
	vec2 uv01 = (cell + vec2(0.25, 0.75)) / grid;
	vec2 uv11 = (cell + vec2(0.75, 0.75)) / grid;

	vec4 c00 = texture(TEXTURE, uv00);
	vec4 c10 = texture(TEXTURE, uv10);
	vec4 c01 = texture(TEXTURE, uv01);
	vec4 c11 = texture(TEXTURE, uv11);

	float a_sum = c00.a + c10.a + c01.a + c11.a;
	vec3 rgb = (a_sum > 0.001)
		? (c00.rgb * c00.a + c10.rgb * c10.a + c01.rgb * c01.a + c11.rgb * c11.a) / a_sum
		: vec3(0.0);
	float alpha = smoothstep(0.32, 0.58, a_sum * 0.25);

	// Gentle ordered dithering & color-depth quantization for tactile hi-bit shading
	float d = bayer4(cell) * dither_strength;
	rgb = clamp(floor((rgb + d) * color_levels + 0.5) / color_levels, 0.0, 1.0);

	COLOR = vec4(rgb, alpha) * COLOR;
}
