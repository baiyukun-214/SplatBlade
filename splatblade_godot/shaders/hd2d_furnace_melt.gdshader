shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float heat = 0.0;
uniform bool pour = false;
varying vec3 world;
float hash(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(.1031, .1030, .0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float slag(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x),
		mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float t = TIME * (0.13 + heat * 0.07);
	vec2 p = world.xz * 0.85 + vec2(t, t * 0.35);
	if (pour) { p = vec2(world.x * 6.0 + world.z * 3.0, world.y * 0.65 + TIME * 2.6); }
	float whirl = slag(p * 0.82 + vec2(0, -t));
	p += vec2(whirl, slag(p.yx - t)) * 1.84;
	float n = 0.62 * slag(p) + 0.26 * slag(p * 2.4 - t) + 0.12 * slag(p * 6.3);
	float rim = 1.0 - smoothstep(0.0, 0.057, abs(n - 0.52));
	float lava = smoothstep(0.41, 0.68, n + heat * 0.04);
	vec3 col = mix(vec3(.055,.012,.02),vec3(.57,.042,.006), smoothstep(.21,.52,n));
	col += vec3(1.22,.26,.014) * lava + vec3(1.4,.32,.024) * rim;
	if (pour) { col = mix(vec3(.52,.029,.004), vec3(2.42,.64,.09), smoothstep(.31,.86,n)); }
	ALBEDO = col * (0.74 + heat * 0.36);
}
