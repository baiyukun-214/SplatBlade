shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform int strata = 0;
varying vec3 wp;
void vertex(){
	wp=(MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
float hash(vec2 q) {
	vec3 p=fract(vec3(q.xyx)*vec3(0.1031,0.1137,0.0973));
	p+=dot(p,p.yzx+19.19);
	return fract((p.x+p.y)*p.z);
}
float grain(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
void fragment(){
	vec2 p=floor(wp.xz*28.0)/28.0;
	float n=grain(p*0.86);
	float bits=hash(p*28.0);
	float dust=grain(p*5.1)*0.14 + bits*0.048;
	vec3 c;
	if(strata==2){
		vec2 q=vec2(p.x*0.39,p.y*2.82);
		q.x+=floor(q.y)*0.37;
		float v=hash(floor(q));
		float knot=grain(vec2(p.x*2.,p.y*44.+n*9.));
		c=mix(vec3(.048,.032,.032),vec3(.29,.146,.073),.25*v+.57*knot);
		vec2 seam=min(fract(q),1.-fract(q));
		c*=min(seam.x*3.,seam.y)<.049?.46:1.;
		c+=vec3(.31,.40,.56)*smoothstep(.62,.9,n+dust);
	} else if(strata==1){
		vec2 flow=p*vec2(.74,1.1);
		float band=grain(flow+vec2(.0,n*1.42));
		float fissure=abs(fract(p.x*.16+band*.55+p.y*.25+n*.29)-.5);
		float crack=1.-smoothstep(.005,.018,fissure);
		c=mix(vec3(.016,.057,.132),vec3(.097,.385,.455),n*.51+band*.49);
		c+=vec3(.086,.235,.322)*dust+vec3(.33,.53,.56)*crack;
		c+=vec3(.23,.33,.38)*smoothstep(.77,.97,band+dust);
	} else {
		vec2 q=vec2(p.x*.81,p.y*1.46);
		q.x+=floor(q.y)*.481;
		vec2 edge=min(fract(q),1.-fract(q));
		float seam=min(edge.x,edge.y*.63);
		float v=hash(floor(q));
		c=mix(vec3(.025,.046,.093),vec3(.155,.239,.331),.30*v+.52*n+dust);
		c*=mix(.33,1.,smoothstep(.003,.053,seam+bits*.019));
		c+=vec3(.042,.071,.084)*(1.-smoothstep(.005,.032,abs(fract(q.y)-.905)));
		c+=vec3(.28,.35,.40)*smoothstep(.64,.97,n+dust);
	}
	ALBEDO=c;
	ROUGHNESS=.87;
}
