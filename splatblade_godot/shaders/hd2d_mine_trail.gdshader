shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 displacement;
uniform vec3 tint : source_color;
uniform float travel = 0.0;
uniform float lift = 0.25;
uniform float span = 0.36;
uniform float width = 0.19;
uniform float fade = 1.0;
uniform bool magic = false;

void vertex() {
	// A subdivided strip follows the path in world space. Keep its width facing
	// the lens, including shots made down the height of the mine.
	float t = UV.x;
	vec3 tangent = displacement + vec3(0.0, lift * 4.0 * (1.0 - 2.0 * t), 0.0);
	vec3 lateral = cross(tangent, INV_VIEW_MATRIX[2].xyz);
	if (dot(lateral, lateral) < 0.00001) { lateral = INV_VIEW_MATRIX[0].xyz; }
	VERTEX = displacement * t + vec3(0.0, lift * 4.0 * t * (1.0 - t), 0.0);
	VERTEX += normalize(lateral) * (UV.y * 2.0 - 1.0) * width;
}

void fragment() {
	float lag = (travel - UV.x) / span;
	float edge = abs(2.0 * UV.y - 1.0);
	float amount = clamp(1.0 - lag, 0.0, 1.0);
	float head = 1.0 - smoothstep(0.0, 0.125, abs(lag));
	float beam = (1.0 - smoothstep(0.0, 0.04 + amount * 0.19, edge)) * amount;
	float aura = pow(1.0 - edge, 2.5) * amount;
	float sparks = magic ? smoothstep(0.84, 0.99, cos(lag * 21.0 + UV.y * 5.0)) * aura : 0.0;
	ALBEDO = tint * (aura * 1.7 + sparks * 1.4) + vec3(1.5, 1.4, 1.3) * (beam + head * aura);
	ALPHA = fade * (1.0 - smoothstep(0.0, 0.07, -lag));
}
