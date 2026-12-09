shader_type canvas_item;

uniform sampler2D depth_map : filter_linear;
uniform vec2 parallax_offset = vec2(0.0, 0.0);
uniform float depth_strength : hint_range(0.0, 0.08) = 0.042;
uniform float focus_depth : hint_range(0.0, 1.0) = 0.52;
uniform float dof_strength : hint_range(0.0, 0.005) = 0.0014;

uniform float demon_charge : hint_range(0.0, 1.0) = 0.0;
uniform float dragon_breath : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;
uniform float fire_flicker : hint_range(0.0, 1.0) = 0.5;
uniform float wind_strength : hint_range(0.0, 2.0) = 1.0;

float soft_ellipse(vec2 uv, vec2 center, vec2 radii) {
	vec2 d = (uv - center) / radii;
	return 1.0 - smoothstep(0.35, 1.0, dot(d, d));
}

float soft_circle(vec2 uv, vec2 center, float radius) {
	float d = length((uv - center) * vec2(1.7777, 1.0));
	return 1.0 - smoothstep(0.0, radius, d);
}

void fragment() {
	float t = TIME;

	// 0. 6步迭代视差遮挡映射 (Iterative POM)：前景快移、中景稳、远景慢移
	vec2 p_uv = UV;
	for (int i = 0; i < 6; i++) {
		float d_step = texture(depth_map, clamp(p_uv, vec2(0.002), vec2(0.998))).r;
		vec2 target_uv = UV + parallax_offset * (d_step - focus_depth) * depth_strength;
		p_uv = mix(p_uv, target_uv, 0.55);
	}
	float scene_depth = texture(depth_map, clamp(p_uv, vec2(0.002), vec2(0.998))).r;
	vec2 uv = p_uv;

	// 1. 恶魔六翼扇动 + 聚能 (左上)
	vec2 demon_center = vec2(0.228, 0.275);
	float left_wing_mask = soft_ellipse(uv, vec2(0.115, 0.240), vec2(0.115, 0.205));
	float right_wing_mask = soft_ellipse(uv, vec2(0.325, 0.240), vec2(0.095, 0.195));
	float dist_from_torso = smoothstep(0.045, 0.165, abs(uv.x - demon_center.x));
	float wing_mask = max(left_wing_mask, right_wing_mask) * dist_from_torso;
	float flap_speed = mix(1.35, 4.4, demon_charge);
	float flap_amp = mix(0.0022, 0.0068, demon_charge);
	float wing_phase = t * flap_speed + uv.y * 9.0;
	vec2 wing_offset = vec2(
		sin(wing_phase) * flap_amp * sign(uv.x - demon_center.x) * 0.65,
		cos(wing_phase * 1.15) * flap_amp
	);
	uv += wing_offset * wing_mask;

	// 2. 古龙振翼与悬停微动 (右上)
	float dragon_wing_mask = soft_ellipse(uv, vec2(0.892, 0.195), vec2(0.095, 0.135));
	float dragon_dist = smoothstep(0.02, 0.09, length((uv - vec2(0.865, 0.215)) * vec2(1.777, 1.0)));
	float d_flap_speed = mix(2.1, 4.2, dragon_breath);
	float d_flap_amp = mix(0.0024, 0.0048, dragon_breath);
	uv.y += sin(t * d_flap_speed + uv.x * 16.0) * d_flap_amp * dragon_wing_mask * dragon_dist;
	uv.x += cos(t * 1.3 + uv.y * 10.0) * 0.0014 * dragon_wing_mask;

	// 3. 战旗与披风风吹波浪微动
	float banner_mask = soft_ellipse(uv, vec2(0.735, 0.625), vec2(0.048, 0.055));
	uv.y += sin(t * 6.5 * wind_strength - uv.x * 55.0) * 0.0036 * banner_mask;
	uv.x += cos(t * 4.8 * wind_strength - uv.y * 38.0) * 0.0018 * banner_mask;

	float cloak_ash = soft_ellipse(uv, vec2(0.355, 0.805), vec2(0.036, 0.048));
	float cloak_renn = soft_ellipse(uv, vec2(0.675, 0.725), vec2(0.034, 0.052));
	float cloak_mia = soft_ellipse(uv, vec2(0.592, 0.785), vec2(0.026, 0.042));
	float cloak_wave = sin(t * 5.2 * wind_strength - uv.x * 48.0 + uv.y * 18.0);
	uv.x += cloak_wave * 0.0020 * (cloak_ash + cloak_renn + cloak_mia);
	uv.y += cos(t * 4.4 * wind_strength - uv.x * 36.0) * 0.0011 * (cloak_ash + cloak_renn + cloak_mia);

	// 4. 前景 7 人主角团错峰微呼吸垂直起伏 (Baldo, Ash, Lyra, Mia, Renn, Luna, Corvin)
	float hero_bob = 0.0;
	hero_bob += soft_ellipse(uv, vec2(0.265, 0.765), vec2(0.042, 0.095)) * sin(t * 1.85 + 0.0) * 0.0020;
	hero_bob += soft_ellipse(uv, vec2(0.370, 0.790), vec2(0.042, 0.095)) * sin(t * 2.05 + 1.1) * 0.0022;
	hero_bob += soft_ellipse(uv, vec2(0.455, 0.720), vec2(0.036, 0.088)) * sin(t * 2.25 + 2.3) * 0.0024;
	hero_bob += soft_ellipse(uv, vec2(0.590, 0.765), vec2(0.034, 0.090)) * sin(t * 1.95 + 3.4) * 0.0020;
	hero_bob += soft_ellipse(uv, vec2(0.655, 0.715), vec2(0.040, 0.095)) * sin(t * 1.80 + 4.2) * 0.0021;
	hero_bob += soft_ellipse(uv, vec2(0.755, 0.780), vec2(0.038, 0.092)) * sin(t * 2.15 + 5.1) * 0.0022;
	hero_bob += soft_ellipse(uv, vec2(0.845, 0.760), vec2(0.040, 0.092)) * sin(t * 2.30 + 0.7) * 0.0022;
	uv.y += hero_bob;

	// 4b. 轻量移轴景深采样：前景 7 人与中景王都保持锐利，极远端 (d<0.28) 与极近边缘石碑 (d>0.94) 柔和微虚化
	vec2 sample_uv = clamp(uv, vec2(0.001), vec2(0.999));
	float far_blur = smoothstep(0.30, 0.10, scene_depth);
	float near_blur = smoothstep(0.92, 0.98, scene_depth);
	float blur_amt = max(far_blur * 0.75, near_blur) * dof_strength;

	vec4 tex = texture(TEXTURE, sample_uv);
	if (blur_amt > 0.0001) {
		vec2 b_x = vec2(blur_amt, 0.0);
		vec2 b_y = vec2(0.0, blur_amt * 1.7777);
		vec4 c_sum = tex * 0.36;
		c_sum += texture(TEXTURE, clamp(sample_uv + b_x, vec2(0.001), vec2(0.999))) * 0.16;
		c_sum += texture(TEXTURE, clamp(sample_uv - b_x, vec2(0.001), vec2(0.999))) * 0.16;
		c_sum += texture(TEXTURE, clamp(sample_uv + b_y, vec2(0.001), vec2(0.999))) * 0.16;
		c_sum += texture(TEXTURE, clamp(sample_uv - b_y, vec2(0.001), vec2(0.999))) * 0.16;
		tex = c_sum;
	}
	vec3 col = tex.rgb;

	// 5. 恶魔日蚀黑洞、胸口聚能核与 6 枚羽翼绯红蚀眼增亮
	float eclipse_glow = soft_circle(uv, vec2(0.212, 0.115), 0.22);
	float core_glow = soft_circle(uv, vec2(0.228, 0.305), 0.17);
	float eyes = 0.0;
	eyes += soft_circle(uv, vec2(0.148, 0.140), 0.034);
	eyes += soft_circle(uv, vec2(0.130, 0.232), 0.034);
	eyes += soft_circle(uv, vec2(0.155, 0.335), 0.032);
	eyes += soft_circle(uv, vec2(0.306, 0.148), 0.034);
	eyes += soft_circle(uv, vec2(0.320, 0.232), 0.034);
	eyes += soft_circle(uv, vec2(0.298, 0.325), 0.032);

	float demon_pulse = 0.22 + 0.12 * sin(t * 2.4) + demon_charge * 1.15;
	col += vec3(0.46, 0.12, 0.62) * eclipse_glow * (0.12 + demon_charge * 0.48);
	col += vec3(0.92, 0.16, 0.34) * core_glow * (0.08 + demon_charge * 0.62);
	col += vec3(1.0, 0.18, 0.28) * eyes * demon_pulse * 0.95;

	// 6. 古龙嘴部蓄焰 + 圣骸核心 + 极光流动
	float mouth_glow = soft_circle(uv, vec2(0.835, 0.212), 0.11);
	col += vec3(0.42, 0.90, 1.0) * mouth_glow * (0.14 + dragon_breath * 1.25);

	float relic_glow = soft_circle(uv, vec2(0.735, 0.205), 0.16);
	float relic_pulse = 0.14 + 0.07 * sin(t * 1.9);
	col += vec3(1.0, 0.82, 0.42) * relic_glow * relic_pulse;

	float aurora_zone = smoothstep(0.76, 0.96, uv.x) * (1.0 - smoothstep(0.18, 0.38, uv.y));
	float aurora_wave = 0.5 + 0.5 * sin(uv.x * 18.0 - t * 0.85 + sin(uv.y * 12.0));
	col += vec3(0.18, 0.62, 0.56) * aurora_zone * aurora_wave * 0.13;

	// 7. 篝火摇曳照明 + 莱拉法杖微光 + 左下熔岩热浪呼吸
	float fire_halo = soft_circle(uv, vec2(0.500, 0.770), 0.24);
	col += vec3(1.0, 0.54, 0.18) * fire_halo * (0.08 + fire_flicker * 0.22);

	float staff_halo = soft_circle(uv, vec2(0.480, 0.595), 0.09);
	col += vec3(0.38, 0.86, 1.0) * staff_halo * (0.20 + 0.12 * sin(t * 3.1));

	float lava_glow = soft_circle(uv, vec2(0.068, 0.388), 0.12) + soft_circle(uv, vec2(0.120, 0.620), 0.22) * 0.65;
	col += vec3(0.95, 0.28, 0.08) * lava_glow * (0.08 + 0.07 * sin(t * 2.2 + uv.y * 8.0));

	// 8. 闪电云层照亮 (主要照亮左上风暴区与恶魔轮廓)
	float storm_zone = (1.0 - smoothstep(0.28, 0.58, uv.x)) * (1.0 - smoothstep(0.32, 0.62, uv.y));
	col += vec3(0.62, 0.54, 0.98) * storm_zone * lightning_flash * 0.55;

	// 9. 克制的电影四角暗角 (基于屏幕 UV)
	vec2 vig_d = (UV - vec2(0.5, 0.52)) * vec2(1.0, 1.12);
	float vig = smoothstep(0.42, 0.88, length(vig_d));
	col *= (1.0 - vig * 0.24);

	COLOR = vec4(col, tex.a);
}
