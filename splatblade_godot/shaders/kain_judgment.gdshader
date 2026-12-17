shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled;

uniform float phase : hint_range(0,1) = 0.0;
uniform float strength = 0.9;

void vertex() {
	MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.),vec4(0.,1.,0.,0.),vec4(0.,0.,1.,0.),MODELVIEW_MATRIX[3]);
}

vec3 stroke(vec2 p, float t, vec3 tint) {
	float edge = abs(p.y - 0.045 * p.x * p.x);
	float tip = 1.0 - smoothstep(0.54, 1.0, abs(p.x));
	float width = mix(0.005,0.037,tip) * (1.0 - 0.78*t);
	float trail = 1.0 - smoothstep(t*5.0 - 0.95, t*5.0 - 0.72, p.x);
	float core = 1.0 - smoothstep(0.0, width, edge);
	float halo = exp(-edge*19.0);
	return (vec3(1.,0.80,0.55)*core + tint*halo) * tip * trail;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 red = stroke(mat2(vec2(.8,-.6),vec2(.6,.8))*p, phase+.22, vec3(1.,.032,.11));
	vec3 rose = stroke(mat2(vec2(.8,.6),vec2(-.6,.8))*p, phase+.02, vec3(.84,.08,.24));
	ALBEDO = red + rose;
	ALPHA = strength * (1.0 - smoothstep(.25,1.,phase));
}
