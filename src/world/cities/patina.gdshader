shader_type spatial;
uniform sampler2D stone : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grit : hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D orm : repeat_enable,filter_linear_mipmap;
uniform bool enamel;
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
	// Sample the packed linear maps in the same world metres as their albedo.
	vec2 detail_uv = uv*vec2(.2,.21);
	vec3 surface = texture(orm,detail_uv).rgb;
	AO = mix(surface.r,1.,distance_fade);
	ROUGHNESS = mix(clamp(surface.g,.55,.97),.82,distance_fade);
	if(enamel){
		// Intact paint is dielectric. Only chipped areas expose iron.
		float worn = smoothstep(.50,.76,surface.b);
		METALLIC = worn*(1.-distance_fade);
		ROUGHNESS = mix(clamp(surface.g*.85,.24,.9),.65,distance_fade);
		ALBEDO = mix(base*(.61+stone_tone*.74),stone_tone*.76,METALLIC*.76);
	}
	NORMAL_MAP = texture(grit,detail_uv).rgb;
	NORMAL_MAP_DEPTH = (fired ? .74:.46)*(1.-.88*distance_fade);
}
