shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Two silhouettes share the firing axis. The fanned quills close at release.
// World-space width keeps the short hop between neighbours legible as well.
uniform vec3 path;
uniform bool draw_bow = false;
uniform float phase = 0.0;
uniform float fade = 1.0;

void vertex() {
	vec3 across = cross(path, INV_VIEW_MATRIX[2].xyz);
	if (dot(across,across) < 0.00001) across = INV_VIEW_MATRIX[0].xyz;
	vec3 lateral = normalize(across);
	if (draw_bow) {
		vec3 forward = cross(INV_VIEW_MATRIX[2].xyz, lateral);
		VERTEX = forward * (UV.x - 0.5) * 2.3 + lateral * (2.0 * UV.y - 1.0) * 1.46;
	} else {
		VERTEX = path * UV.x + lateral * (2.0 * UV.y - 1.0) * 0.50;
	}
}

float stroke(float x,float w) {
	return 1.0 - smoothstep(w, w + 0.018, abs(x));
}

void fragment() {
	vec2 p = vec2(2.0*UV.x-1.0, abs(2.0*UV.y-1.0));
	float core = 0.0;
	float gold = 0.0;
	float shadow = 0.0;
	float halo = 0.0;
	if (draw_bow) {
		// Curved limbs with slotted feathers and a moving bowstring.
		float open = smoothstep(0.0,0.74,phase);
		float y = p.y / (0.24 + 0.76 * open);
		float limb = p.x - 0.32 + y*y*0.86;
		float thread = p.x + 0.06 + 0.86*open - (0.86*open - 0.26)*y;
		float span = 1.0-smoothstep(0.87,0.97,y);
		float tip = abs(limb-0.01)*0.26 + abs(y-0.84);
		float barb = y - limb*0.39;
		float scallop = fract(barb*5.0);
		float blade = max(abs(limb + 0.13) - 0.225*(1.0-scallop), abs(barb-0.56) - 0.40);
		gold = (stroke(limb,0.047)+stroke(thread,0.008))*span + (1.0-smoothstep(-0.015,0.012,blade));
		core = (stroke(limb,0.012)+stroke(y,0.012)*step(-0.78,p.x)*step(p.x,0.57))*span;
		core += stroke(tip-0.056,0.012) + stroke(blade,0.009);
		shadow = stroke(limb,0.09)*span + stroke(blade,0.028);
		halo = 0.5*stroke(limb,0.19)*span;
	} else {
		float lag = (phase-UV.x)*length(path);
		float tail = 1.0-smoothstep(0.04,3.6,lag);
		float front = smoothstep(-0.07,0.015,lag);
		float point = max(p.y - lag*1.42, lag - 0.26 - p.y*0.29);
		float sweep = p.y - 0.07 - 0.54*sin(clamp(lag*1.94,0.0,PI));
		float shaft = stroke(p.y,0.09) * tail;
		float barb = stroke(sweep,0.032) * (1.0-smoothstep(0.55,1.58,lag));
		core = (shaft + stroke(point,0.039) + 0.45*barb)*front;
		gold = (stroke(p.y,0.22)*tail + 1.0-smoothstep(0.0,0.025,point) + barb)*front;
		shadow = (stroke(p.y,0.29)*tail + stroke(point,0.10) + barb)*front;
		halo = pow(max(0.0,1.0-p.y),2.0)*tail*front;
	}
	vec3 copper = vec3(0.32,0.035,0.008);
	vec3 body = mix(copper, vec3(1.7,0.58,0.045), clamp(gold + halo*0.42,0.0,1.0));
	ALBEDO = mix(body,vec3(2.0,1.68,0.88),clamp(core,0.0,1.0));
	ALPHA = fade * clamp(core+gold+shadow*0.87+halo*0.42,0.0,1.0);
}
