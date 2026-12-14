shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float sanctuary=0.;
uniform float ember=0.;
varying vec3 world;
void vertex(){ world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }

float hash(vec2 p){
	vec3 t=fract(vec3(p.xyx)*vec3(.1031,.1067,.0973));
	t+=dot(t,t.yzx+33.33);
	return fract((t.x+t.y)*t.z);
}
float noise(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float cloud(vec2 p){
	float n=0.;
	mat2 turn=mat2(vec2(1.82,1.02),vec2(-1.02,1.82));
	float a=.53;
	for(int i=0;i<5;i++){
		n+=a*noise(p);
		p=turn*p+vec2(2.3,-.6);
		a*=.49;
	}
	return n;
}
void fragment(){
	vec2 p=world.xz*vec2(.101,.134);
	vec2 wind=vec2(TIME*.012,TIME*.004);
	float deep=cloud(p*.72-wind*.4);
	float ridges=cloud(p-wind+deep*.92);
	vec3 abyss=mix(vec3(.022,.032,.098),vec3(.028,.139,.20),smoothstep(.18,.8,deep));
	vec3 upper=mix(vec3(.038,.057,.155),vec3(.129,.29,.45),smoothstep(.45,.86,ridges));
	float falloff=smoothstep(46.,125.,length(world.xz));
	vec3 col=mix(abyss,upper,smoothstep(.32,.61,ridges));
	if (sanctuary>.5){
		float dist=length(world.xz*vec2(.68,1.));
		float edge=smoothstep(8.,21.,dist);
		float contour=sin(world.z*.57+deep*8.+world.x*.14);
		vec3 dawn=mix(vec3(.18,.15,.32),vec3(.52,.124,.18),ember);
		col=mix(col*.39,dawn,edge*smoothstep(.19,.87,ridges)*.8);
		col+=mix(vec3(.03,.24,.33),vec3(.36,.053,.09),ember)*smoothstep(.36,.95,contour)*ridges;
	}
	ALBEDO=mix(col,vec3(.014,.029,.078),falloff);
}
