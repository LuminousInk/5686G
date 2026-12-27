shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weathering : repeat_enable, filter_linear_mipmap;
varying float fold;
void vertex(){
	float u = UV.x;
	float phase = TIME*2.5-7.4*u+UV.y*.51+MODEL_MATRIX[3].z;
	fold = sin(phase)+.34*sin(phase*2.61);
	float free_edge = u*u*(3.-2.*u);
	VERTEX.x += fold*free_edge*.31;
	VERTEX.y += free_edge*(.13*sin(phase*1.61)-.52);
	VERTEX.z -= free_edge*(.27+.18*cos(phase));
}
void fragment(){
	float dust = texture(weathering,UV*vec2(1.13,.71)).b;
	if (UV.x>.69+.14*abs(sin(UV.y*35.))+.32*dust) discard;
	float stripe = (1.-smoothstep(.044,.061,abs(UV.y-.68)))*smoothstep(.19,.41,dust);
	vec3 tint = mix(vec3(.246,.039,.017),vec3(.558,.384,.156),stripe);
	ALBEDO = tint * (.48+.94*dust)*(.85+.17*fold);
	ROUGHNESS = .98;
	SPECULAR = .08;
}
