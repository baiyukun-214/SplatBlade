// Gradient of a smooth noise field. Each octave supplies both slope components
// without resampling the height on either side of the fragment.
float water_hash(vec2 cell) {
	vec3 h = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

vec2 water_noise_gradient(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 blend = f * f * (3.0 - 2.0 * f);
	float a = water_hash(cell);
	float b = water_hash(cell + vec2(1.0, 0.0));
	float c = water_hash(cell + vec2(0.0, 1.0));
	float d = water_hash(cell + vec2(1.0));
	return 6.0 * f * (1.0 - f) * vec2(mix(b - a, d - c, blend.y), mix(c - a, d - b, blend.x));
}

vec2 water_slope(vec2 p, float t) {
	float footprint = length(fwidth(p));
	float bend = sin(dot(p, vec2(0.48, 0.23)) + t * 0.16)
			+ 0.45 * sin(dot(p, vec2(-0.30, 0.57)) - t * 0.21);
	vec2 swell = water_noise_gradient(p * vec2(0.65, 1.30) + vec2(-0.22, 0.12) * t);
	vec2 wave = water_noise_gradient(vec2(p.x * 1.7 + p.y * 0.46, p.y * 4.5 + bend) + vec2(-0.46, 0.80) * t);
	float capillary = sin(p.y * 22.0 + p.x * 2.4 + 2.7 * bend + t * 3.1);
	float fine_weight = 1.0 - smoothstep(0.045, 0.18, footprint);
	return swell * vec2(0.027, 0.037)
			+ wave * vec2(0.016, 0.040) * (1.0 - smoothstep(0.12, 0.55, footprint))
			+ vec2(0.002, 0.013) * capillary * fine_weight;
}
