shader_type spatial;
render_mode cull_disabled;
uniform bool ice = false;
uniform bool bay = false;
uniform float passage = 0.0;
uniform bool dial = false;
uniform float needle = -1.57;
uniform float answer = 0.;
uniform bool snowbank = false;
varying vec3 world;

vec2 hash2(vec2 p) {
	vec3 a = fract(p.xyx * vec3(.1031,.1030,.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.xx + a.yz) * a.zy);
}
float noise2(vec2 p) {
	vec2 u = fract(p);
	vec2 q = floor(p);
	u = u * u * (3. - 2. * u);
	return mix(mix(hash2(q).x, hash2(q + vec2(1,0)).x, u.x),
		mix(hash2(q + vec2(0,1)).x, hash2(q + vec2(1,1)).x, u.x),u.y);
}
float split_ice(vec2 p) {
	vec2 f = fract(p);
	vec2 q = floor(p);
	vec2 dist = vec2(10.);
	for (int i = -1; i <= 1; ++i) {
		for (int j = -1; j <= 1; ++j) {
			vec2 n = vec2(float(i),float(j));
			vec2 d = n + hash2(q+n) - f;
			float r = dot(d,d);
			dist = vec2(min(dist.x,r), min(max(dist.x,r),dist.y));
		}
	}
	return dist.y - dist.x;
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
void fragment() {
	vec2 p = world.xz;
	float s = noise2(p*.69);
	float n = noise2(p*3.2);
	float fleck = noise2(p*24.);
	if (ice) {
		vec3 ray = normalize(world - CAMERA_POSITION_WORLD);
		float frost = noise2(p*.27 + n*.12);
		float lines = split_ice(p * vec2(.22,.29) + .06*s + .009*n);
		float width = max(.002, fwidth(lines)*.65);
		float vein = 1. - smoothstep(.001,.003+width,lines);
		float sheen = noise2(p*vec2(.38,5.2) + vec2(0,TIME*.17));
		float streak = sin(ray.x*13. + sin(p.y*.7)*.28 + TIME*.137 + .65*sheen);
		float glow = pow(max(0.,streak),4.) * (.32 + frost*.62);
		vec3 body = mix(vec3(.012,.061,.135),vec3(.054,.276,.382),s*.42 + frost*.58);
		body += vec3(.043,.27,.23)*glow + vec3(.045,.083,.133) * sheen * sheen;
		body += vec3(.25,.53,.61) * (vein*.74 + exp(-lines*29.)*.28) * smoothstep(.16,.67,n*.3+frost*.7);
		body = mix(body,vec3(.22,.39,.53),smoothstep(24.,55.,length(p)));
		if (bay) {
			// Frost scraped off a shallow submerged road. Refraction gives
			// the trapped stones and the light another layer below the cracks.
			vec2 under = p + ray.xz * (.25 + .09*s) + .045 * vec2(n, sheen);
			float depth = -under.y;
			float bend = smoothstep(4., 17., depth);
			float d = abs(under.x - mix(2.43,6.35,bend));
			float reach = smoothstep(3.9,5.9,depth)*(1.-smoothstep(17.,20.,depth));
			float band = abs(d-1.02);
			float seam = abs(fract(depth*.81)-.5);
			float course = smoothstep(.016,.07,seam) * (1.-smoothstep(.13,.21,band));
			float pale = exp(-d*1.7) + .51*exp(-band*11.);
			body = mix(body,body*vec3(.41,.71,.88),reach*(1.-smoothstep(.84,1.37,d)));
			body += vec3(.09,.2,.21)*course*reach*(.46+n);
			float wake = 1.-smoothstep(2.+passage*18.,4.+passage*18.,depth);
			float dust = smoothstep(.77,.99,fleck) * (1.-smoothstep(0.,1.07,d));
			body += vec3(1.65,.81,.21)*reach*wake*(course*.59+pow(pale,2.)*.51+dust);
			for(int i=0;i<3;i++) {
				vec2 lantern = i==0 ? vec2(3.51,-7.96) : (i==1 ? vec2(5.22,-11.75) : vec2(6.35,-15.61));
				vec2 reflected = under-lantern;
				reflected.x += (.5-sheen)*.18;
				float warmth = exp(-length(reflected*vec2(1.81,.83))*1.58);
				body += vec3(1.6,.72,.09)*warmth*passage*(.4+sheen);
			}
			float light = abs(under.x-6.35+.18*sheen);
			body += vec3(.08,.32,.27)*exp(-light*1.72)*smoothstep(16.,20.,depth)*pow(sheen,2.);
		}
		if (dial) {
			// Brass arcs and a compass rose trapped below the fractures.
			vec2 q = p + vec2(0.,.57) + ray.xz*.095 + .012*(n-.5);
			float r = length(q);
			float a = atan(q.y,q.x+.00001);
			float tick = smoothstep(.945,1.,cos(48.*a)) * (1.-smoothstep(.045,.08,abs(r-2.26)));
			float circles = min(abs(r-2.39), min(abs(r-2.14), abs(r-.46)));
			float point = abs(r-(.54+pow(abs(cos(4.*a)),12.)*(1.04+.38*cos(4.*a))));
			float etch = 1.-smoothstep(.005,.034,min(circles,point));
			float wedge = abs(sin(a-needle))*r;
			float pointer = (1. - smoothstep(.012,.044,wedge - .068*(1.-r*.49)))
				* step(.0,cos(a-needle)) * (1.-smoothstep(1.93,2.18,r));
			float aura = exp(-abs(r-2.25)*5.) + exp(-r*1.7);
			body = body*vec3(.62,.75,.91) + vec3(.44,.38,.18)*max(etch,tick)*(.22+.49*n);
			body += vec3(.61,.48,.16)*pointer*(.52+answer) + vec3(.15,.89,.9)*answer*(aura+etch);
		}
		ALBEDO = body*.38;
		EMISSION = body*.57;
		ROUGHNESS = .37;
	} else {
		float edge = abs(p.y - 1.66 + .24*sin(p.x*1.07) + .15*s);
		float trail = 1. - smoothstep(.62,1.65,edge + (n-.5)*.6);
		vec3 tint = mix(vec3(.48,.62,.81),vec3(.20,.30,.43),trail*(.66 + .24*s));
		if (snowbank) { tint = mix(vec3(.21,.35,.53), vec3(.53,.66,.85), smoothstep(.29,.83,s*.74+.26*n)); }
		float drift = noise2(p * vec2(.63,3.47) + vec2(s*.77,n*.34));
		float wind = smoothstep(.58,.92,drift+.125*n);
		vec3 blue = mix(vec3(.066,.159,.276),tint,.73+.27*s);
		ALBEDO = mix(blue,vec3(.67,.78,.86),wind*.58)*(.78+s*.13+n*.14+fleck*.093);
		ROUGHNESS = .96;
		EMISSION = vec3(.10,.18,.24) * smoothstep(.92,.995,fleck) * (.5+.5*sin(TIME * 2. + p.x*5.));
	}
}
