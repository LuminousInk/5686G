shader_type spatial;
render_mode cull_disabled;
uniform sampler2D current : repeat_enable,filter_linear_mipmap;
varying vec3 stone;

void vertex(){
	stone=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	// The strip coordinates follow the concrete from one weir to the next.
	vec2 track=UV*vec2(.44,.18)-vec2(.017,.53)*TIME;
	vec2 curl=texture(current,track*.54).rg-.5;
	vec3 white=texture(current,track*vec2(.78,1.33)+curl*.35).rgb;
	vec2 grain=texture(current,track*vec2(3.21,2.88)-vec2(.05,.52)*TIME).rg-.5;
	float jet=COLOR.r;
	float impact=COLOR.g;
	float grit=smoothstep(.38,.64,white.r+grain.x*.35);
	float foam=clamp((.45*jet+impact)*(.437+.94*grit+.76*grain.y),0.,1.);
	vec3 water=mix(vec3(.029,.097,.081),vec3(.106,.248,.156),jet+grain.y*.72);
	vec3 flash=vec3(.612,.726,.538);
	vec3 tint=mix(water,flash,foam);
	ALBEDO=tint;
	EMISSION=vec3(.014,.044,.021)*(.45+.52*jet+.14*sin(stone.x*2.23))+tint*foam*.14;
	NORMAL_MAP=vec3(.5+curl*.42+grain*.19,1.);
	ROUGHNESS=.21+.48*foam;
	SPECULAR=.48-.24*foam;
}
