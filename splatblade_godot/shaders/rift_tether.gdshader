shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never;

uniform float cut = 0.;
uniform bool quiet;
// The cylinder's V axis runs from the chest down to the sentinel.
void fragment() {
	float phase = fract(UV.y * 3.0 + TIME * 1.35);
	float packet = smoothstep(0.64, 1.0, phase);
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = smoothstep(0.84,0.99,rim);
	vec3 light = mix(vec3(0.02,0.90,0.82), vec3(0.86,1.0,0.96), packet);
	ALBEDO = mix(vec3(0.015,0.06,0.15), light, core);
	EMISSION = light * core * (0.55+1.6*packet);
	ALPHA = 0.85;
	if (cut > 0.) {
		float distance_to_cut = abs(UV.y - .5)*2. - cut;
		float edge = 1.-smoothstep(.006,.19,distance_to_cut);
		ALBEDO = mix(ALBEDO,vec3(1.,.53,.08),edge);
		EMISSION = (quiet ? .21 : .88)*mix(EMISSION,vec3(1.,.72,.22),edge);
		ALPHA = smoothstep(.0,.06,distance_to_cut)*(1.-cut*.76);
	}
}
