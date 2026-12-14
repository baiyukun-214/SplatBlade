shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float power=0.0;
uniform float wound=0.0;
uniform float fracture=0.0;
uniform float vanish=0.0;
uniform float spent=0.0;
uniform vec3 current : source_color = vec3(.2,.87,1.);
varying vec3 local;
void vertex(){
	local=VERTEX;
	float gust=sin(TIME*3.+VERTEX.y*4.3+VERTEX.x*3.2);
	VERTEX.z-=UV.y*UV.y*(.11+.045*gust+.19*power);
	VERTEX.x+=UV.y*(.032*gust+.028*cos(2.1*TIME-4.*VERTEX.y));
}
void fragment(){
	vec3 n=NORMAL;
	if(dot(n,VIEW)<0.) n=-n;
	NORMAL=n;
	int region=int(round(UV.x*16.));
	float rim=pow(1.-max(dot(n,VIEW),0.),2.7);
	vec3 metal=COLOR.rgb;
	float phase=sin(12.*local.y+5.*local.z-TIME*3.);
	float value=fract(sin(dot(floor(local.xy*245.+local.z*52.),vec2(24.43,19.06)))*4832.);
	if(vanish>0. && value<vanish) discard;
	vec3 light=metal*.21+rim*vec3(.049,.136,.188);
	METALLIC=.51;
	ROUGHNESS=.41;
	if(region==6 || region==7 || region==11){
		metal*=.41;
		float intensity=(region==11 ? 1.65 : (region==7 ? 1.13 : .36));
		vec3 hue=(region==11 ? vec3(.17,.26,1.2) : current);
		light+=hue*(intensity*(.68+power*.68+phase*.12)+rim*.43)*(1.-.8*fracture);
		METALLIC=.17;
		ROUGHNESS=.22;
	}else if(region==8 || region==9){
		METALLIC=.0;
		ROUGHNESS=.95;
		light+=vec3(.057,.032,.13)*UV.y;
	}else if(region>1){
		// Brush marks cross the hammered plates. Let the brightest ridges
		// retain the cold reflected sky rather than whitening the entire suit.
		float striation=sin(943.*local.y+sin(75.*local.x)*.72);
		float edge=smoothstep(.25,.95,rim);
		metal*=.58+.22*value+.032*striation;
		metal*=region==4 ? .73 : 1.;
		metal+=edge*vec3(.04,.071,.093);
		ROUGHNESS=.28+.155*value;
		light+=vec3(.12,.21,.34)*(.11+rim*.41);
		light+=current*max(.0,phase)*power*.092;
	}
	ALBEDO=metal*(1.-spent*.77);
	EMISSION=light*(1.-spent*.81)+vec3(1.75,2.2,2.5)*wound + vec3(.2,.69,.89)*vanish;
}
