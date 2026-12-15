shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// High-grade sculpted armor, astral crystal & velvet cloak shader
// Shared by Frost Warden, EmberHound (赤鬃) & StarOwl (霜翎).
// Clean, noise-free brushed steel & pearl-crystalline finish matching Valhara.

uniform float power = 0.0;
uniform float wound = 0.0;
uniform float fracture = 0.0;
uniform float vanish = 0.0;
uniform float spent = 0.0;
uniform vec3 current : source_color = vec3(0.24, 0.86, 1.0);

varying vec3 local_pos;
varying vec3 world_n;

float smooth_hash3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = dot(i, vec3(1.0, 57.0, 113.0));
	float a = fract(sin(n + 0.0) * 43758.5453);
	float b = fract(sin(n + 1.0) * 43758.5453);
	float c = fract(sin(n + 57.0) * 43758.5453);
	float d = fract(sin(n + 58.0) * 43758.5453);
	float e = fract(sin(n + 113.0) * 43758.5453);
	float g = fract(sin(n + 114.0) * 43758.5453);
	float h = fract(sin(n + 170.0) * 43758.5453);
	float k = fract(sin(n + 171.0) * 43758.5453);
	return mix(mix(mix(a, b, f.x), mix(c, d, f.x), f.y),
	           mix(mix(e, g, f.x), mix(h, k, f.x), f.y), f.z);
}

void vertex() {
	local_pos = VERTEX;
	float gust = sin(TIME * 2.8 + VERTEX.y * 4.0 + VERTEX.x * 3.0);
	VERTEX.z -= UV.y * UV.y * (0.11 + 0.042 * gust + 0.18 * power);
	VERTEX.x += UV.y * (0.030 * gust + 0.025 * cos(2.0 * TIME - 3.8 * VERTEX.y));
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	NORMAL = n;

	int region = int(round(UV.x * 16.0));
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.6);
	float soft_rim = pow(1.0 - ndv, 1.8);
	float up_hemisphere = clamp(world_n.y * 0.5 + 0.5, 0.0, 1.0);

	// Smooth continuous dissolve noise (replaces harsh pixelated grain)
	float dissolve_field = smooth_hash3(local_pos * 7.5 + vec3(0.0, local_pos.y * 2.0, 0.0));
	if (vanish > 0.0 && dissolve_field < vanish) {
		discard;
	}
	float vanish_edge = vanish > 0.0 ? smoothstep(0.14, 0.0, dissolve_field - vanish) : 0.0;

	vec3 base_col = COLOR.rgb;
	// Subtle smooth metallic sheen variation (completely noise-free, zero moire)
	float sheen_band = 0.5 + 0.5 * sin(local_pos.y * 14.0 + local_pos.x * 6.0);
	float energy_wave = 0.5 + 0.5 * sin(local_pos.y * 10.5 + local_pos.z * 4.5 - TIME * 3.1);

	vec3 emission = vec3(0.0);
	METALLIC = 0.56;
	ROUGHNESS = 0.34;
	SPECULAR = 0.62;

	if (region == 6 || region == 7 || region == 11) {
		// Translucent astral crystal / glowing eyes / starlight core
		float is_eye = region == 11 ? 1.0 : 0.0;
		float is_core = region == 7 ? 1.0 : 0.0;
		vec3 core_tint = mix(current, vec3(0.76, 0.88, 1.0), is_eye * 0.55);
		base_col = mix(base_col * 0.62, core_tint * 0.85, 0.45);
		float core_gain = is_eye > 0.5 ? 1.55 : (is_core > 0.5 ? 1.18 : 0.52);
		float pulse = 0.78 + 0.22 * energy_wave + power * 0.58;
		emission = core_tint * (core_gain * pulse + fresnel * 0.55) * (1.0 - 0.74 * fracture);
		METALLIC = 0.14;
		ROUGHNESS = 0.16;
		SPECULAR = 0.82;
	} else if (region == 8 || region == 9) {
		// Velvet royal cloak & lining with soft grazing fabric sheen
		METALLIC = 0.0;
		ROUGHNESS = 0.88;
		SPECULAR = 0.18;
		base_col *= mix(0.84, 1.08, up_hemisphere);
		emission = base_col * (0.08 + soft_rim * 0.18) + vec3(0.055, 0.038, 0.13) * UV.y;
	} else if (region == 5 || region == 10) {
		// Polished gilt bronze / bright frost-silver filigree trim
		METALLIC = 0.82;
		ROUGHNESS = 0.22 + 0.06 * sheen_band;
		SPECULAR = 0.78;
		base_col *= mix(0.92, 1.12, up_hemisphere);
		emission = base_col * (0.12 + fresnel * 0.26) + current * fresnel * (0.14 + power * 0.18);
	} else if (region > 1) {
		// Sculpted forged plate armor: satin metallic finish + smooth sky gradient + crisp rim
		float plate_tone = mix(0.84, 1.09, up_hemisphere) * (0.95 + 0.07 * sheen_band);
		base_col *= plate_tone;
		base_col += fresnel * mix(vec3(0.05, 0.09, 0.14), current * 0.15, 0.35);
		METALLIC = 0.58;
		ROUGHNESS = 0.36 + 0.08 * (1.0 - sheen_band);
		SPECULAR = 0.58;
		emission = base_col * 0.08
			+ mix(vec3(0.14, 0.23, 0.36), current, 0.35) * (0.07 + fresnel * 0.36)
			+ current * energy_wave * power * 0.14 * (1.0 - 0.6 * fracture);
	} else {
		// Deep obsidian under-mail & recessed visor shadow
		METALLIC = 0.36;
		ROUGHNESS = 0.48;
		base_col *= mix(0.82, 1.05, up_hemisphere);
		emission = base_col * 0.06 + vec3(0.04, 0.08, 0.13) * fresnel;
	}

	float spent_k = clamp(spent, 0.0, 1.0);
	ALBEDO = base_col * (1.0 - spent_k * 0.70);
	EMISSION = emission * (1.0 - spent_k * 0.78)
		+ vec3(1.45, 1.75, 2.05) * wound
		+ current * vanish_edge * 1.45;
}
