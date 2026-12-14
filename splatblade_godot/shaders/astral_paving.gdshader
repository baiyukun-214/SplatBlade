shader_type spatial;
// Enamel inlays are registered in world space across the sixty separate stone blocks.
uniform sampler2D grit : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float ember=0.;
varying vec3 w;
varying vec3 n;
float ink(float d,float width){
	float aa=clamp(fwidth(d),.001,.023);
	return 1.-smoothstep(width,width+aa,abs(d));
}
void vertex(){
	w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// Top, bevel and riser use separate finish levels.
	n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 p=w.xz;
	float r=length(p);
	vec2 q=abs(fract(p/1.45)-.5)*2.;
	float border=max(q.x,q.y);
	vec2 cell=floor(p/1.45);
	float block=fract(sin(dot(cell,vec2(21.412,46.1)))*213.512);
	vec2 uv=p*.156+vec2(block,block*.48);
	vec3 stone=texture(grit,uv).rgb;
	vec3 detail=texture(grit,uv.yx*2.73).rgb;
	float patina=smoothstep(.21,.79,stone.b+.17*(detail.r-.5));
	float fleck=smoothstep(.2,.82,stone.r*.65+detail.r*.35);
	float bevel=1.-smoothstep(.86,.98,border);
	vec3 base=mix(vec3(.047,.066,.103),vec3(.19,.24,.275),patina);
	vec3 slab=mix(base,vec3(.045,.16,.175),block*.36);
	slab*=.41+.38*bevel+.42*fleck+block*.14;
	slab=mix(slab,slab*vec3(1.33,.71,.90),ember);
	slab+=vec3(.043,.053,.06)*smoothstep(.7,1.84,w.y);
	float quartz=smoothstep(.125,.35,stone.g);
	float fissure=smoothstep(.33,.68,stone.g);
	slab=mix(slab,vec3(.37,.44,.43),quartz*.34);
	slab*=1.-fissure*.84;
	float age=smoothstep(.55,.88,detail.b+.10*stone.g);
	slab+=vec3(.045,.055,.061)*age;
	float angle=atan(p.y,p.x);
	float arc=max(ink(r-2.98,.025),ink(r-3.134,.018));
	arc=max(arc,ink(r-1.69,.013));
	float ticks=step(.78,cos(64.*angle))*step(2.73,r)*step(r,2.988);
	float spike=abs(fract(angle*1.2732395+.5)-.5);
	float compass=ink(spike*2.+r*.379-1.,.019)*smoothstep(.55,.81,r);
	float rim=ink(border-.835,.008)*(.36+.32*step(.63,min(q.x,q.y)));
	float trim=max(rim,max(compass,max(arc,ticks)));
	float stud=ink(length(q-vec2(.771))-.044,.028);
	float gold=max(trim*.69,stud);
	float gem=ink(r-2.84,.022)*step(.33,cos(8.*angle));
	float top=step(.91,n.y);
	float chamfer=step(.39,n.y)-top;
	gold*=1.-age*.59;
	vec3 wall=mix(vec3(.033,.049,.067),slab*.74,patina);
	ALBEDO=mix(wall,mix(slab,vec3(.64,.39,.141),gold),top);
	ALBEDO+=vec3(.092,.122,.133)*chamfer*(.55+fleck);
	float height=stone.r*.54+detail.r*.14-fissure*.26+gold*.22;
	vec3 dx=dFdx(VERTEX);
	vec3 dy=dFdy(VERTEX);
	vec3 a=cross(dy,NORMAL);
	vec3 b=cross(NORMAL,dx);
	float det=dot(dx,a);
	vec3 relief=dFdx(height)*a+dFdy(height)*b;
	NORMAL=normalize(NORMAL-.009*top*sign(det)*relief/max(.000005,abs(det)));
	ROUGHNESS=mix(.88-.29*patina,.35,gold*top);
	METALLIC=gold*top*.76;
	vec3 fire=mix(vec3(.046,.32,.38),vec3(1.,.101,.032),ember);
	float sweep=pow(max(cos(angle*3.-TIME*.41),0.),10.);
	EMISSION=top*(fire*(gem+arc*.52+compass*.42)*(.65+sweep)+vec3(.07,.044,.016)*gold);
}
