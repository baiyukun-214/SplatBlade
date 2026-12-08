shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.32, 0.42, 0.20);
uniform vec3 tip_color : source_color = vec3(0.72, 0.60, 0.26);
uniform float sway_strength = 0.16;
uniform float sway_speed = 1.8;

void vertex() {
	float height_factor = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * sway_speed + world_pos.x * 0.7 + world_pos.z * 0.5);
	VERTEX.x += gust * sway_strength * height_factor * height_factor;
	VERTEX.z += cos(TIME * sway_speed * 0.8 + world_pos.z * 0.6) * sway_strength * 0.5 * height_factor * height_factor;
}

void fragment() {
	vec3 col = mix(base_color, tip_color, clamp(1.0 - UV.y, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = 0.82;
	SPECULAR = 0.18;
}
