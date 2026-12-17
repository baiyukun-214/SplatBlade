shader_type spatial;
// Each bank powers one inlaid conductor. Coordinates continue across separate spans.
uniform sampler2D bed : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(.31,.35,.42);
uniform bool west = false;
uniform bool east = false;
uniform bool aligned = false;
varying vec3 w;
varying vec3 n;
float cut(float v,float width){
	return 1.-smoothstep(width,width+clamp(fwidth(v),.001,.04),abs(v));
}
void vertex(){
	w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	float top=step(.76,n.y);
	vec2 p=mix(vec2(w.x+w.z,w.y),w.xz,top);
	vec2 s=p/vec2(1.10,.76);
	// Vary the bond across the terrace. Rows cross the bridge seams.
	s.x+=fract(floor(s.y)*.613)*.88;
	vec2 cell=floor(s);
	float id=fract(dot(cell,vec2(.4327,.71283)));
	vec3 pat=texture(bed,p*.173+id*.217).rgb;
	vec3 vein=texture(bed,p*.05).rgb;
	vec2 q=abs(fract(s)-.5);
	float bevel=smoothstep(.67,.99,q.x+q.y);
	float d=max(q.x,q.y)+.043*(pat.r-.5)+.076*bevel;
	float joint=smoothstep(.458,.509,d);
	float ridge=cut(d-.45,.008);
	float wash=smoothstep(.26,.71,pat.b*.68+vein.b*.32);
	vec3 base=tint*(.47+.58*pat.r+.35*id+.43*wash);
	base*=1.-joint*.59-.34*pat.g;
	base+=vec3(.081,.078,.062)*ridge*wash;
	base=mix(base,base*vec3(.53,1.,.91),.7*smoothstep(.62,.86,vein.b));
	float x=abs(w.x);
	float z=abs(w.z-1.2);
	float bank=step(7.74,x);
	// Mineral deposits at the parapet, furnace soot in the west and a
	// glacial tide line in the east. Leave the walking lanes quiet.
	float rim=max(max(x-15.05,z-1.87),-w.z-3.4);
	float grit=texture(bed,p*.34+vec2(.31,.11)).b;
	float drift=(grit-.5)*.96+(vein.r-.5)*1.45;
	float edge=smoothstep(-.55,1.48,rim+drift)*bank;
	float channel=length(w.xz-(w.x<0.?vec2(-15.2,-1.8):vec2(14.8,-2.5)));
	float contact=bank*(1.-smoothstep(.93,2.07,channel));
	float scale=smoothstep(.46,.72,grit+pat.r*.32);
	float deposit=clamp(edge*(.56+.65*scale)+joint*edge,0.,1.);
	vec3 dusting=w.x<0.?vec3(.041,.021,.018):vec3(.279,.428,.471);
	base=mix(base,dusting*(.71+grit*.58),deposit*.69);
	float worn=smoothstep(.14,.55,grit)*smoothstep(.1,.86,vein.b);
	base*=.68+.51*worn-.39*contact;
	float path=abs(z-.91);
	float strip=step(1.69,x)*step(x,10.52);
	float rail=cut(path-.073,.016)*strip;
	float feed=cut(path,.039)*strip;
	float a=length(w.xz-vec2(0.,1.2));
	float hub=cut(a-1.94,.036);
	float aisle=cut(x-1.693,.025)*step(w.z,-.48);
	float axis=aisle+cut(x-1.70,.021)*step(2.98,w.z);
	float altar=length(w.xz-vec2(0.,-9.8));
	float az=atan(w.z+9.8,w.x);
	float ring=cut(altar-3.21,.026)+cut(altar-3.39,.021);
	float spokes=step(2.97,altar)*step(altar,3.28)*step(.78,cos(32.*az));
	float hardware=clamp(rail+feed+axis+hub+ring+spokes,0.,1.)*top;
	float dust=smoothstep(.19,.67,pat.r);
	bool live=w.x<0.?west:east;
	float sweep=pow(max(0.,cos(x*2.45+TIME*3.9)),11.);
	vec3 amber=vec3(1.,.295,.044);
	vec3 ice=vec3(.055,.62,.90);
	vec3 lamp=w.x<0.?amber:ice;
	float lit=(live?1.:0.)*(feed+hub)*(.56+sweep*1.44);
	float pulse=pow(max(0.,cos(w.z*2.3+TIME*4.5)),8.);
	float vow=(aligned?1.:0.)*((.44+pulse)*aisle+ring*.68+spokes*.53);
	float recess=clamp((1.-smoothstep(.09,.21,path))*strip+.56*(1.-smoothstep(.04,.25,abs(a-1.94))),0.,1.);
	base*=1.-recess*.47*top;
	ALBEDO=mix(base,vec3(.47,.227,.087)*(.57+.68*dust),hardware);
	EMISSION=top*(lamp*lit+vec3(.34,.93,.78)*vow);
	ROUGHNESS=mix(.92-.14*pat.r,.48,hardware);
	METALLIC=.66*hardware;
}
