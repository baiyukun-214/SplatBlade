shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform bool fury = false;
void fragment(){
	vec2 p = abs(UV-.5)*2.;
	float edge = max(p.x,p.y);
	float ring = abs(length(p)-.59);
	float pulse = .5+.5*cos(TIME*4.5);
	float rune = min(ring,abs(p.x-p.y)+max(0.,edge-.34));
	float mark = 1.-smoothstep(.031,.055,rune);
	float band = smoothstep(.83,.9,edge);
	vec3 amber = fury ? vec3(1.,.055,.12) : vec3(1.,.11,.018);
	ALBEDO = mix(amber,vec3(1.,.71,.32),mark*.91+band*.34);
	ALPHA = max(.37+.13*pulse,max(band*.96,mark*.95));
}
