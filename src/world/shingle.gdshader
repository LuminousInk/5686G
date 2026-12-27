shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 point;
varying float height;
void vertex(){
	height=VERTEX.y;
	vec3 centre=MODEL_MATRIX[3].xyz;
	VERTEX*=1.-smoothstep(47.,70.,length(centre-CAMERA_POSITION_WORLD));
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 tex=texture(grain,point.xz*1.45+point.y*.41).rgb;
	float base=smoothstep(-.04,.51,height);
	vec3 crust=mix(vec3(.58,.64,.68),vec3(.97,.99,1.),base);
	ALBEDO=COLOR.rgb*crust*(.42+tex*3.38);
	ROUGHNESS=.87;
	SPECULAR=.18;
	AO=.36+.64*base;
}
