shader_type spatial;
render_mode cull_disabled;
uniform float spring = 0.;
uniform sampler2D ripples : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_buffer : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

float bed_depth(vec2 uv, mat4 inv_proj) {
	vec4 point = inv_proj * vec4(uv*2.-1., texture(depth_buffer,uv).r,1.);
	return -point.z / point.w;
}

void fragment() {
	vec2 a = texture(ripples,pos.xz*vec2(.064,.31)+vec2(.025,.013)*TIME).rg-.5;
	vec2 b = texture(ripples,pos.zx*vec2(.153,.043)-vec2(.017,.01)*TIME).rg-.5;
	vec2 ripple = a+b.yx;
	NORMAL = normalize(mat3(VIEW_MATRIX)*vec3(ripple.x*.34,1.,ripple.y*.57));
	float path = max(0.,bed_depth(SCREEN_UV,INV_PROJECTION_MATRIX)+VERTEX.z);
	vec2 uv = SCREEN_UV + ripple*.023*min(path,1.);
	if (bed_depth(uv,INV_PROJECTION_MATRIX)+VERTEX.z < 0.) uv = SCREEN_UV;
	vec3 sediment = mix(texture(scene_color,uv).rgb,vec3(.14,.103,.059),.21);
	vec3 transmittance = exp(-path*vec3(1.32,.84,.68));
	vec3 water = mix(vec3(.019,.043,.034),sediment,transmittance);
	float fresnel = .035+.79*pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),5.);
	float foam = (1.-smoothstep(.015,.29,path))*smoothstep(-.08,.15,ripple.x+ripple.y);
	foam *= smoothstep(.05,.45,path+.065)*.71;
	vec3 tint = mix(vec3(.032,.081,.071),vec3(.123,.177,.216),fresnel);
	water = mix(water,tint,.39);
	water = mix(water,vec3(.012,.179,.161)*(.86+ripple.x*.52),spring*.76*smoothstep(0.,1.55,path));
	ALBEDO = mix(mix(water,vec3(.126,.181,.21),fresnel),vec3(.76,.72,.58),foam);
	ROUGHNESS = .27+foam*.38;
	SPECULAR = .26;
}
