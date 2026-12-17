shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform vec3 tone : source_color;
uniform float clock_time = 0.;
uniform float opacity = 1.;
uniform int form = 0;
uniform bool fury;
uniform bool quiet;
varying float fade;

void vertex(){
	fade = 1.;
	if(form==3){
		float age = max(0., clock_time - INSTANCE_CUSTOM.r);
		float t = min(age/.51,1.);
		float lift = (1.-t)*t*4.;
		VERTEX *= .23 + .86*lift;
		vec3 reach = normalize(vec3(INSTANCE_CUSTOM.b*2.-1.,1.12,INSTANCE_CUSTOM.a*2.-1.));
		vec3 arc = vec3(reach.x*t, lift*INSTANCE_CUSTOM.g, reach.z*t);
		// Cancel each instance's rotation and scale for the ballistic offset.
		VERTEX += inverse(mat3(MODEL_MATRIX)) * (arc*(fury ? 1.54 : 1.15));
		fade = smoothstep(0.,.08,t)*(1.-smoothstep(.56,1.,t));
	} else if(form==0){
		float t=VERTEX.y+.5;
		float ripple=sin(t*23.-clock_time*(quiet ? 13. : 29.)+UV.x*18.85);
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
		float braid = fury ? 3. : 2.;
		float wave=sin(v*(fury ? 16. : 9.)-clock_time*(quiet ? 9. : 19.)+6.283*p.x*braid);
		float mist=sin(19.*v+clock_time*21.-6.283*p.x*5.);
		flux=.14+.72*pow(.5+.5*wave,3.)+.20*pow(.5+.5*mist,3.);
		flux*=.96+.12*cos(42.*v-clock_time*22.);
		if(fury)flux+=.21*smoothstep(.65,1.,sin(v*37.-clock_time*25.));
	} else if(form==1){
		float tongues=sin(43.98*p.x+v*4.+clock_time*8.);
		flux=pow(1.-v,1.7)*(.53+.67*tongues*tongues);
	} else if(form==3) {
		flux = .58 + .4*v;
	} else {
		float rim=abs(dot(normalize(NORMAL),VIEW));
		flux=.21+.62*pow(rim,4.);
	}
	vec3 highlight = mix(tone,vec3(1.,.91,.75),form==2 ? .76 : .27);
	ALBEDO=mix(tone,highlight,smoothstep(.46,1.05,flux))*(.94+flux*.22);
	ALPHA=fade*opacity*clamp(flux,0.,1.)*(quiet ? .43 : .90);
}
