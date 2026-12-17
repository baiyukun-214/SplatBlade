shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color;
uniform int kind = 0;
uniform float age = 0.0;

float line(float d, float width) {
	return 1.0 - smoothstep(width, width + 0.014, abs(d));
}
void vertex() {
	// CylinderMesh reserves UV rows for caps. Use the open shell's full height.
	if (kind == 2) UV.y = VERTEX.y / 1.52 + 0.5;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float theta = atan(p.y,p.x+0.00001);
	float light = 0.0;
	float core = 0.0;
	if (kind == 0) {
		// Six engraved facets closing around a central star.
		float edge = cos(mod(theta + PI/6.0,PI/3.0) - PI/6.0) * r;
		float rune = cos(6.0*theta + age*2.1);
		light = line(edge-0.79,0.018) + line(edge-0.67,0.009) * step(0.0,rune);
		core = line(r - 0.34 - 0.19*cos(theta*4.0),0.018) + 0.65*line(r-0.19,0.015);
		light += 0.48*max(0.0,1.0-r);
	} else if (kind == 1) {
		// Lamp bloom with a narrow star-shaped glint.
		float petals = abs(cos(3.0*theta + age*0.9));
		light = line(r-0.54*petals,0.017) + line(r-0.79,0.01)*step(0.64,petals);
		core = 1.0 - smoothstep(0.52,0.92,sqrt(abs(p.x)*1.6)+sqrt(abs(p.y)));
		light += 0.94*pow(max(0.0,1.0-r),3.0);
	} else if (kind == 3) {
		// Two inward-pointing chevrons, pulled together as the taunt lands.
		float tip = 0.75 - 0.53*smoothstep(0.1,0.72,age);
		float cut = abs(p.x) - tip - 0.58*abs(p.y);
		float mask = 1.0-smoothstep(0.42,0.60,abs(p.y));
		core = mask*line(cut,0.027);
		light = mask*line(cut-0.18,0.062);
	} else if (kind == 4) {
		float angle = theta - age*0.74;
		float crosshair = abs(sin(angle*2.0));
		light = line(r-0.73,0.013)*step(0.33,crosshair)+line(r-0.54,0.008);
		core = (1.0-smoothstep(0.01,0.16,crosshair))*step(0.18,r)*step(r,0.94);
	} else if (kind == 5) {
		// Two interlocking triangular seals counter-rotate around a spark.
		float a = mod(theta + age * 1.2, TAU / 3.0) - PI / 3.0;
		float b = mod(theta + PI - age * 1.2, TAU / 3.0) - PI / 3.0;
		light = line(r*cos(a)-0.46,0.014) + line(r*cos(b)-0.46,0.013);
		core = line(r-0.25,0.017) + line(r-0.82,0.01)*step(0.84,cos(6.0*theta));
	} else if (kind == 6) {
		// Fold six crystalline arms, each with a fork and a diamond tip.
		float a = mod(theta + PI/6.0 - 0.35*age, PI/3.0) - PI/6.0;
		vec2 q = vec2(cos(a),abs(sin(a))) * r;
		light = line(q.x - q.y - 0.43,0.019) * step(q.y,0.18)
			+ line(abs(q.x-0.78) + 1.6*q.y-0.14,0.017);
		core = line(q.y,0.014)*step(r,0.78) + line(r-0.6,0.011)*step(0.12,q.y);
	} else if (kind == 7) {
		// Gilded solar disc, with four long rays and a shorter second crown.
		float ray = abs(sin(theta*2.0));
		float span = 1.0 - 0.56*sqrt(ray);
		core = line(r-0.39,0.019)+line(ray*r,0.02)*step(r,span);
		light = line(r-0.59,0.009) + line(r-span*0.94,0.014);
		light += 0.76*step(0.95,cos(12.0*theta))*(1.0-smoothstep(0.40,0.72,r));
	} else if (kind == 8) {
		vec2 q = vec2(abs(p.x),p.y);
		float wall = max(q.x-0.61,max(q.y-0.56, -q.y+q.x*0.78-0.79));
		light = line(wall,0.019)+line(wall+0.09,0.012);
		core = line(q.x+abs(q.y)*0.74-0.29,0.024);
	} else if (kind == 9) {
		// A rotating plate with six hollow, pointed leaves. The cut-out
		// centre leaves the sprite and the applied status visible.
		float a = mod(theta + PI/6.0 - 0.85*age, PI/3.0) - PI/6.0;
		vec2 q = r * vec2(cos(a),abs(sin(a)));
		float leaf = abs(q.x-0.69) + 2.15*q.y;
		float edge = cos(mod(theta + PI/6.0 + 0.56*age, PI/3.0)-PI/6.0)*r;
		light = line(edge-0.72,0.017) + line(edge-0.58,0.009);
		light += 0.53*(1.0-smoothstep(0.04,0.22,leaf));
		core = line(leaf-0.24,0.024) + 0.7*line(r-0.39,0.016);
		core += (1.0-smoothstep(0.035,0.086,leaf));
	} else if (kind == 10) {
		// Three swept hooks trace the directions of a relay arc.
		float a = mod(theta + 1.9*age - 1.4*r,TAU/3.0);
		float rim = r + 0.23*a;
		light = line(rim-0.88,0.033) * (1.0-smoothstep(0.06,1.93,a));
		light += 0.67*line(rim-0.74,0.014) * (1.0-smoothstep(0.12,1.32,a));
		core = line(rim-0.88,0.018) * (1.0-smoothstep(0.08,0.81,a));
		core += 1.0-smoothstep(0.045,0.106,length(vec2(a,r-0.88)));
	} else {
		// Shield lattice wraps around an open cylinder. Leave faces visible.
		float band = 0.46 + 0.14*cos(UV.x*TAU*6.0);
		float fall = 1.0 - smoothstep(band,band+0.32,p.y);
		light = 0.135*fall + 0.5*line(cos(UV.x*TAU*3.0),0.05)*fall;
		core = line(p.y-band,0.027)+0.62*line(p.y-band+0.14,0.018);
		light *= smoothstep(-1.0,0.58,p.y);
	}
	ALBEDO = tint * (light*1.65 + core) + vec3(1.5,1.4,1.15)*core;
	ALPHA = (1.0-smoothstep(0.49,1.0,age))*smoothstep(0.0,0.10,age);
}
