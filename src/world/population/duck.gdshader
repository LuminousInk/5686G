shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grit : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 point;

void vertex(){
	point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	vec2 q = vec2(point.x*.923+point.z*.69,point.y+.39*point.z);
	vec4 soil = texture(grit,q*1.49);
	float weave = sin(q.x*694.1)*cos(q.y*738.3);
	float closeup = 1.-smoothstep(.001,.006,length(fwidth(q)));
	float wear = .715+.495*soil.a+.39*soil.r+.11*weave*closeup;
	ALBEDO = pow(COLOR.rgb,vec3(2.15))*wear*.82;
	ROUGHNESS = .98;
}
