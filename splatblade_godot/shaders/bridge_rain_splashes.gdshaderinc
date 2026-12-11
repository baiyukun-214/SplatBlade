// A single short-lived ring per patch. Its radius stays inside the patch at every phase.
vec2 bridge_rain_ring(vec2 p, float time) {
	vec2 uv = p * 1.65;
	vec2 cell = floor(uv);
	float seed = fract(dot(fract(cell * vec2(0.317, 0.413)), vec2(38.17, 67.23)));
	vec2 centre = 0.35 + 0.30 * fract(vec2(23.27, 41.13) * seed);
	vec2 offset = fract(uv) - centre;
	float radius = length(offset);
	float age = fract(time * mix(0.65, 1.1, seed) + seed * 16.4);
	float front = radius - 0.31 * age;
	float ring = exp(-front * front * 2300.0) * sin(front * 87.0);
	return offset / max(radius, 0.012) * ring * (1.0 - age) * smoothstep(0.0, 0.12, age);
}
