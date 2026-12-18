shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// 统一低分辨率像素颗粒 + 沿木纹/经纬各向异性热传导炭化着色器：
// - 支持局部空间物理像素尺寸量化（不同大小木梁/木箱/布料颗粒度一致）
// - 四层过渡：原木/织物 -> 焦黑炭化与裂纹余烬 -> 暖橙炽白燃烧前沿 -> 烧穿像素残边

uniform vec3 base_color : source_color = vec3(0.46, 0.34, 0.24);
uniform vec3 grain_dark_color : source_color = vec3(0.26, 0.18, 0.12);
uniform vec3 char_color : source_color = vec3(0.055, 0.045, 0.048);
uniform vec3 ember_color : source_color = vec3(0.98, 0.28, 0.05);
uniform vec3 flame_color : source_color = vec3(1.0, 0.62, 0.14);

uniform float pixels_per_meter = 18.0;
uniform vec3 grain_axis = vec3(1.0, 0.0, 0.0);
uniform float grain_spread = 2.25;

uniform vec3 heat_origin = vec3(0.0, 0.0, 0.0);
uniform float max_radius = 1.25;
uniform float burn_progress : hint_range(0.0, 1.4) = 0.0;
uniform float char_band = 0.26;
uniform float fire_band = 0.09;
uniform float noise_strength = 0.22;
uniform float flame_intensity = 1.55;
uniform float ember_intensity = 0.85;
uniform float pulse_speed = 4.2;

uniform bool is_cloth = false;
uniform bool discard_burned = false;
uniform float wind_sway = 0.0;
uniform float wind_phase = 0.0;
uniform float seed_offset = 0.0;

varying vec3 local_pos;
varying vec3 local_nrm;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, u.x);
	float nx10 = mix(n010, n110, u.x);
	float nx01 = mix(n001, n101, u.x);
	float nx11 = mix(n011, n111, u.x);
	return mix(mix(nx00, nx10, u.y), mix(nx01, nx11, u.y), u.z);
}

void vertex() {
	vec3 v = VERTEX;
	if (wind_sway > 0.001) {
		float flutter = sin(TIME * 2.1 + wind_phase - UV.y * 3.8 + UV.x * 4.2);
		v.z += UV.y * wind_sway * (0.55 + 0.45 * flutter);
		v.x += UV.y * wind_sway * 0.35 * sin(TIME * 1.4 + wind_phase);
	}
	local_pos = v;
	local_nrm = abs(NORMAL);
	VERTEX = v;
}

void fragment() {
	float ppm = max(pixels_per_meter, 4.0);
	vec3 qp = (floor(local_pos * ppm) + 0.5) / ppm;
	vec2 quv = (floor(UV * vec2(20.0, 20.0)) + 0.5) / 20.0;

	// 各向异性纹理采样坐标（木纹沿 grain_axis 拉伸；布料按经纬双轴）
	vec3 gdir = length(grain_axis) > 0.001 ? normalize(grain_axis) : vec3(1.0, 0.0, 0.0);
	vec3 delta = qp - heat_origin;
	float along = dot(delta, gdir);
	vec3 across = delta - gdir * along;

	float tex_noise;
	float aniso_dist;
	if (is_cloth) {
		float weave_x = step(0.5, fract(quv.x * 10.0));
		float weave_y = step(0.5, fract(quv.y * 10.0));
		float weave = 0.5 + 0.35 * (weave_x - weave_y);
		float tear = value_noise3(vec3(quv * 7.5, seed_offset));
		tex_noise = mix(tear, weave, 0.35);
		// 布料从下摆与左右边缘向内更快燃烧残边
		float edge_d = min(min(quv.x, 1.0 - quv.x), 1.0 - quv.y);
		float cloth_dist = length(delta) * 0.65 + edge_d * 0.55;
		aniso_dist = cloth_dist;
	} else {
		vec3 sample_coord = across * 7.5 + gdir * (along * 1.65) + vec3(seed_offset);
		float fine = value_noise3(sample_coord);
		float coarse = value_noise3(sample_coord * 0.45 + vec3(4.1, 1.7, 2.3));
		tex_noise = fine * 0.65 + coarse * 0.35;
		// 热量沿木纹方向传导更快（grain_spread > 1.0）
		aniso_dist = sqrt((along / max(grain_spread, 0.4)) * (along / max(grain_spread, 0.4)) + dot(across, across));
	}

	// 像素级微步进木纹底色（保持克制低对比，不抢小人焦点）
	vec3 albedo_base = mix(grain_dark_color, base_color, smoothstep(0.28, 0.76, tex_noise));
	if (is_cloth) {
		float stripe = step(0.84, max(abs(quv.x - 0.5) * 2.0, quv.y));
		albedo_base = mix(albedo_base, albedo_base * 0.78, stripe * 0.5);
	}

	float front = burn_progress * max_radius;
	float flicker_cell = hash31(qp * 9.0 + vec3(floor(TIME * 8.0) * 0.17));
	float field = aniso_dist + (tex_noise - 0.5) * noise_strength;

	vec3 col = albedo_base;
	vec3 emit = vec3(0.0);
	float rough = is_cloth ? 0.92 : 0.88;

	if (burn_progress > 0.005) {
		if (field < front - fire_band) {
			if (discard_burned) {
				discard;
			}
			// 中心全炭化区：深炭黑 + 裂纹余烬脉冲
			col = char_color;
			rough = 0.97;
			float fissure = smoothstep(0.56, 0.78, tex_noise);
			float pulse = 0.55 + 0.45 * sin(TIME * pulse_speed + tex_noise * 8.0 + seed_offset);
			emit = ember_color * fissure * ember_intensity * pulse;
		} else if (field <= front) {
			// 燃烧前沿 1~2 像素宽暖橙火线
			float edge_t = clamp((front - field) / max(fire_band, 0.001), 0.0, 1.0);
			float cell_spark = 0.70 + 0.55 * flicker_cell;
			col = mix(char_color, flame_color, 0.65);
			rough = 0.92;
			emit = mix(ember_color, flame_color, edge_t) * flame_intensity * cell_spark;
		} else if (field < front + char_band) {
			// 前缘焦黑炭化带（炭化渐变 + 零星余烬火星）
			float char_t = clamp((field - front) / max(char_band, 0.001), 0.0, 1.0);
			float char_mix = 1.0 - smoothstep(0.12, 0.95, char_t);
			col = mix(albedo_base, char_color, char_mix);
			rough = mix(rough, 0.96, char_mix);
			float hot_speck = step(0.84, tex_noise) * (1.0 - char_t);
			emit = ember_color * hot_speck * ember_intensity * 0.75;
		}
	}

	ALBEDO = col;
	EMISSION = emit;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = 0.14;
}
