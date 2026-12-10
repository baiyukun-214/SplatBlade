shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/water_ripples.gdshaderinc"

uniform vec4 shallow_color : source_color = vec4(0.27, 0.49, 0.49, 1.0);
uniform vec4 deep_color : source_color = vec4(0.10, 0.25, 0.31, 1.0);
uniform vec4 sky_color : source_color = vec4(0.48, 0.53, 0.66, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.72, 0.61, 0.58, 1.0);
uniform float wave_scale = 1.15;
uniform float wave_speed = 0.92;
uniform float wave_strength = 1.15;

// Centre and half-size of the masonry, shoreline or basin, in local mesh metres.
uniform vec4 shore_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool water_outside_shore = false;
uniform float shallow_width = 0.95;
uniform float edge_opacity : hint_range(0.0, 1.0) = 0.62;

varying vec3 world_pos;
varying vec2 local_xz;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_xz = VERTEX.xz;
}

void fragment() {
	vec2 slope = water_slope(world_pos.xz * wave_scale, TIME * wave_speed) * wave_strength;
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);

	vec2 q = abs(local_xz - shore_rect.xy) - shore_rect.zw;
	float signed_distance = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
	float water_distance = water_outside_shore ? signed_distance : -signed_distance;
	float depth = smoothstep(0.0, shallow_width, water_distance + slope.y * shallow_width * 0.35);

	// Tilted facets break up the soft horizon reflection. Lanterns, forge fires
	// and moonlight contribute their own specular highlights through scene lights.
	vec3 world_view = normalize(CAMERA_POSITION_WORLD - world_pos);
	vec3 reflected = reflect(-world_view, n);
	float fresnel = pow(1.0 - clamp(dot(n, world_view), 0.0, 1.0), 3.0);
	float horizon = 1.0 - smoothstep(0.02, 0.54, reflected.y + reflected.x * 0.17);
	vec3 reflection = mix(sky_color.rgb, horizon_color.rgb, horizon);
	vec3 body = mix(shallow_color.rgb, deep_color.rgb, depth);
	// The sky has a bright low band even at steep viewing angles. Only windward
	// facets catch that band, leaving a few fine silver crests among the ripples.
	float windward = dot(slope, vec2(-0.37, 1.0));
	float facet = smoothstep(-0.045, 0.048, windward);
	float crest = smoothstep(0.038, 0.082, windward);
	float reflection_weight = 0.045 + 0.58 * fresnel + 0.12 * facet + 0.12 * crest;
	ALBEDO = body * (0.84 + 0.22 * facet) * (1.0 - reflection_weight);
	EMISSION = reflection * reflection_weight;
	ALPHA = mix(edge_opacity, 1.0, depth);
	ROUGHNESS = mix(0.34, 0.31, depth);
	SPECULAR = 0.14;
}
