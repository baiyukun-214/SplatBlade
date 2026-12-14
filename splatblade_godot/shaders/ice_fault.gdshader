shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded, blend_mix;
uniform float spin = 0.;
uniform float bloom = 0.;
uniform float release = 0.;
void fragment(){
	vec2 p=UV*2.-1.;
	float r=length(p);
	float angle=atan(p.y,p.x+.0001)+spin;
	float branch=angle*1.27324 + .119*sin(r*22.+angle*4.) + .08*sin(r*37.);
	float d=abs(fract(branch)-.5)*r;
	float tip=.65+.18*sin(floor(branch)*3.93);
	float depth=(1.-smoothstep(.014,.043,d))*(1.-smoothstep(tip,tip+.18,r));
	float split=(1.-smoothstep(.002,.014,d))*depth;
	float ring=abs(r-.7-.068*cos(8.*angle));
	float glint=(1.-smoothstep(.008,.038,ring))*smoothstep(.12,.71,cos(8.*angle));
	float pulse=sin(TIME*3.3-r*5.)*.18+.68;
	float visible=1.-smoothstep(bloom*.86,bloom,r);
	vec3 seam=mix(vec3(.013,.056,.13),vec3(.42,1.28,1.46),split);
	ALBEDO=mix(seam,vec3(1.33,.42,.025),glint);
	EMISSION=glint*vec3(1.46,.81,.16)*pulse+vec3(.25,.87,1.02)*release;
	ALPHA=visible*clamp(depth*.97+glint+exp(-r*4.)*.61,0.,1.)*(1.-release);
}
