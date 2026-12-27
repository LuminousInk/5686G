shader_type spatial;
render_mode cull_disabled;
void vertex(){
	vec3 foot = MODEL_MATRIX[3].xyz;
	float moment = max(VERTEX.y-.28,0.);
	float ripple = dot(foot.xz,vec2(.337,.274));
	float breeze = sin(ripple+TIME*1.86)+.28*sin(TIME*3.8-ripple*2.84);
	VERTEX.xz += vec2(.023,.011)*breeze*moment*moment;
}
void fragment(){
	vec3 dye = pow(max(vec3(.0),COLOR.rgb),vec3(2.13));
	ALBEDO = dye;
	ROUGHNESS = .81;
	BACKLIGHT = dye*.31;
}
