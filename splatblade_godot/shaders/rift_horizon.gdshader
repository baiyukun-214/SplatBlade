shader_type sky;
// A cold, layered mountain skyline below a broken belt of light.
float random_cell(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float smooth_noise(vec2 p) {
	vec2 cell=floor(p);
	vec2 u=fract(p);
	u=u*u*(3.-2.*u);
	return mix(mix(random_cell(cell),random_cell(cell+vec2(1.,0.)),u.x),
		mix(random_cell(cell+vec2(0.,1.)),random_cell(cell+1.),u.x),u.y);
}
float stars(vec2 p) {
	vec2 i=floor(p);
	float power=random_cell(i);
	vec2 offset=fract(p)-.5+(vec2(random_cell(i+3.),random_cell(i-23.))-.5)*.63;
	return smoothstep(.89,1.,power)*exp(-dot(offset,offset)*172.);
}
float peaks(vec2 p) {
	float ridge=0.;
	float amp=.096;
	for(int i=0;i<5;i++){
		ridge+=abs(smooth_noise(p)-.52)*amp;
		p=p*2.113+1.67;
		amp*=.47;
	}
	return ridge;
}
void sky() {
	vec3 d=EYEDIR;
	float h=d.y;
	float angle=atan(d.x,-d.z);
	vec2 uv=vec2(angle,h);
	vec3 night=mix(vec3(.040,.046,.165),vec3(.003,.009,.034),smoothstep(-.11,.42,h));
	float curve=.155+.084*sin(angle*5.)+.07*sin(angle*2.);
	float dust=smooth_noise(uv*vec2(5.,12.)+8.)*.47+smooth_noise(uv*38.)*.21+smooth_noise(uv*94.)*.16;
	float delta=h-curve+.12*dust;
	night+=mix(vec3(.27,.062,.34),vec3(.035,.30,.39),.5+.49*sin(6.*angle))*exp(-abs(delta)*14.)*dust;
	night+=vec3(.4,.76,1.)*(stars(uv*88.)*.55+stars(uv*45.)*.9);
	float veil=delta+.12-.029*sin(19.*angle)-.046*smooth_noise(vec2(angle*13.,1.));
	float rays=.26+.74*smooth_noise(vec2(118.*angle-h*23.,3.));
	night+=vec3(.05,.44,.51)*rays*exp(-max(veil,0.)*23.)*smoothstep(-.006,.009,veil);
	float moon=distance(d,normalize(vec3(-.424,.099,-1.)));
	night+=vec3(.30,.56,.73)*exp(-moon*12.);
	night+=vec3(.66,.93,1.)*(1.-smoothstep(.051,.052,moon))*(.75+.25*dust);
	night+=vec3(.24,.60,.62)*(1.-smoothstep(.0002,.001,abs(moon-.069)));
	night=mix(night,vec3(.24,.18,.32),.6*exp(-abs(h+.058)*14.));
	// Distance layers use the direction vector for a continuous 360-degree silhouette.
	for(int i=0;i<3;i++) {
		float f=float(i);
		float y=-.089-.038*f+peaks(d.xz*(12.+f*7.)+f*8.)*1.41;
		vec3 rock=mix(vec3(.084,.098,.227),vec3(.018,.035,.108),.45*f);
		rock+=vec3(.061,.131,.154)*exp(-max(0.,y-h)*74.);
		night=mix(night,rock,1.-smoothstep(y-.0008,y+.0008,h));
	}
	COLOR=mix(night,vec3(.014,.029,.078),1.-smoothstep(-.135,-.072,h));
}
