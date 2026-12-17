shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 path;
uniform float head = 0.0;

void vertex() {
	float t = UV.x;
	vec3 axis = path + vec3(0.0,3.6*(1.0-2.0*t),0.0);
	vec3 side = cross(axis,INV_VIEW_MATRIX[2].xyz);
	if (dot(side,side)<0.0001) side = INV_VIEW_MATRIX[0].xyz;
	VERTEX = path*t + vec3(0.0,3.6*t*(1.0-t),0.0)
		+ normalize(side)*(UV.y-0.5)*0.89;
}
void fragment() {
	float t = UV.x;
	float y = (UV.y-0.5)*2.0;
	float sweep = sin(t*TAU*1.35-head*2.4) * sin(t*PI)*0.62;
	float outer = abs(y-sweep);
	float inner = abs(y+sweep);
	float star = abs(fract(t*4.0+0.5)-0.5)*2.6 + abs(y)*0.78;
	float glint = 1.0-smoothstep(0.21,0.36,star);
	float thread = 1.0-smoothstep(0.033,0.13,inner);
	float silk = 1.0-smoothstep(0.06,0.27,outer);
	float edge = 1.0-smoothstep(0.03,0.10,outer);
	float envelope = smoothstep(-0.045,0.035,head-t)*(1.0-smoothstep(0.43,0.96,head-t));
	ALBEDO = mix(vec3(0.29,0.12,0.70),vec3(0.27,1.42,1.05),thread+edge*0.27)
		+ vec3(1.32,1.05,0.55)*glint;
	ALPHA = envelope * clamp(silk*0.92 + thread + glint,0.0,1.0);
}
