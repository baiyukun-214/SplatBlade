shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

// Lightning ribbon for the HD-2D battles (see Hd2dCombatVfx._spawn_3d_lightning_bolt).
// Each pair of vertices shares one centre-line point: VERTEX is that point, NORMAL is the
// direction along the bolt, UV.x is -1/+1 across the ribbon, UV.y runs 0..1 along it and UV2
// carries (half-width in metres, brightness). The strip is turned to face the camera in the
// vertex stage, so a bolt is one small mesh and one draw call.
//
// The hot core and its halo are solved analytically from UV.x with fwidth(), so the edges stay
// clean without MSAA and the bolt keeps its bloom on renderers without a glow pass.

uniform vec3 core_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 glow_color : source_color = vec3(0.36, 0.80, 1.0);
uniform float core_ratio : hint_range(0.02, 1.0) = 0.20; // white-hot core as a share of the half-width
uniform float glow_power : hint_range(0.5, 8.0) = 2.6;   // higher = tighter falloff
uniform float core_gain : hint_range(0.0, 6.0) = 2.6;
uniform float glow_gain : hint_range(0.0, 4.0) = 1.05;
uniform float energy = 1.0;                              // flicker and fade, driven by the spawner
uniform float flow_speed = 11.0;

varying vec2 bolt_uv;
varying vec2 bolt_data;

void vertex() {
	bolt_uv = UV;
	bolt_data = UV2;
	vec3 center_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 along_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Side-step the view ray where it runs along the bolt, otherwise the strip collapses.
	vec3 to_cam = CAMERA_POSITION_WORLD - center_w;
	to_cam -= along_w * dot(to_cam, along_w);
	if (dot(to_cam, to_cam) < 0.0001) {
		to_cam = vec3(0.0, 0.0, 1.0) - along_w * along_w.z;
	}
	vec3 side_w = normalize(cross(along_w, normalize(to_cam)));
	vec3 world = center_w + side_w * UV2.x * UV.x;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	float d = abs(bolt_uv.x);
	float aa = max(fwidth(d), 0.0015);
	float core = 1.0 - smoothstep(core_ratio - aa, core_ratio + aa, d);
	float glow = exp(-d * d * glow_power) * (1.0 - smoothstep(0.70, 1.0, d));
	// Charge running down the bolt keeps the held frames from looking like a still image.
	float flow = 0.86 + 0.14 * sin(bolt_uv.y * 46.0 - TIME * flow_speed);
	ALBEDO = (core_color * core * core_gain + glow_color * glow * glow_gain) * energy * flow * bolt_data.y;
	ALPHA = 1.0;
}
