shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform bool destination = false;
uniform vec4 movement_line : source_color = vec4(0.43, 0.85, 0.98, 1.0);
uniform vec4 destination_line : source_color = vec4(1.0, 0.82, 0.42, 1.0);
uniform vec4 wash : source_color = vec4(0.035, 0.24, 0.33, 1.0);

void fragment() {
	vec2 inset = min(UV, 1.0 - UV);
	float edge = min(inset.x, inset.y);
	float antialias = clamp(fwidth(edge) * 0.5, 0.002, 0.020);
	float width = destination ? 0.037 : 0.024;
	float rim = 1.0 - smoothstep(width - antialias, width + antialias, edge);
	float halo = exp(-edge * 42.0);
	float corner = 1.0 - smoothstep(0.12, 0.15, max(inset.x, inset.y));
	float bracket = corner * (1.0 - smoothstep(0.051, 0.051 + antialias, edge));
	vec3 ink = destination ? destination_line.rgb : movement_line.rgb;
	float detail = max(rim, bracket * (destination ? 1.0 : 0.74));
	ALBEDO = mix(wash.rgb, ink, clamp(detail + halo * 0.18, 0.0, 1.0));
	ALPHA = mix(destination ? 0.56 : 0.45, 0.98, max(detail, halo * 0.6));
}
