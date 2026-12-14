shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled;
void fragment() {
	vec2 p = UV * 2. - 1.;
	float r = length(p);
	float a = atan(p.y,p.x);
	float rim = abs(r-.86);
	float needles = max(abs(r-.73)-.037, .08-abs(.091*cos(a*12.)));
	float dial = min(needles,min(rim-.014,abs(r-.59)));
	float star = max(min(abs(p.x),abs(p.y))*.9+max(abs(p.x),abs(p.y))*.172-.107, r-.61);
	float spark = min(star,dial-.026);
	float line=1.-smoothstep(.0,.037,spark);
	vec3 gold=mix(vec3(.87,.4,.02),vec3(1.9,1.36,.40),.65+.35*sin(TIME*3.5));
	ALBEDO=mix(vec3(.084,.071,.029),gold,line);
	ALPHA=max(line,.79*(1.-smoothstep(.87,.98,r)));
}
