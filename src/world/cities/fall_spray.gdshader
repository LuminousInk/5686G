shader_type spatial;
render_mode blend_mix,depth_draw_never,cull_disabled,unshaded,shadows_disabled;
uniform sampler2D spume : repeat_enable,filter_linear_mipmap;
varying vec3 fixed_point;

void vertex(){
	fixed_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment(){
	// Wisps are tied to the base of a particular drop. Avoid screen-space fog.
	vec2 air=vec2(fixed_point.x+fixed_point.z*.53,fixed_point.y);
	float curl=texture(spume,air*vec2(.236,.52)-TIME*vec2(.017,.18)).a;
	float haze=texture(spume,air*vec2(.14,.31)-TIME*vec2(.091,.098)+.17*curl).r;
	float roll=smoothstep(.25,.68,haze*.8+curl*.34);
	float edge=smoothstep(0.,.17,UV.x)*(1.-smoothstep(.81,1.,UV.x));
	float column=smoothstep(.01,.26,UV.y)*(1.-smoothstep(.26,.84,UV.y-.28*roll));
	ALBEDO=vec3(.52,.639,.459);
	ALPHA=(.032+.345*roll)*edge*column;
}
