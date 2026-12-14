shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform bool center = false;
uniform bool horizontal = false;
uniform float impact = -1.0;
uniform float charge = 0.0;
void fragment() {
	vec2 q = abs(UV - .5) * 2.0;
	float edge = max(q.x,q.y);
	float pulse = 0.5 + 0.5 * sin(TIME * (5.0 + charge * 8.0));
	float rim = smoothstep(.83,.88,edge) * (1.0-smoothstep(.94,.98,edge));
	float tick = step(.60,min(q.x,q.y)) * rim;
	float diamond = 1.0 - smoothstep(.026,.069,abs(q.x + q.y - .56));
	float cross = (1.0 - smoothstep(.05,.085,min(q.x,q.y))) * (1.0 - smoothstep(.28,.53,edge));
	float stripe = step(.69,fract((UV.x+UV.y)*6.0 - TIME*.60)) * smoothstep(.50,.82,edge);
	float glyph = center ? max(diamond,cross) : diamond * .68;
	ALBEDO = mix(vec3(.63,.006,.099),vec3(1.9,.16,.38),rim + stripe * .32);
	ALBEDO += vec3(1.38,.84,.52) * (glyph + tick + charge*.35);
	ALPHA = min(.98, .26 + .12*pulse + rim*.56 + glyph*.75 + stripe*.18);
	// When the mark breaks, only its two axes burn through the deck.
	if (impact >= 0.0) {
		float dist = center ? min(q.x, q.y) : (horizontal ? q.y : q.x);
		float ridge = 1.0 - smoothstep(.014, .095, dist);
		float halo = 1.0 - smoothstep(.02, .47, dist);
		float tail = 1.0 - smoothstep(.24, 1.0, impact);
		ALBEDO = mix(vec3(1.0,.01,.093), vec3(2.6,1.62,.65), ridge);
		ALPHA = clamp(ridge + halo * .8 + .28 * rim, 0.0, 1.0) * tail;
	}
}
