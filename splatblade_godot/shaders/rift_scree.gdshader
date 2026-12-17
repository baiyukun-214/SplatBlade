shader_type spatial;
// Broken limestone flags, chipped along the bed joints. Work in world space
// so the copper track and edges continue over the individually placed treads.
uniform sampler2D grit : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
void fragment() {
	vec2 uv = world.xz;
	vec3 grit0 = texture(grit, uv * .122).rgb;
	float dust = texture(grit, uv * .52).g;
	float scar = texture(grit, uv * .029).r;
	vec2 q = uv / vec2(1.32, .84) + (grit0.rg - .25) * .075;
	q.x += mod(floor(q.y), 2.) * .43;
	vec2 cell = floor(q);
	float seed = fract(dot(cell, vec2(.721, .371)));
	vec2 p = abs(fract(q) - .5);
	float edge = min(.5 - max(p.x, p.y), .92 - p.x - p.y);
	edge -= (dust - .17) * .093;
	float joint = smoothstep(.002, .027, edge);
	float chip = joint * (1. - smoothstep(.022, .058, edge));
	vec3 flag = mix(vec3(.104,.137,.177), vec3(.31,.29,.245), seed * .61 + scar);
	flag *= .50 + dust * .74 + grit0.r * .8 + scar * .43;
	float rim = smoothstep(.85,1.72,abs(uv.y)) * (1. - smoothstep(4.8,6.1,abs(uv.x)));
	flag = mix(flag,flag * vec3(.33,.64,.68),clamp(rim*.65+grit0.b*.61,0.,1.));
	ALBEDO = flag * (.29 + .71 * joint + chip * (.38 + .25 * seed));
	ROUGHNESS = .84 + .11 * scar;
	SPECULAR = .18;
}
