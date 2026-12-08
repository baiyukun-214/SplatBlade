shader_type canvas_item;

uniform float sweep_speed = 0.14;
uniform float sweep_intensity = 0.28;
uniform vec3 gold_glint : source_color = vec3(1.0, 0.88, 0.56);
uniform vec3 rift_glow : source_color = vec3(0.68, 0.52, 1.0);
uniform vec3 forge_glow : source_color = vec3(1.0, 0.42, 0.14);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 col = tex.rgb;
	float t = TIME;

	// 1. Slow diagonal golden light sweep across the parchment map
	float sweep_pos = fract(t * sweep_speed) * 2.4 - 0.7;
	float diag = UV.x * 0.8 + UV.y * 0.45;
	float band = smoothstep(sweep_pos - 0.18, sweep_pos, diag) * (1.0 - smoothstep(sweep_pos, sweep_pos + 0.18, diag));
	col += gold_glint * band * sweep_intensity;

	// 2. Central Astral Relic & Morning Star Capital divine pulse (uv ~ 0.50, 0.36)
	float relic_dist = length((UV - vec2(0.50, 0.36)) * vec2(1.78, 1.0));
	float relic_pulse = 0.65 + 0.35 * sin(t * 1.8);
	float relic_glow = smoothstep(0.28, 0.0, relic_dist) * relic_pulse * 0.32;
	col += gold_glint * relic_glow;

	// 3. Northeast Astral Rift floating islands mysterious violet-gold shimmer (uv ~ 0.84, 0.25)
	float rift_dist = length((UV - vec2(0.84, 0.26)) * vec2(1.78, 1.0));
	float rift_pulse = 0.60 + 0.40 * sin(t * 2.4 + 1.2);
	float rift_fx = smoothstep(0.26, 0.0, rift_dist) * rift_pulse * 0.28;
	col += rift_glow * rift_fx;

	// 4. Western Red Iron Forge magma ember pulse (uv ~ 0.20, 0.48)
	float forge_dist = length((UV - vec2(0.20, 0.48)) * vec2(1.78, 1.0));
	float forge_pulse = 0.65 + 0.35 * sin(t * 2.1 + 2.5);
	float forge_fx = smoothstep(0.22, 0.0, forge_dist) * forge_pulse * 0.24;
	col += forge_glow * forge_fx;

	// 5. Delicate twinkling star motes drifting across the map
	vec2 star_uv = UV * vec2(36.0, 20.0) + vec2(-t * 0.18, t * 0.12);
	vec2 cell = floor(star_uv);
	vec2 f = fract(star_uv) - 0.5;
	float rnd = hash21(cell);
	if (rnd > 0.94) {
		float twink = 0.5 + 0.5 * sin(t * 3.5 + rnd * 50.0);
		float mote = smoothstep(0.16, 0.02, length(f)) * twink * 0.55;
		col += gold_glint * mote;
	}

	// Subtle cinematic warm vignette around map edges
	float edge = length((UV - vec2(0.5)) * vec2(1.35, 1.25));
	float vig = 1.0 - smoothstep(0.52, 1.05, edge) * 0.48;
	col *= vig;

	COLOR = vec4(col, tex.a * COLOR.a);
}
