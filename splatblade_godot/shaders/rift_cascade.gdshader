shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform float ember : hint_range(0.,1.)=0.;
varying float seed;

float hash(float p) { return fract(sin(p*37.141)*14217.352); }
void vertex() {
	seed=MODEL_MATRIX[3].x;
	float fall=UV.y;
	VERTEX.x+=fall*fall*(.12*sin(TIME*1.48+seed+UV.y*6.0)+VERTEX.x*.39);
	VERTEX.z+=.36*sqrt(fall)+.013*sin(UV.x*21.+TIME);
}
void fragment(){
	float x=UV.x+.009*sin(UV.y*5.+TIME*1.2);
	float y=UV.y;
	float edge=smoothstep(0.,.12,x)*(1.-smoothstep(.88,1.,x));
	float stream=0.;
	for(int i=0;i<3;i++){
		float lane=x*(16.+float(i)*9.);
		float salt=hash(floor(lane)+seed);
		float velocity=sqrt(y)*1.67-TIME*(.64+salt*.41);
		float streak=pow(max(0.,sin(velocity*8.+salt*45.)),4.);
		stream+=streak*(1.-smoothstep(.04,.33,abs(fract(lane)-.5)))*(.3+salt);
	}
	float veil=.23+.1*sin(x*41.+sin(y*5.-TIME*1.9))+.18*exp(-y*22.);
	ALBEDO=mix(vec3(.16,.65,1.),vec3(.92,.34,.58),ember*.83)+stream*.28;
	ALPHA=edge*(1.-smoothstep(.54,.98,y))*min(.85,veil+stream*.56);
}
