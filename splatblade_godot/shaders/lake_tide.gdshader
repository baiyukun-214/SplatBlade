shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform vec3 dye : source_color = vec3(1.0,0.18,0.2);
uniform bool vertical = false;
uniform bool shelter = false;
uniform bool harbor = false;
void fragment(){
	vec2 p = vertical ? UV.yx : UV;
	vec2 q=abs(p-0.5);
	float t=TIME*1.1;
	float edge=max(q.x,q.y);
	float rim=smoothstep(.431,.455,edge)*(1.-smoothstep(.471,.49,edge));
	float current=abs(fract(2.0*p.x-1.45*q.y-t)-.5);
	float sweep=(1.-smoothstep(.04,.106,current))*(1.-smoothstep(.16,.39,q.y));
	float crystal=abs(q.x+q.y-.256);
	float rune=1.-smoothstep(.012,.036,crystal);
	if(shelter){
		float circle=1.-smoothstep(.007,.026,abs(length(q)-.327));
		float star=1.-smoothstep(.92,1.,sqrt(q.x*3.25)+sqrt(q.y*3.25));
		rune=max(circle,star);
		sweep=0.;
	}else if(harbor){
		rune=max(rune,(1.-smoothstep(.03,.053,min(q.x,q.y)))*(1.-smoothstep(.12,.154,edge)));
	}else{
		rune=max(rune,(1.-smoothstep(.022,.06,abs(q.x-q.y)))*(1.-smoothstep(.105,.16,edge)));
	}
	float shine=.7+.28*sin(4.4*TIME);
	ALBEDO=mix(dye*vec3(.46,.34,.52),dye*1.38,max(max(rim,sweep),rune));
	EMISSION=dye*(sweep*.64+rim*shine+rune*1.42);
	ALPHA=clamp(.39+rim*.6+rune*.6+.19*sweep,0.,1.)*(1.-smoothstep(.49,.5,edge));
}
