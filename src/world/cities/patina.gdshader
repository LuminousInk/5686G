shader_type spatial;
uniform sampler2D stone : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D grit : hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D orm : repeat_enable,filter_linear_mipmap;
uniform bool enamel;
uniform bool fired;
varying vec3 xyz;
varying vec3 axis;
// Cut from a box, so the distance to its corners is known. Drums and domes are not.
uniform bool boxed;
uniform float edge_wear : hint_range(0.0, 1.0) = 1.0;
varying vec3 local;
varying flat vec3 size;
// How much the light rolls round a corner, as if it had been struck off.
uniform float soft_corner : hint_range(0.0, 1.0) = 1.0;
varying flat mat3 sides;


void vertex(){
	xyz = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	size = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	local = VERTEX*size;
	sides = mat3(normalize(MODEL_NORMAL_MATRIX[0]),normalize(MODEL_NORMAL_MATRIX[1]),normalize(MODEL_NORMAL_MATRIX[2]));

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
	float near = (1.-distance_fade)*edge_wear;
	// Soot and dust stay in the pits.
	ALBEDO *= mix(1.,.5+.5*surface.r,near);
	if(boxed){
		// Metres in from each pair of faces. One is 0 on any face, so the middle
		// one is how far off the nearest corner is.
		vec3 in_from = size*.5-abs(local);
		float off = max(min(in_from.x,in_from.y),min(max(in_from.x,in_from.y),in_from.z));
		float band = min(.11,min(size.x,min(size.y,size.z))*.2);
		float seen = clamp(band/(fwidth(off)*1.5+.00001),0.,1.);
		float knocked = (1.-smoothstep(.12,1.,off/max(band,.0001)+(run-.5)*1.1+(stone_tone.g-.5)*.9))*seen*near;
		// The nearest neighbouring face is the one whose inset is the middle one.
		vec3 next = vec3(equal(in_from,vec3(off)))*sign(local);
		float round_band = min(.05,min(size.x,min(size.y,size.z))*.12);
		float rolled = clamp(1.-off/max(round_band,.0001),0.,1.)*clamp(round_band/(fwidth(off)+.00001),0.,1.);
		vec3 over = mat3(VIEW_MATRIX)*(sides*next);
		NORMAL = normalize(NORMAL+over*rolled*rolled*.85*soft_corner*(1.-distance_fade));
		if(enamel){
			// Paint goes first at the corners, then the iron under it shines.
			ALBEDO = mix(ALBEDO,stone_tone*.62+.02,knocked*.8);
			METALLIC = mix(METALLIC,.7,knocked);
			ROUGHNESS = mix(ROUGHNESS,.5,knocked);
		}else{
			ALBEDO = mix(ALBEDO,ALBEDO*1.32+base*.05,knocked*.8);
			ROUGHNESS = mix(ROUGHNESS,.95,knocked);
		}
	}
	NORMAL_MAP = texture(grit,detail_uv).rgb;
	NORMAL_MAP_DEPTH = (fired ? .74:.46)*(1.-.88*distance_fade);
}
