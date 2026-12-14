shader_type spatial;
uniform vec3 wool : source_color;
void fragment() {
	vec2 p=UV-.5;
	float u=abs(p.x);
	float v=abs(p.y);
	vec2 q=abs(fract(vec2(UV.x*2.,UV.y*4.))-.5);
	float border=abs(u-.446);
	float endline=abs(v-.472);
	float lozenge=abs(q.x+q.y-.35);
	float pattern=1.-smoothstep(.008,.02,lozenge);
	float star=abs(q.x-q.y)*.45+min(q.x,q.y);
	float mark=1.-smoothstep(.072,.084,star);
	float edge=1.-smoothstep(.004,.009,min(border,endline));
	float band=step(.36,u)*step(u,.414)*(.55+.45*cos(UV.y*262.));
	vec3 color=mix(wool,vec3(.62,.36,.124),max(max(mark*.43,pattern*.62)*step(u,.34),max(band,edge)));
	ALBEDO=color*(.91+.055*cos(p.x*473.)+.045*cos(p.y*712.));
	ROUGHNESS=.96;
}
