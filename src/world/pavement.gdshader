shader_type spatial;
render_mode cull_disabled;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 pos;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 uv=pos.xz;
	vec3 mixmap=texture(wear,uv*.019).rgb;
	vec3 fine=texture(wear,uv*.27).rgb;
	vec3 broad=texture(wear,uv*.0037).rgb;
	float fracture=(1.-smoothstep(.12,.68,mixmap.g))*smoothstep(.34,.57,broad.r);
	float stone=clamp(.36+fine.b+.32*mixmap.b,0.,1.55);
	vec3 bitumen=vec3(.069,.061,.056)*stone;
	float paint=step(.6,COLOR.r)*(smoothstep(.21,.57,fine.b)*smoothstep(.22,.52,mixmap.r));
	vec3 worn=mix(bitumen,pow(COLOR.rgb,vec3(2.2)),paint);
	float dirt=smoothstep(.49,.85,broad.r*.53+mixmap.r*.36+fine.b*.24);
	ALBEDO=mix(worn*(1.-fracture*.76),vec3(.31,.194,.093)*stone,dirt*.69);
	ROUGHNESS=.76+.19*fine.r;
	vec2 grain=texture(normal_tex,uv*.24).rg*2.-1.;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(grain.x,0.,grain.y)*.34);
}
