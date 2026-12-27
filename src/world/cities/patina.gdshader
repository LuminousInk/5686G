shader_type spatial;
uniform sampler2D stone : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grit : hint_normal,repeat_enable,filter_linear_mipmap;
uniform bool fired;
varying vec3 xyz;
varying vec3 axis;


void vertex(){
	xyz = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = normalize(MODEL_NORMAL_MATRIX*NORMAL);

}

void fragment(){
	vec2 uv = abs(axis.y)>.64 ? xyz.xz : vec2(abs(axis.x)>.68 ? xyz.z : xyz.x,xyz.y);
	vec3 stone_tone = texture(stone,uv*vec2(.2,.21)).rgb;
	float run = texture(stone,uv*vec2(.26,.12)).r;
	float ash = texture(stone,uv*.037).g;
	float scale = .32 + .68*smoothstep(.01,.35,ash+.4*run);
	vec3 base = pow(COLOR.rgb,vec3(1.85));
	vec3 rock = vec3(.53)+.6*stone_tone+.27*run;
	if(fired) rock = vec3(.23,.26,.26)+1.38*stone_tone;
	float streaks = .4+.6*smoothstep(.01,.33,run+.18*ash);
	float distance_fade = smoothstep(10.,62.,length(VERTEX));
	vec3 finish = rock * mix(scale,streaks,.4);
	ALBEDO = base * mix(finish,vec3(.68),distance_fade*(fired ? .24:.46));
	ROUGHNESS = clamp(.68+.5*stone_tone.r,.62,.99);
	NORMAL_MAP = texture(grit,uv*.24).rgb;
	NORMAL_MAP_DEPTH = (fired ? .9:.43)*(1.-.78*distance_fade);
}
