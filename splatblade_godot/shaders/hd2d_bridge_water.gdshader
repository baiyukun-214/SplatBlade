shader_type spatial;
render_mode cull_back, fog_disabled, ambient_light_disabled;

#include "res://shaders/water_ripples.gdshaderinc"
#include "res://shaders/bridge_rain_splashes.gdshaderinc"
#include "res://shaders/bridge_vista_mist.gdshaderinc"

uniform sampler2D vista_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 channel_color : source_color = vec3(0.09, 0.16, 0.22);
uniform vec3 bank_color : source_color = vec3(0.16, 0.24, 0.28);
uniform vec3 sky_color : source_color = vec3(0.25, 0.31, 0.40);
// Radius, center Z, bottom Y and height of the painted cylinder in level space.
uniform vec4 vista_shape;
uniform float vista_arc;

varying vec3 world_pos;
varying float light_visibility;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Intersect the reflected view ray with the same curved painting visible above
// the river. Rays above the painting fade into open sky.
vec3 reflected_vista(vec3 ray, float shoreline) {
	vec2 origin = world_pos.xz - vec2(0.0, vista_shape.y);
	float a = max(dot(ray.xz, ray.xz), 0.0001);
	float b = dot(origin, ray.xz);
	float c = dot(origin, origin) - vista_shape.x * vista_shape.x;
	float travel = max(0.0, (-b + sqrt(max(b * b - a * c, 0.0))) / a);
	vec2 hit = origin + ray.xz * travel;
	float angle = atan(hit.x, -hit.y);
	// Keep the shoreline registered with the matte. Steeper foreground ripples
	// reflect the full sky above it, even when the battle camera crops the vista.
	float sky_weight = smoothstep(0.14, 0.48, ray.y) * (1.0 - shoreline);
	float sky_height = vista_shape.w * mix(vista_framing.y, 1.0, sky_weight);
	float v = 1.0 - (world_pos.y + ray.y * travel - vista_shape.z) / max(sky_height, 0.001);
	vec3 paint = bridge_vista_sample(vista_tex, angle, max(vista_arc, 0.001), clamp(v, 0.0, 1.0), mix(3.2, 1.0, shoreline));
	float visible = smoothstep(-0.12, 0.06, v) * step(1.0, vista_shape.x);
	return mix(sky_color, paint, visible);
}

void fragment() {
	vec2 p = world_pos.xz;
	float radius = length(p - vec2(0.0, vista_shape.y));
	float shoreline = smoothstep(vista_shape.x - 13.0, vista_shape.x - 0.2, radius) * step(1.0, vista_shape.x);
	vec2 slope = water_slope(p, TIME * 0.85) * mix(1.0, 0.14, shoreline);
	float ripple_detail = 1.0 - smoothstep(0.04, 0.12, length(fwidth(p)));
	slope += 0.06 * bridge_rain_ring(p, TIME) * ripple_detail * (1.0 - shoreline);
	vec3 normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world_pos);
	vec3 reflection = reflected_vista(reflect(-to_eye, normal), shoreline);

	float shoal = smoothstep(7.5, 12.5, abs(p.x)) * (1.0 - smoothstep(12.0, 19.0, abs(p.y)));
	vec3 body = mix(channel_color, bank_color, shoal);
	float under_bridge = (1.0 - smoothstep(2.4, 4.2, abs(p.y))) * (1.0 - smoothstep(10.4, 12.0, abs(p.x)));
	body *= 1.0 - 0.43 * under_bridge;
	float facing = clamp(dot(normal, to_eye), 0.0, 1.0);
	float reflectance = 0.30 + 0.55 * pow(1.0 - facing, 3.0);
	reflectance = mix(reflectance, 1.0, shoreline);
	vec3 color = mix(body, reflection, reflectance);

	NORMAL = normalize(mat3(VIEW_MATRIX) * normal);
	ALBEDO = vec3(0.0);
	EMISSION = color;
	ROUGHNESS = 0.63;
	SPECULAR = 0.0;
	light_visibility = 1.0 - shoreline;
}

// Keep a response to the moving signal flares and the bridge lamps. The painted
// sky already contains the sun, so only local lights need a strong highlight.
void light() {
	vec3 halfway = normalize(LIGHT + VIEW);
	float spec = pow(max(dot(NORMAL, halfway), 0.0), 95.0);
	float strength = LIGHT_IS_DIRECTIONAL ? 0.006 : 0.19;
	SPECULAR_LIGHT += LIGHT_COLOR * (ATTENUATION * spec * strength * light_visibility);
}
