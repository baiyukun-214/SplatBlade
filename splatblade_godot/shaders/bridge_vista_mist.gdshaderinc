// Give the painted bank and its reflection the same atmospheric color at contact.
vec3 bridge_vista_mist(vec3 paint, vec2 uv) {
	float density = smoothstep(0.78, 0.995, uv.y);
	float fog = 0.56 + 0.08 * sin(uv.x * 24.0) + 0.06 * sin(uv.x * 41.0 + 0.4);
	return mix(paint, vec3(0.12, 0.12, 0.20), density * fog);
}

// The front arc contains the whole painting. Behind the bridge, continue the
// wooded banks from its two outer margins and blend them at the back of the ring.
vec3 bridge_vista_sample(sampler2D painting, float angle, float arc, float v, float lod) {
	float u = angle / arc + 0.5;
	if (u >= 0.0 && u <= 1.0) {
		vec2 uv = vec2(u, v);
		return bridge_vista_mist(textureLod(painting, uv, lod).rgb, uv);
	}
	float turn = clamp((abs(angle) - 0.5 * arc) / (PI - 0.5 * arc), 0.0, 1.0);
	vec2 west_uv = vec2(0.32 * turn, v);
	vec2 east_uv = vec2(1.0 - 0.21 * turn, v);
	float overlap = 0.5 * smoothstep(0.52, 1.0, turn);
	float east_weight = angle > 0.0 ? 1.0 - overlap : overlap;
	vec3 west = bridge_vista_mist(textureLod(painting, west_uv, lod).rgb, west_uv);
	vec3 east = bridge_vista_mist(textureLod(painting, east_uv, lod).rgb, east_uv);
	return mix(west, east, east_weight);
}
