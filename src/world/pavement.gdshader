shader_type spatial;
render_mode cull_disabled;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 terminus = vec2(50000.,50000.);
uniform float road_width = 8.;
varying vec3 pos;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 uv=pos.xz;
	vec3 mixmap=texture(wear,uv*.019).rgb;
	vec3 fine=texture(wear,uv*.27).rgb;
	vec3 broad=texture(wear,uv*.0037).rgb;
	vec4 tar=texture(aggregate,uv*.214);
	vec3 stone=vec3(.011,.012,.014)+tar.rgb*vec3(.73,.77,.85);
	stone*=.51+fine.b*.48+.39*mixmap.r+.23*broad.b;
	// Wheel paths follow the curved strip. Wind and broken pavement erase
	// them in patches. The second lane only exists on the interstate.
	float track=abs(abs(UV.y-1.91)-.81);
	if (road_width>6.) track=min(track,abs(abs(UV.y-5.41)-.81));
	float tracks=(1.-smoothstep(.068,.51,track))*(.18+.76*mixmap.b)*smoothstep(.13,.57,broad.g);
	float paint=step(.6,COLOR.r)*(1.-smoothstep(110.,430.,length(VERTEX)));
	paint*=smoothstep(.21,.55,fine.b)*smoothstep(.19,.62,mixmap.r)*smoothstep(.18,.55,tar.a);
	vec3 worn=mix(stone*(1.-tracks*.31),pow(COLOR.rgb,vec3(2.2))*.69,paint);
	// Wide frost joints, a crumbled lip and narrower branching fractures.
	vec2 offset=uv*.0101+vec2(fine.b,mixmap.b)*.00094;
	vec3 joints=texture(wear,offset).rgb;
	float lip=(1.-smoothstep(.31,.73,joints.g))*smoothstep(.23,.54,broad.r);
	float crack=(1.-smoothstep(.11,.48,joints.g))*smoothstep(.19,.46,broad.r);
	float spalls=1.-smoothstep(.13,.63,mixmap.g);
	float rubble=(1.-smoothstep(.25,.6,fine.b))*lip;
	float patch_mask=smoothstep(.63,.72,mixmap.r*.62+joints.r*.4+lip*.12);
	float spill=smoothstep(.69,.82,broad.b*.63+mixmap.b*.37);
	worn*=1.-.29*max(spalls,patch_mask)-.41*spill;
	worn=mix(worn,stone*.21,clamp(crack+.53*rubble,0.,1.));
	// Sand drifts cross the lane paint at different widths on either side.
	float end=1.-smoothstep(.2,24.,distance(uv,terminus)+mixmap.r*7.-3.);
	float gravel=texture(wear,uv*1.32).g;
	float rim=clamp(.20+.39*fine.r+.3*mixmap.g+.17*gravel,.29,.85);
	if(UV.x>rim) discard;
	float side=smoothstep(road_width-3.9,road_width+.64,UV.y);
	float shoulder=smoothstep(.0,.57,max(UV.x*(.69+fine.b),end));
	float residue=broad.r*.4+mixmap.r*.34+fine.b*.18+side*.32+(1.-tar.a)*.16;
	float blowing=smoothstep(.59,.91,residue+.41*end+.3*UV.x);
	shoulder=max(shoulder,blowing);
	vec3 ochre=vec3(.141,.086,.053)*(.42+fine.g*.37+gravel*.4+.58*tar.r);
	ALBEDO=mix(worn,ochre,shoulder);
	ROUGHNESS=mix(.85-.18*tracks-.13*patch_mask,.26,spill)*(1.-shoulder)+shoulder*.97;
	SPECULAR=.29;
	vec2 grain=texture(normal_tex,uv*.214).rg*2.-1.;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(grain.x,0.,grain.y)*.62);
}
