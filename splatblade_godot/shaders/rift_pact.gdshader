shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float age;
uniform float delay;
uniform float arrival = 99.;
uniform int kind;
uniform bool quiet;
uniform bool flare;
uniform vec3 origin;

void vertex(){
	if(kind==0){
		float t=UV.x;
		vec3 dir=normalize(vec3(.001,.17,0.)-origin);
		vec3 side=normalize(cross(dir,INV_VIEW_MATRIX[2].xyz));
		float swing=sin(t*PI);
		float turn=t*TAU*1.45-age*6.;
		VERTEX=mix(origin,vec3(0.,.17,0.),t);
		VERTEX.y+=swing*(flare?.57:1.24);
		VERTEX+=side*((UV.y-.5)*(flare?1.24:.86)+swing*.15*sin(turn));
	}
}
float mark(float d, float w){
	return 1.-smoothstep(w,w+.017,abs(d));
}
void fragment(){
	float time=age-delay;
	vec3 gold=vec3(1.6,.77,.16);
	vec3 white=vec3(1.63,1.39,.79);
	vec3 edge=flare?vec3(1.33,.129,.032):vec3(.043,.49,.85);
	vec3 ink=flare?gold:vec3(.22,1.3,1.);
	float light=0.;
	vec3 color=ink;
	if(kind==0){
		float t=UV.x;
		float v=UV.y*2.-1.;
		float head=age<arrival?clamp(1.+time*4.6,0.,.98):1.+(age-arrival)*2.55;
		float envelope=smoothstep(-.025,.05,head-t)*(1.-smoothstep(.21,.88,head-t));
		float twist=sin(t*TAU*1.8-age*9.)*.59;
		float filament=mark(v-twist,.042)+mark(v+twist,.027);
		float core=mark(v,.071+.073*sin(t*PI));
		color=mix(mix(edge,ink,filament*.61),white,core);
		light=envelope*(.89*core+.61*filament+.39*pow(1.-abs(v),2.));
	}else if(kind==1){
		vec2 p=UV*2.-1.;
		float a=atan(p.y,p.x+.00001);
		float r=length(p);
		float spread=1.-pow(1.-clamp(time*2.5,0.,1.),3.);
		float radius=.24+spread*.66;
		float ray=cos((a+spread*.26)*(flare?9.:6.));
		float rim=mark(r-radius,.014)+.57*mark(r-radius*.81,.012);
		float shape=flare?pow(max(0.,ray),4.):.5+.5*ray;
		float petal=mark(r-radius*(.39+.4*shape),.021);
		light=(rim+petal+.24*shape)*smoothstep(-.095,.04,time)*(1.-smoothstep(.29,.91,time))*step(r,radius+.04);
		color=mix(edge,ink,clamp(rim+petal,0.,1.));
	}else{
		float y=1.-UV.y;
		float turn=UV.x*TAU;
		float rise=clamp(time*(flare?2.13:1.17),0.,1.);
		float f=turn*(flare?13.:5.)-rise*3.+y*3.4;
		float pattern=cos(f);
		float h=.5+.5*cos(turn*4.+1.);
		float fade=smoothstep(0.,.094,time)*(1.-smoothstep(.32,1.,rise));
		if(flare){
			float taper=.28*(1.-y);
			float blade=smoothstep(.995-taper,.999,pattern);
			float cut=1.-smoothstep(.06,.34,abs(y-rise*(.72+h*.63)));
			light=blade*cut+.41*mark(y-rise*.75,.032);
			color=mix(edge,gold,blade*cut);
		}else{
			float band=.36+.14*cos(turn*3.+rise*6.);
			float ripple=mark(y-rise*band,.014)+mark(y-rise*(band+.15),.009);
			float lantern=abs(fract((f-y*3.4)/TAU)-.5)*7.+abs(y-rise*.91)*8.;
			float gem=mark(lantern-.64,.12);
			light=.47*ripple+gem+.24*(1.-smoothstep(.0,.42,y))*smoothstep(.1,.9,pattern);
			color=mix(ink,white,gem);
		}
		light*=fade;
	}
	ALBEDO=color;
	ALPHA=clamp(light,0.,1.)*(quiet?.51:.94);
}
