shader_type spatial;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 local;
void vertex(){
	local=VERTEX;
}
void fragment(){
	float angle=atan(local.x,local.z);
	vec2 uv=vec2(angle*.56,local.y*.57);
	float age=texture(grain,uv*.83).r;
	float fleck=texture(grain,uv*5.3).r;
	float oxide=smoothstep(.22,.37,age+fleck*.22);
	float band=1.-smoothstep(.015,.036,abs(fract(local.y*6.)-.5));
	float fluting=pow(max(cos(angle*16.),0.),4.);
	vec3 metal=mix(vec3(.15,.065,.026),vec3(.70,.37,.11),.4+fleck+.18*fluting);
	ALBEDO=mix(mix(metal,vec3(.022,.19,.178),oxide),vec3(.55,.27,.076),band*.67);
	ROUGHNESS=.37+.46*oxide;
	METALLIC=.75-.4*oxide;
	EMISSION=ALBEDO*.095;
}
