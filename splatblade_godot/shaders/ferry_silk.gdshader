shader_type spatial;
render_mode cull_disabled;
uniform vec3 dye: source_color;
uniform vec3 trim: source_color;
uniform float offset;
void vertex(){
	// The cloth only bows between the six fixed ribs.
	float arch=sin(UV.x*PI);
	VERTEX.z+=arch*abs(sin(UV.y*6.*PI))*.069*sin(TIME*2.6+UV.x*4.+offset);
}
float seam(float d,float width){
	return 1.-smoothstep(width,width+.009,abs(d));
}
void fragment(){
	vec2 p=UV-.5;
	float hem=max(abs(p.x),abs(p.y));
	float rib=abs(fract(UV.y*6.)-.5);
	float fold=1.-smoothstep(.28,.52,rib);
	float a=atan(p.y,p.x+.0001);
	float r=length(p);
	float star=abs(p.x)*abs(p.y)*21.+r;
	float emblem=seam(r-.239,.008)+seam(star-.31,.042)+seam(star-.14,.072);
	emblem+=seam(r-.283,.026)*smoothstep(.27,.38,cos(12.*a));
	float weave=.95+.05*cos(floor(151.*UV.x)*PI+floor(147.*UV.y)*PI);
	float gold=max(seam(hem-.43,.012)+step(.48,hem),emblem);
	vec3 silk=mix(dye,trim,.28*UV.y+.15*fold);
	silk=mix(silk,trim,clamp(gold,0.,1.))*weave;
	silk*=1.-.35*smoothstep(.421,.49,rib);
	ALBEDO=silk;
	EMISSION=silk*(.19+.29*min(1.,emblem));
	ROUGHNESS=.87;
}
