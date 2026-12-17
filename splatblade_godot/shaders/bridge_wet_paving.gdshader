shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/bridge_rain_splashes.gdshaderinc"

uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 deck_position;

void vertex() {
	deck_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 uv = UV * vec2(5.8, 1.35);
	vec3 pigment = texture(stone, uv).rgb;
	float rough = texture(grain, uv).r;
	float broken_film = texture(grain, uv * 0.37 + vec2(0.21, 0.72)).r;
	float pooling = 1.0 - smoothstep(0.34, 0.77, broken_film * 0.72 + rough * 0.28);
	// Colder slabs toward the water. Moss catches in sheltered seams while
	// the worn central track reflects the five lanterns in broken patches.
	vec2 pixel = floor(deck_position*29.0)/29.0;
	float bank = smoothstep(1.18,2.75,abs(pixel.y));
	vec3 mottling = texture(stone,pixel*vec2(.12,.37)+vec2(.58,.12)).rgb;
	float wear = smoothstep(.14,.50,mottling.r+rough*.22);
	float silt = bank*smoothstep(.36,.76,broken_film*.64+rough*.44+wear*.19);
	float luma = dot(pigment, vec3(0.21, 0.72, 0.07));
	vec3 tone = mix(vec3(.24,.315,.43),vec3(.56,.455,.36),wear);
	vec3 slate = mix(pigment,vec3(luma),.54)*tone*(1.0-pooling*.27);
	ALBEDO = mix(slate,vec3(.036,.092,.076)*(.26+1.12*wear),silt*.82);
	vec3 n = texture(relief, uv).rgb;
	n.xy += bridge_rain_ring(deck_position, TIME) * 0.085 * pooling;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = mix(0.80, 0.35, pooling);
	ROUGHNESS = mix(0.62 + 0.14 * rough, 0.33, pooling) + silt*.11;
	// Broken streaks from the five pool lights in the wet cart ruts.
	float x = abs(deck_position.x);
	float dx = min(x,min(abs(x-6.),abs(x-10.5)));
	float spread = max(0.,deck_position.y+2.1);
	float streak = exp(-dx*dx/(.021+spread*.058))*exp(-spread*.73);
	float rut = 1.-smoothstep(.045,.16,abs(abs(deck_position.y)-.71)+rough*.048);
	EMISSION = vec3(.98,.49,.185)*streak*(.061+pooling*.45)*pow(1.-rough,2.)
		+ vec3(.02,.041,.062)*rut*pooling + vec3(.003,.01,.017)*pooling*wear;
	ROUGHNESS *= 1.-.31*rut;
	SPECULAR = 0.39;
}
