shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float age = 0.;
uniform int pass_id = 0;
uniform bool quiet;
const vec3 AMBER = vec3(1.5,.77,.17);
const vec3 TEAL = vec3(.05,1.08,.85);
float band(float d, float w) {
	return 1. - smoothstep(w,w + .012,abs(d));
}
void fragment() {
	vec3 col = AMBER;
	float weight;
	if (pass_id==0) {
		// Three echoes curve between the gold station and the dragon.
		float e = abs(UV.y * 2. - 1.);
		float head = age * 2.36 - UV.x;
		float envelope = smoothstep(-.05,.035,head) * (1.-smoothstep(.08,.81,head));
		weight = envelope * (.79 * band(e,.15) + .44 * pow(1.-e,2.));
		weight += .74 * (1. - smoothstep(.01,.08,abs(head)+e*.074));
		col = mix(AMBER,vec3(1.5,1.42,.93),band(head,.06));
	} else {
		vec2 p = UV * 2. - 1.;
		float r = length(p);
		float a = atan(p.y, p.x + .00001);
		if (pass_id==1) {
			float t = min(1.,age*1.55);
			float ring = .28 + .66 * (1. - (1.-t)*(1.-t));
			float ticks = smoothstep(.91,.99,cos(24.*a + t*2.));
			float star = abs(sin(a*4.))*.33 + r;
			weight = max(band(r-ring,.017),band(r-.61,.014)+ticks*band(r-.73,.085));
			weight += .74 * band(star-.56,.018);
			weight *= 1.-smoothstep(.25,1.,t);
		} else {
			// Bronze arcs split into three groups of turquoise splinters.
			float t = clamp((age-.36)*1.54,0.,1.);
			float spread = 1.-pow(1.-t,3.);
			float dial = .28 + .56*spread;
			float stroke = band(r-dial,.012) * smoothstep(-.65,-.35,cos(3.*a+spread*2.));
			float inner = band(r-.71*dial,.012) * smoothstep(.18,.37,cos(6.*a-spread*2.));
			float blade = max(0.,1.-abs(sin(9.*a+.5*spread))*5.);
			float shard = blade * band(r-.78*dial,.12*blade);
			float point = abs(p.x*p.y)*14. + r;
			weight = max(stroke+inner+shard, 1.-smoothstep(.10,.83,point+spread*.4));
			weight *= smoothstep(0.,.14,t) * (1.-smoothstep(.39,.98,t));
			float flecks = smoothstep(.955,.999,cos(15.*a-spread*1.3)) * band(r-dial-.116,.028);
			weight += flecks * smoothstep(.18,.4,t) * (1.-smoothstep(.51,.94,t));
			col = mix(TEAL,AMBER,max(flecks,inner));
		}
	}
	ALBEDO = col;
	ALPHA = min(1.,weight) * (quiet ? .39 : .96);
}
