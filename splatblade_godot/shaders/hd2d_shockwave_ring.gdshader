shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Ground shockwave for the HD-2D battles (see Hd2dCombatVfx._spawn_3d_shockwave_ring).
// A flat quad on the floor; the ring itself is a Gaussian band solved from the distance to the
// quad centre, so it has soft edges without MSAA and needs no geometry beyond four vertices.

uniform vec3 ring_color : source_color = vec3(0.5, 0.9, 1.0);
uniform float ring_pos : hint_range(0.0, 1.0) = 0.0;      // leading edge: 0 = centre, 1 = rim of the quad
uniform float ring_width : hint_range(0.01, 0.6) = 0.22;  // band thickness
uniform float ring_gain : hint_range(0.0, 4.0) = 0.85;
uniform float fill_gain : hint_range(0.0, 2.0) = 0.0;      // hot disc trailing the leading edge
uniform float fade = 1.0;

varying vec2 ring_uv;

void vertex() {
	ring_uv = UV;
}

void fragment() {
	float d = length(ring_uv - vec2(0.5)) * 2.0;
	// Keep the outer halo inside the mesh, including on the widest frame.
	float x = (d - 0.89 * ring_pos) / max(ring_width, 0.001);
	float rim = exp(-x * x * 10.0);
	float ring = (0.62 * rim + 0.33 * exp(-x*x)) * ring_gain;
	float fill = (1.0 - smoothstep(0.0, max(ring_pos, 0.001), d)) * fill_gain;
	ALBEDO = ring_color * clamp(ring + fill, 0.0, 1.6) * fade;
	ALPHA = 1.0 - smoothstep(0.91, 0.995, d);
}
