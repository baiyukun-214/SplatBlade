shader_type spatial;
uniform sampler2D grit : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(.51,.54,.59);
uniform float seams = 1.;
varying vec3 world;
varying vec3 n;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
	vec3 normal=normalize(n);
	vec2 p=abs(normal.y)>.55?world.xz:vec2(world.x+world.z,world.y);
	vec2 grid=p/vec2(1.26,.92);
	grid.x+=mod(floor(grid.y),2.)*.5;
	vec2 cell=floor(grid);
	vec2 edge=.5-abs(fract(grid)-.5);
	float d=min(edge.x,edge.y);
	float patch=texture(grit,p*.047).r;
	float grain=texture(grit,p*.28+cell*.013).r;
	float id=fract(dot(cell,vec2(.71,.43)));
	float bevel=smoothstep(.001,.024,d+grain*.019);
	float worn=smoothstep(.014,.026,d)*(1.-smoothstep(.026,.048,d));
	vec3 base=tint*(.65+.42*grain+.49*patch+id*.26);
	vec3 mineral=mix(base,base*vec3(.53,.87,.79),smoothstep(.26,.49,patch+grain*.38));
	ALBEDO=mineral*mix(1.,.35+.65*bevel+(.26+grain)*worn,seams);
	ROUGHNESS=.77+grain*.15;
}
