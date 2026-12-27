shader_type spatial;
render_mode unshaded,blend_mix,cull_disabled,depth_draw_never;

uniform bool vapor = false;

float hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	h += dot(h,h.yzx+19.19);
	return fract((h.x+h.y)*h.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
			mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}

void vertex(){
	vec3 y = vec3(0.,1.,0.);
	vec3 x = normalize(cross(y,INV_VIEW_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX*mat4(vec4(x,0.),vec4(y,0.),vec4(cross(x,y),0.),MODEL_MATRIX[3]);
}

void fragment(){
	float rise = 1.-UV.y;
	vec2 p = (UV+vec2(TIME*.013,TIME*.048))*vec2(6.,7.);
	float cell = vnoise(p)*.55+vnoise(p*2.5)*.26+vnoise(p*4.9)*.13+vnoise(p*11.1)*.06;
	float drift = rise*rise*(vapor?.17:.29)+rise*.061*sin(TIME*.54+UV.y*8.);
	float r = (vapor?.116:.039)+rise*.19;
	float f = abs(UV.x-.5-drift+(cell-.5)*rise*.43)/r;
	float alpha = (1.-smoothstep(.08,1.,f))*smoothstep(.19,.71,cell);
	alpha *= smoothstep(.0,.13,rise)*(1.-smoothstep(.19,1.,rise));
	ALBEDO = vapor?vec3(.63,.59,.54):vec3(.093,.065,.047);
	ALPHA = alpha*(vapor?.41:.59);
}
