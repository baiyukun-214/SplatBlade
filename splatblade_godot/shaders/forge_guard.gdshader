shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Three curved plates unfold from a narrow column at the wearer's feet.
uniform float age = 0.0;
uniform bool forge;
uniform bool quiet;

void vertex() {
	float rise = smoothstep(0.0, 0.29, age);
	float a = (UV.x - 0.5) * (forge ? 3.79 : 2.90);
	a *= mix(0.2, 1.0, rise);
	float r = (forge ? 0.84 : 0.74) + 0.05 * cos(age * 9.0);
	VERTEX = vec3(sin(a) * r, (1.0 - UV.y) * (forge ? 1.48 : 1.27) * rise, cos(a) * r);
}

float fine(float d, float width) {
	return 1.0 - smoothstep(width, width + 0.045, abs(d));
}
void fragment() {
	// Reconstruct the cell coordinates in the fragment stage so a plate's
	// UV seam never stretches a crest across the gap to the next plate.
	vec2 p = vec2(abs(fract(UV.x * 3.0) - 0.5)*2.0, UV.y * 2.0 - 1.0);
	float side = p.x + 0.17 * max(0.0,p.y);
	float top = -p.y + p.x * (forge ? 0.52 : 0.23);
	float bottom = p.y + p.x * 0.53;
	float d = max(max(top,bottom),side);
	float mask = 1.0 - smoothstep(0.89,0.96,d);
	float rim = fine(d - 0.83,0.049);
	float inset = fine(d - 0.66,0.009);
	float crest = fine(p.x * 0.76 + abs(p.y+0.05) - 0.36,0.032);
	crest += (1.0-smoothstep(0.08,0.18,p.x + abs(p.y+0.05)*0.49));
	float filigree = fine(abs(p.y+0.09)-p.x*0.58,0.009) * smoothstep(0.32,0.55,p.x);
	float heat = max(0.0,1.0 - abs(p.y + 3.3 * age - 1.36)*3.2);
	float metal = max(crest,max(rim,0.6 * inset+filigree));
	vec3 dark = forge ? vec3(0.34,0.037,0.012) : vec3(0.014,0.076,0.22);
	vec3 enamel = forge ? vec3(1.0,0.24,0.02) : vec3(0.036,0.58,0.90);
	vec3 gold = forge ? vec3(1.0,0.74,0.16) : vec3(0.56,0.98,1.0);
	vec3 body = mix(dark,enamel,0.12 + 0.45*p.x + heat*0.23);
	vec3 edge = mix(enamel,gold,clamp(rim + crest + heat,0.0,1.0));
	ALBEDO = mix(body,edge * (quiet ? 1.0 : 1.42),clamp(metal,0.0,1.0));
	ALPHA = mask * (0.47 + 0.5 * min(1.0,metal)) * smoothstep(0.0,0.1,age)
		* (1.0-smoothstep(0.54,1.0,age)) * (quiet ? 0.78 : 1.0);
}
