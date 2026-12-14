shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform vec3 tone : source_color;
uniform float clock_time = 0.;
uniform float opacity = 1.;
uniform int form = 0;
void vertex(){
	if(form==0){
		float t=VERTEX.y+.5;
		float ripple=sin(t*23.-clock_time*38.+UV.x*18.85);
		VERTEX.xz*=.89+.095*ripple+.127*sin(t*18.-clock_time*29.);
	} else if(form==1){
		float ripple=sin(UV.x*43.98+clock_time*16.);
		VERTEX.y*=1.+.31*ripple;
	}
}
void fragment(){
	vec2 p=UV;
	float v=1.-p.y;
	float flux=0.;
	if(form==0){
		float wave=sin(v*18.-clock_time*27.+6.283*p.x*3.);
		float mist=sin(19.*v+clock_time*21.-6.283*p.x*5.);
		flux=.14+.72*pow(.5+.5*wave,3.)+.20*pow(.5+.5*mist,3.);
		flux*=.93+.2*cos(42.*v-clock_time*57.);
	} else if(form==1){
		float tongues=sin(43.98*p.x+v*4.+clock_time*8.);
		flux=pow(1.-v,1.7)*(.53+.67*tongues*tongues);
	} else {
		float rim=abs(dot(normalize(NORMAL),VIEW));
		flux=.21+.62*pow(rim,4.);
	}
	vec3 highlight = mix(tone,vec3(1.,.91,.75),form==2 ? .76 : .27);
	ALBEDO=mix(tone,highlight,smoothstep(.46,1.05,flux))*(.94+flux*.22);
	ALPHA=opacity*clamp(flux,0.,1.);
}
