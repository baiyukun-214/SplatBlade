shader_type canvas_item;

uniform float rain_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float storm_boost : hint_range(0.0, 1.0) = 0.0;
uniform float wind_tilt : hint_range(-0.6, 0.6) = 0.30;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float rain_layer(vec2 uv, float scale_x, float scale_y, float speed, float time_val, float thickness) {
	vec2 st = uv;
	st.x += st.y * wind_tilt;
	st *= vec2(scale_x, scale_y);
	st.y -= time_val * speed;

	vec2 id = floor(st);
	vec2 f = fract(st);
	float rnd = hash21(id);
	if (rnd < 0.72) {
		return 0.0;
	}
	float x_pos = 0.18 + 0.64 * fract(rnd * 37.13);
	float dx = abs(f.x - x_pos);
	float streak = smoothstep(thickness, 0.0, dx);
	float y_fade = smoothstep(0.0, 0.25, f.y) * smoothstep(1.0, 0.45, f.y);
	return streak * y_fade * (0.45 + 0.55 * fract(rnd * 91.7));
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// 三层不同景深和速度的斜向雨丝
	float r1 = rain_layer(uv, 95.0, 11.0, 2.6, t, 0.065);
	float r2 = rain_layer(uv + vec2(0.37, 0.19), 135.0, 16.0, 3.4, t, 0.055) * 0.75;
	float r3 = rain_layer(uv + vec2(0.71, 0.53), 185.0, 22.0, 4.3, t, 0.045) * 0.55;
	float rain = r1 + r2 + r3;

	// 左侧恶魔风暴区雨势更强，中上方标题区与右侧王都更通透轻盈
	float left_storm_weight = mix(0.45, 1.35, 1.0 - smoothstep(0.15, 0.62, uv.x));
	float center_title_clear = 1.0 - 0.55 * (1.0 - smoothstep(0.08, 0.28, abs(uv.x - 0.5))) * (1.0 - smoothstep(0.05, 0.34, uv.y));
	float rain_alpha = clamp(rain * left_storm_weight * center_title_clear * (0.20 + 0.14 * storm_boost) * rain_intensity, 0.0, 0.48);

	// 云海带流动薄雾
	float mist_band = smoothstep(0.30, 0.48, uv.y) * (1.0 - smoothstep(0.56, 0.72, uv.y));
	float mist_wave = 0.5 + 0.5 * sin(uv.x * 11.0 - t * 0.22 + sin(uv.y * 14.0 + t * 0.14));
	float mist_alpha = mist_band * mist_wave * 0.075;

	vec3 rain_col = mix(vec3(0.70, 0.78, 0.95), vec3(0.84, 0.72, 1.0), (1.0 - uv.x) * (0.35 + 0.55 * storm_boost));
	vec3 mist_col = vec3(0.68, 0.72, 0.88);
	vec3 final_col = (rain_col * rain_alpha + mist_col * mist_alpha) / max(rain_alpha + mist_alpha, 0.0001);
	float total_alpha = clamp(rain_alpha + mist_alpha, 0.0, 0.52);

	COLOR = vec4(final_col, total_alpha);
}
