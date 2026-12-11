shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D moss : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 pos;
varying vec3 ground_normal;

void vertex() {
	pos = VERTEX;
	ground_normal = NORMAL;
}

void fragment() {
	vec2 rock_uv = vec2(pos.x * 0.42 + pos.z * 0.24, pos.y * 0.87 + pos.z * 0.16);
	float grain = texture(moss, rock_uv).g + texture(moss, rock_uv * 0.39).r;
	float seam = abs(sin(pos.y * 10.4 + pos.x * 0.6 + 0.8 * sin(pos.z * 0.72) + grain * 2.8));
	vec3 rock = mix(vec3(0.104, 0.110, 0.117), vec3(0.235, 0.221, 0.192), clamp(grain * 2.0, 0.0, 1.0));
	rock *= 0.79 + 0.21 * smoothstep(0.0, 0.35, seam);
	float earth_mask = smoothstep(0.66, 0.91, ground_normal.y + grain * 0.1) * smoothstep(-1.94, -0.6, pos.y);
	vec3 plants = texture(moss, pos.xz * 0.48).rgb;
	vec3 earth = texture(soil, pos.xz * 0.47).rgb;
	float patch = texture(soil, pos.xz * 0.074 + 0.25).g;
	vec3 turf = earth * vec3(1.42, 1.43, 1.45) + plants * vec3(0.25, 0.20, 0.16) * smoothstep(0.035, 0.085, patch);
	float road_z = 0.58 * sin((abs(pos.x) - 12.0) * 0.38);
	float road = (1.0 - smoothstep(1.10, 2.07, abs(pos.z - road_z) + grain * 0.45)) * smoothstep(11.7, 12.0, abs(pos.x));
	turf = mix(turf, earth * vec3(1.53, 1.35, 1.37) + vec3(0.025, 0.02, 0.02), road);
	ALBEDO = mix(rock, turf, earth_mask) * mix(0.52, 1.0, smoothstep(-2.2, -1.74, pos.y));
	ROUGHNESS = mix(0.64, 0.94, smoothstep(-2.2, -1.7, pos.y));
	SPECULAR = 0.22;
}
