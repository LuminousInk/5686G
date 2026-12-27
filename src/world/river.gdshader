shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
varying vec3 pos;

void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

// Forward+ reverse-Z. Reconstruct the opaque bed before offsetting any samples.
float view_depth(vec2 at, mat4 inverse_projection){
	float z=textureLod(scene_depth,at,0.).r;
	vec4 point=inverse_projection*vec4(at*2.-1.,z,1.);
	return -point.z/max(point.w,.00001);
}

void fragment(){
	float bottom=view_depth(SCREEN_UV,INV_PROJECTION_MATRIX);
	float path=clamp(bottom+VERTEX.z,0.,12.);
	float depth=path*clamp(abs(dot(VIEW_MATRIX[1].xyz,VIEW)),.1,1.);
	vec2 drift=vec2(-.037,.006)*TIME;
	vec2 a=texture(ripples,pos.xz*vec2(.078,.36)+drift).rg*2.-1.;
	vec2 b=texture(ripples,pos.zx*vec2(.25,.054)-drift.yx*.64).rg*2.-1.;
	vec2 chop=(a+b.yx)*vec2(.16,.23);
	vec3 wave=normalize(vec3(chop.x,1.,chop.y));
	NORMAL=normalize(mat3(VIEW_MATRIX)*wave);
	float fresnel=.023+.977*pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),5.);
	vec2 bent=SCREEN_UV+NORMAL.xy*.007*smoothstep(.01,.6,path);
	vec2 edge=min(bent,1.-bent);
	float inside=smoothstep(.0,.02,min(edge.x,edge.y));
	float submerged=smoothstep(.01,.18,view_depth(bent,INV_PROJECTION_MATRIX)+VERTEX.z);
	vec2 refracted=mix(SCREEN_UV,bent,submerged*inside);
	vec3 gravel=textureLod(scene_color,refracted,0.).rgb;
	vec3 pass_light=exp(-path*vec3(1.52,1.03,1.22));
	vec3 silt=mix(vec3(.117,.095,.049),vec3(.028,.055,.047),smoothstep(.03,1.45,depth));
	float lace=1.-smoothstep(.008,.14,abs(depth-.072-.09*a.y));
	float foam=lace*smoothstep(.025,.34,a.x+b.y)*.46;
	ALBEDO=mix(silt*(1.-pass_light),vec3(.52,.46,.32),foam);
	EMISSION=gravel*pass_light*(1.-fresnel)*(1.-foam);
	ROUGHNESS=clamp(.19+.10*b.y+foam,.12,.62);
	SPECULAR=.29;
	ALPHA=smoothstep(.0,.052,path);
}
