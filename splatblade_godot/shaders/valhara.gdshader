shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float charge : hint_range(0,1) = 0.0;
uniform float fury : hint_range(0,1) = 0.0;
uniform float wound : hint_range(0,1) = 0.0;
varying vec3 local;
float random2(vec2 p){
	vec3 a = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}
float sparks(vec2 p, float radius){
	vec2 k = floor(p);
	float seed = random2(k);
	vec2 q = fract(p)-.19-.62*vec2(seed,random2(k.yx+13.91));
	float d = length(q);
	float glow = exp(-d*10.)*.25;
	float size = max(radius,.45*length(fwidth(p)));
	return step(.73,seed)*(1.2+.6*cos(TIME*2.3+seed*92.))*(
		glow+(1.-smoothstep(.0,size,d))*radius/size);
}
void vertex(){
	local = VERTEX;
	VERTEX.z += UV.y * (.09+.08*charge)*sin(3.6*TIME+4.0*abs(VERTEX.x)-2.5*VERTEX.y);
}
void fragment(){
	vec3 n = NORMAL;
	if(dot(n,VIEW)<0.) n=-n;
	NORMAL=n;
	float rim = pow(1.-clamp(dot(n,VIEW),.0,1.),3.);
	vec3 base=COLOR.rgb;
	float patina = random2(floor(local.xy*160.+local.z*33.));
	int region=int(round(UV.x*16.));
	METALLIC=0.12;
	ROUGHNESS=.57;
	vec3 light = base*.24;
	if(region==10){
		vec2 p=vec2(abs(local.x),local.y)+vec2(.05,.13)*local.z;
		float nebula=sin(p.y*5.+p.x*3.8+sin(p.y*2.1-p.x*4.)+TIME*.43);
		float curtain=pow(.5+.5*nebula,4.)*(.42+.58*sin(p.y*3.-.8*TIME)*.5+.29);
		float stars=sparks(p*vec2(4.2,4.6),.12)+.46*sparks(p*11.2,.092);
		base=vec3(.021,.034,.119);
		light=mix(vec3(.006,.014,.073),vec3(.08,.091,.31),UV.y)
			+vec3(.012,.135,.27)*curtain+vec3(.41,.85,1.05)*stars;
		float wave = smoothstep(.27,.72,fract(length(p)*.45-.46*TIME));
		vec3 blaze=vec3(.12,.016,.037)+vec3(.68,.094,.016)*curtain+vec3(1.7,.8,.18)*stars;
		light=mix(light,blaze,fury);
		light*=.59+charge*.68+.15*wave;
		base*=.54;
	} else if(region==13){
		float rib=pow(abs(cos(local.y*19.+local.x*5.)),5.);
		light=mix(vec3(.018,.22,.42),vec3(.86,.124,.04),fury)*(.5+.58*charge+rib*.28);
		base*=.6;
	} else if (region>=5 && region<=7){
		base*=.75+.11*patina;
		METALLIC=.61;
		ROUGHNESS=.36;
		light=base*.21+vec3(.22,.111,.036)*rim;
	} else if(region==8 || region==9 || region==11){
		light=(region==8) ? vec3(3.2,.49,.012) : base*(1.28+charge*1.4);
	} else {
		base*=.53+.11*patina;
		light*=.48;
		float iridescence=.5+.5*cos(local.y*7.+local.x*4.+local.z*6.);
		light+=mix(vec3(.013,.017,.069),vec3(.017,.11,.162),iridescence)*(.18+rim);
	}
	if(region==9 || region==11)light=mix(light,vec3(2.78,.53,.035)*(1.+.37*charge),fury);
	ALBEDO=base;
	EMISSION=light+vec3(.07,.23,.33)*rim*(.26+charge*.72)+vec3(.94,.42,.23)*wound;
}
