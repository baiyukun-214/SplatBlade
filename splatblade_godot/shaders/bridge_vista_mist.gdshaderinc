// Angular offset and vertical extent of the painted panorama inside the cylinder.
uniform vec2 vista_framing = vec2(0.0, 1.0);

float bridge_vista_v(float v) {
	return 1.0 - (1.0 - v) / vista_framing.y;
}

// Give the painted bank and its reflection the same atmospheric color at contact.
vec3 bridge_vista_mist(vec3 paint, vec2 uv) {
	float density = smoothstep(0.78, 0.995, uv.y);
	float fog = 0.56 + 0.08 * sin(uv.x * 24.0) + 0.06 * sin(uv.x * 41.0 + 0.4);
	// The warm twilight painting supplies the valley silhouettes. Preserve their
	// local contrast in a muted, blue-grey range beneath the rain clouds.
	float luminance = dot(paint, vec3(0.2126, 0.7152, 0.0722));
	vec3 night = mix(vec3(luminance), paint, 0.13) * vec3(0.17, 0.25, 0.36);
	return mix(night, vec3(0.014, 0.027, 0.043), density * fog);
}

// The front arc contains the whole painting. Behind the bridge, continue the
// wooded banks from its two outer margins and blend them at the back of the ring.
vec3 bridge_vista_sample(sampler2D painting, float angle, float arc, float v, float lod) {
	angle = mod(angle + vista_framing.x + PI, TAU) - PI;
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
