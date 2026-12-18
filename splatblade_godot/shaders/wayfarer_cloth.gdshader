shader_type spatial;
render_mode cull_disabled;
uniform vec3 dye : source_color;
uniform vec3 thread_color : source_color = vec3(.97,.75,.39);
uniform float phase = 0.;
uniform float edge_char : hint_range(0.0, 1.0) = 0.0;
void vertex(){
	float flutter=sin(TIME*1.62+phase-UV.y*3.6+UV.x*4.);
	VERTEX.z+=UV.y*(.11+.144*flutter)+.035*sin(UV.x*16.+UV.y*2.);
	VERTEX.x+=.092*UV.y*sin(TIME*1.05+phase);
}
void fragment(){
	vec2 p=UV-.5;
	float v=abs(p.x);
	float hem=UV.y+.32*v;
	if(hem>1. || (hem>.85 && sin(p.x*60.)>.92 && hem>.97)) discard;
	float gold=1.-smoothstep(.008,.015,abs(v-.433));
	gold=max(gold,1.-smoothstep(.009,.016,abs(hem-.94)));
	float star=v*.64+abs(p.y+.11)*1.34;
	gold=max(gold,1.-smoothstep(.01,.019,abs(star-.218)));
	gold=max(gold,1.-smoothstep(.084,.094,star));
	gold=max(gold,(1.-smoothstep(.01,.021,v))*step(abs(p.y+.09),.308));
	vec3 col=mix(dye,thread_color,gold);
	vec3 emit=col*(.055+gold*.16);
	if(edge_char>0.005){
		vec2 quv=(floor(UV*vec2(18.,24.))+.5)/vec2(18.,24.);
		float n=fract(sin(dot(quv,vec2(127.1,311.7)))*43758.5453);
		float edge_d=(1.-quv.y)*0.75+min(quv.x,1.-quv.x)*0.45+(n-0.5)*0.24;
		if(edge_d<edge_char*0.42){discard;}
		if(edge_d<edge_char*0.48){
			col=vec3(0.05,0.04,0.042);
			emit=vec3(0.95,0.34,0.06)*step(0.68,n)*(0.55+0.45*sin(TIME*4.2+n*9.));
		}else if(edge_d<edge_char*0.64){
			col=mix(col,vec3(0.08,0.065,0.06),0.85);
			emit*=0.25;
		}
	}
	ALBEDO=col*(.92+.105*cos(UV.x*17.+UV.y*2.));
	EMISSION=emit;
	ROUGHNESS=.89;
}
