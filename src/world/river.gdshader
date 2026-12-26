shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 a=texture(ripples,pos.xz*vec2(.064,.31)+vec2(.025,.013)*TIME).rg-.5;
	vec2 b=texture(ripples,pos.zx*vec2(.153,.043)-vec2(.017,.01)*TIME).rg-.5;
	vec3 normal=normalize(vec3((a.x+b.y)*.34,1.,(a.y+b.x)*.57));
	NORMAL=normalize(mat3(VIEW_MATRIX)*normal);
	float glint=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	ALBEDO=mix(vec3(.016,.035,.036),vec3(.058,.099,.148),glint);
	ROUGHNESS=.33;
	SPECULAR=.34;
}
