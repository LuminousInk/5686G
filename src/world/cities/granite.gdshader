shader_type spatial;
render_mode cull_disabled;

uniform sampler2D sandstone : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D packed : filter_linear_mipmap;
uniform sampler2D stains : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D flaking : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 masonry;
varying vec3 facing;

void vertex(){
	masonry = VERTEX*length(MODEL_MATRIX[0].xyz);
	facing = NORMAL;
}
void fragment(){
	vec3 stone = texture(sandstone,UV).rgb;
	vec3 gloss = texture(packed,UV).rgb;
	vec2 wall = vec2(abs(facing.z)>abs(facing.x)?masonry.x:masonry.z,masonry.y);
	vec2 u = abs(facing.y)>.64 ? masonry.xz : wall;
	vec4 weather = texture(stains,u*.286);
	vec4 flakes = texture(flaking,.188*u+.17);
	float drip = texture(stains,u*vec2(.52,.071)).a;
	float rain = smoothstep(.52,.781,drip*.72+weather.a*.38);
	float foundation = 1.-smoothstep(.12,3.52,masonry.y+weather.a*.7);
	float chip = smoothstep(.52,.78,flakes.a+.13*rain);
	float copper = smoothstep(.02,.17,stone.g-stone.r);
	vec3 pink = mix(vec3(1.23,.94,.766),vec3(.81,1.12,1.05),copper);
	vec3 wall_color = mix(stone*pink,stone*(.63+flakes.rgb),chip*.38);
	float base = (.788+.53*weather.a)*(1.-.21*rain)*(1.-.47*foundation);
	ALBEDO = wall_color*base;
	ROUGHNESS = clamp(.42+.365*gloss.g+.18*chip-.094*rain,.36,.98);
	NORMAL_MAP = texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH = .88;
	AO = clamp(gloss.r*(.88+.28*weather.a),.38,1.);
}
