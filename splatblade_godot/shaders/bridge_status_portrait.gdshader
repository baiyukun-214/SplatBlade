shader_type canvas_item;
render_mode unshaded;

// Crop the live actor texture to the medallion. Hair can extend above the rim.
uniform vec4 source_uv = vec4(0.0, 0.0, 1.0, 1.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 position = UV * vec2(198.0, 179.0);
	float disk = 1.0 - smoothstep(72.0, 73.0, distance(position, vec2(100.0, 105.0)));
	float hair = step(62.0, position.x) * step(position.x, 143.0) * step(position.y, 79.0);
	vec4 portrait = texture(TEXTURE, source_uv.xy + UV * source_uv.zw);
	COLOR = vec4(portrait.rgb, portrait.a * max(disk, hair)) * tint;
}
