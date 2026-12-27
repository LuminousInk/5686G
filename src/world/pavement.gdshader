shader_type spatial;
render_mode cull_disabled;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aerial_asphalt_01 : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aerial_asphalt_01_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dry_ground_rocks : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dry_ground_rocks_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rocky_trail_02 : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rocky_trail_02_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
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
	float exposed=smoothstep(158.,232.,max(abs(uv.x),abs(uv.y)));
	vec2 cut=vec2(uv.x*.8-uv.y*.6,uv.x*.6+uv.y*.8)*.048+vec2(.23,.57);
	vec4 blade=texture(aerial_asphalt_01,cut);
	vec4 blade_n=texture(aerial_asphalt_01_n,cut);
	vec2 settled=uv*.246+(mixmap.gb-.5)*.07;
	vec4 base=texture(dry_ground_rocks,settled);
	vec4 base_n=texture(dry_ground_rocks_n,settled);
	vec2 grit_uv=vec2(uv.y,-uv.x)*.44+.06*fine.rg;
	vec4 chips=texture(rocky_trail_02,grit_uv);
	vec4 chips_n=texture(rocky_trail_02_n,grit_uv);
	float road_dust=smoothstep(.12,.73,mixmap.r*.65+.26*(base.a-chips.a)+.22*fine.g);
	vec3 stone=vec3(.011,.012,.014)+tar.rgb*vec3(.73,.77,.85);
	stone*=.51+fine.b*.48+.39*mixmap.r+.23*broad.b;
	vec3 worn_mix=blade.rgb*vec3(.44,.415,.385)*(.65+.66*tar.g+.26*blade.a);
	stone=mix(stone,worn_mix,exposed*(.49+.36*mixmap.r));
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
	float damage=base.a-.4+.38*(chips.a-.36);
	rim+=exposed*(.57*damage+.15*(mixmap.g-.55));
	if(UV.x>rim) discard;
	float side=smoothstep(road_width-3.9,road_width+.64,UV.y);
	float shoulder=smoothstep(.0,.57,max(UV.x*(.69+fine.b),end));
	float residue=broad.r*.4+mixmap.r*.34+fine.b*.18+side*.32+(1.-tar.a)*.16;
	float blowing=smoothstep(.59,.91,residue+.41*end+.3*UV.x);
	shoulder=max(shoulder,blowing);
	float border=smoothstep(road_width-1.13,road_width+1.29,UV.y+2.7*damage+mixmap.b*.74-.36);
	shoulder=mix(shoulder,max(shoulder,border),exposed);
	vec3 ochre=vec3(.141,.086,.053)*(.42+fine.g*.37+gravel*.4+.58*tar.r);
	vec3 sand=mix(chips.rgb*vec3(.54,.56,.63),base.rgb*vec3(.54,.55,.72),road_dust);
	sand*=clamp(.42+.38*mixmap.r+.75*mix(chips.a,base.a,road_dust),.53,1.27);
	ochre=mix(ochre,sand,.93*exposed);
	ALBEDO=mix(worn,ochre,shoulder);
	float seam=(1.-smoothstep(.04,.24,abs(rim-UV.x)))*shoulder;
	ALBEDO*=1.-.29*exposed*seam;
	ROUGHNESS=mix(.85-.18*tracks-.13*patch_mask,.26,spill)*(1.-shoulder)+shoulder*.97;
	SPECULAR=.29;
	vec2 grain=texture(normal_tex,uv*.214).rg*2.-1.;
	vec2 fine_n=mix(vec2(-chips_n.g,chips_n.r)*2.+vec2(1.,-1.),base_n.rg*2.-1.,road_dust);
	vec2 asphalt_n=blade_n.rg*2.-1.;
	asphalt_n=vec2(.8*asphalt_n.x-.6*asphalt_n.y,.6*asphalt_n.x+.8*asphalt_n.y);
	vec2 detail=mix(grain+asphalt_n*.73,fine_n*1.24,shoulder);
	grain=mix(grain,detail,exposed);
	ROUGHNESS=mix(ROUGHNESS,mix(chips_n.a,base_n.a,road_dust),exposed*shoulder);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(grain.x,0.,grain.y)*.62);
}
