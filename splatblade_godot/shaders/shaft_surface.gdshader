shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2D slate : source_color, repeat_enable, filter_nearest_mipmap;
uniform sampler2D veins : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color;
uniform int kind = 0; // paving, strata, metalwork, molten channel
uniform float surge = 0.0;
uniform float pitch = 0.18;
varying vec3 world;
varying vec3 facing;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 n = abs(facing);
	vec2 plane = n.y > max(n.x,n.z) ? world.xz : vec2(n.x > n.z ? world.z : world.x, -world.y);
	vec2 uv = plane * pitch;
	float depth = smoothstep(0.0, 5.2, -world.y);
	float heat = depth * (1.0 - smoothstep(1.4, 5.5, abs(world.x-3.8))) * (1.0 - smoothstep(5.0,9.0,abs(world.z)));
	ROUGHNESS = 0.96;
	SPECULAR = 0.12;
	vec3 color = tint;
	if (kind == 4) {
		// Cooling plates drift past smaller incandescent fissures. Keep the raised
		// edge inside the hot footprint, feathering it with fragments of crust.
		vec2 q = floor(uv * 64.0) / 64.0;
		vec2 flow = vec2(TIME * 0.086, TIME * 0.028);
		float drift = texture(veins,q*0.6-flow).r;
		float ash = texture(veins,q*vec2(1.15,1.67)+flow+drift*0.27).r;
		float crust = texture(veins,q*vec2(0.61,1.30)-flow+ash*0.12).r;
		float veins_hot = 1.0-smoothstep(0.0,0.064,abs(crust-ash));
		float lava = smoothstep(0.27,0.78,0.61*ash+0.39*crust);
		float lip = min(min(UV.x,1.0-UV.x)*7.8,min(UV.y,1.0-UV.y)*2.4);
		float edge = smoothstep(0.0,0.22,lip-ash*0.12);
		color = mix(vec3(0.072,0.032,0.046),vec3(0.34,0.043,0.006),lava);
		EMISSION = (vec3(0.18,0.011,0.002) + lava*vec3(1.45,0.144,0.012)
			+ veins_hot*(0.34+lava)*vec3(1.9,0.71,0.051))*edge*(0.84+0.36*surge);
	} else if (kind == 3) {
		vec2 flow = uv + vec2(0.0, TIME * 0.029);
		float crust = texture(veins,flow*vec2(0.86,0.55)).r;
		float seam = texture(veins,flow*vec2(1.5,0.69)+vec2(crust*0.25,TIME*0.019)).r;
		float fire = smoothstep(0.38,0.77,crust*0.57+seam*0.43);
		float fissure = 1.0-smoothstep(0.0,0.05,abs(seam-crust));
		EMISSION = vec3(0.064,0.007,0.003) + vec3(1.4,0.16,0.018)*fire + vec3(1.32,0.46,0.036)*fire*fissure;
	} else if (kind == 2) {
		float wear = texture(veins,uv).r;
		float pitting = texture(veins,uv*2.35).r;
		color *= 0.39 + 0.93*wear + pitting*0.36;
		color = mix(color,vec3(0.056,0.113,0.114),0.52*(1.0-smoothstep(0.05,0.24,wear)));
		METALLIC = 0.26;
		ROUGHNESS = 0.53 + 0.28*wear;
		SPECULAR = 0.39;
	} else if (kind == 1) {
		// Tilt seams along the fault. Separate strata from the masonry laid on top.
		uv.y = uv.y * 1.82 - 0.25 * uv.x;
		float fleck = texture(veins,uv.yx*0.62).r;
		vec3 stone = texture(slate,uv+vec2(fleck*0.24,fleck*0.09)).rgb;
		color *= (0.3 + stone*1.36 + fleck*0.4) * (0.76 + facing.y*0.38);
	} else {
		vec3 tiles = texture(slate,uv).rgb;
		float dust = texture(veins,uv.yx*0.57).r;
		color *= (tiles * 1.80 + dust*0.36) * (0.63 + 0.70*dust);
	}
	ALBEDO = color * (1.0 - 0.64*depth);
	if (kind < 3) {
		EMISSION = vec3(0.59,0.079,0.017)*heat*(0.24+color.r)*clamp(0.58-facing.y,0.06,1.0);
	}
}
