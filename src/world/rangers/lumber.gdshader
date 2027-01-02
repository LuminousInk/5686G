shader_type spatial;
uniform sampler2D wear : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D spall : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec2 grain;
varying flat float salt;
void vertex(){
	vec3 side = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	salt = fract(dot(MODEL_MATRIX[3].xyz,vec3(.811,.73,.35)));
	vec3 p = VERTEX*side;
	if(side.x>max(side.y,side.z)) grain = vec2(p.x,abs(NORMAL.y)>.5?p.z:p.y);
	else if(side.y>side.z) grain = vec2(p.y,abs(NORMAL.z)>.5?p.x:p.z);
	else grain = vec2(p.z,abs(NORMAL.y)>.5?p.x:p.y);
}
void fragment(){
	vec2 st = grain*vec2(.18,2.47)+vec2(.2,3.1)*salt;
	vec4 base = texture(wear,st*.57);
	float chip = texture(wear,grain*.43+salt).r;
	vec2 shift = st+vec2(0.,.093*chip+.149*base.g);
	vec4 normal = texture(spall,shift);
	float bark = texture(wear,shift*1.42).g;
	float dark = smoothstep(.1,.41,bark+chip);
	vec3 tint = pow(COLOR.rgb,vec3(2.18));
	ALBEDO = mix(tint,tint*.41+vec3(.129,.094,.063),dark*.68)*(.42+1.38*base.r+.96*bark);
	AO = .86+.12*dark;
	NORMAL_MAP = normal.rgb;
	NORMAL_MAP_DEPTH = .49;
	ROUGHNESS = .87;
}
