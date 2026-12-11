shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

varying float height;
void vertex() {
	height = UV.y;
	float sway = sin(TIME * 5.1 + UV.x) + 0.44 * sin(TIME * 8.7 - UV.x);
	VERTEX.x += height * height * (0.065 + 0.047 * sway);
	VERTEX.z += height * height * sin(TIME * 7.0 + UV.x) * 0.055;
	VERTEX.y += height * height * sin(TIME * 6.2 + UV.x) * 0.064;
}
void fragment() {
	vec3 foot = vec3(1.0, 0.75, 0.29);
	vec3 tip = vec3(0.96, 0.18, 0.024);
	ALBEDO = mix(foot, tip, smoothstep(0.08, 0.93, height)) * 1.65;
}
