shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec2 world;
void vertex(){ world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
float hash(vec2 p){
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void fragment(){
	vec2 p=floor(world*26.)/26.;
	float a=sin(p.y*7.9+TIME*1.16+sin(p.x*2.3+TIME*.8));
	float b=cos(p.y*4.8-p.x*.95+sin(p.x*.96+TIME*.38));
	vec2 wave=vec2(p.x*1.4,p.y*13.82+a*.26);
	float sparkle=smoothstep(.77,1.,hash(floor(wave))) * smoothstep(.48,.98,b*.46+a*.54);
	float ribbon=smoothstep(.68,.97,sin(p.x*1.41+a*.36+b*.46));
	vec3 deep=mix(vec3(.009,.031,.077),vec3(.032,.135,.179),.43+.17*b+.11*a+.15*ribbon);
	ALBEDO=deep+sparkle*vec3(.09,.29,.32)+ribbon*vec3(.002,.012,.016);
}
