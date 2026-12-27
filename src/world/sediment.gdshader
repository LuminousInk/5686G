shader_type spatial;
render_mode cull_disabled;
uniform sampler2D escarpment : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ferric : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_face_03 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_face_03_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sandstone_cracks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sandstone_cracks_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dry_riverbed_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dry_riverbed_rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;
varying vec3 face;
void vertex(){
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 tri = pow(abs(face),vec3(5.));
	tri /= dot(tri,vec3(1.));
	vec3 p = at*vec3(.206,.319,.206);
	vec3 rock = tri.y*texture(escarpment,p.xz).rgb+tri.z*texture(escarpment,p.xy).rgb+tri.x*texture(escarpment,p.zy).rgb;
	vec2 plane = abs(face.y)>.72 ? p.xz : (abs(face.z)>abs(face.x)?p.xy:p.zy);
	vec3 dust = texture(ferric,plane*.3).rgb;
	float mottling = texture(escarpment,plane*.31+p.zy*.13).g;
	float move = sin(.17*at.x+at.z*.13)+sin(at.z*.36-.084*at.x);
	float height = at.y+at.x*.019-at.z*.042 + .92*mottling + .61*rock.r + .36*move;
	vec2 crack_plane = abs(face.z)>abs(face.x) ? at.xy : at.zy;
	vec2 seam_uv = vec2(crack_plane.x*.116+rock.r*.21,crack_plane.y*.014);
	float flake_mask = texture(ferric,seam_uv).g;
	float leach = texture(escarpment,seam_uv*1.46).r;
	float depth = smoothstep(.091,.53,leach*.73+flake_mask*.83);
	float s = .71*sin(height*2.1)+.48*sin(height*5.37)+.22*sin(height*9.6);
	s += (depth-.5)*.47;
	float band = smoothstep(-.42,1.21,s);
	float crack = 1.-smoothstep(.015,.088,abs(fract(.253*height+.12)-.52));
	float fine = .72+.41*rock.r+1.17*mottling;
	vec3 ochre = mix(vec3(.139,.056,.036),vec3(.21,.113,.068),band);
	vec3 limestone = mix(vec3(.133,.092,.068),vec3(.21,.155,.108),band);
	float shale = 1.-smoothstep(375.,996.,length(at.xz-vec2(-3040.,-3550.)));
	vec3 tint = mix(ochre,limestone,COLOR.g*(1.-shale*.61));
	tint *= mix(.66+depth*.52,1.,abs(face.y));
	float top = smoothstep(.58,.93,face.y);
	tint = mix(tint,vec3(.18,.136,.087),.56*top);
	ALBEDO = tint*COLOR.r*fine*(.39+rock.r*1.75+dust.g*.79)*(1.-.26*crack);
	ROUGHNESS = .92;
	SPECULAR = .19;
	vec2 grain = texture(relief,plane).rg-.5;
	vec3 flake = tri.x*vec3(0.,grain.y,grain.x)+tri.y*vec3(grain.x,0.,grain.y)+tri.z*vec3(grain,0.);
	// Recesses erode faster than caprock. Project onto all three planes
	// rather than stretching the cap pattern down the walls of a cut.
	float seen = smoothstep(158.,231.,max(abs(at.x),abs(at.z)))*(1.-smoothstep(111.,405.,length(VERTEX)));
	if(seen>.0) {
		vec3 pinch = at*vec3(.168,.247,.168)+vec3(.53,.18,.27)*mottling*.28;
		vec4 ledge_x = texture(rock_face_03,pinch.zy);
		vec4 ledge_z = texture(rock_face_03,pinch.xy);
		vec4 lid = texture(sandstone_cracks,pinch.xz*1.87);
		vec4 strata = texture(dry_riverbed_rock,vec2(crack_plane.x*.18,height*.21));
		vec4 grain_x = texture(rock_face_03_n,pinch.zy);
		vec4 grain_z = texture(rock_face_03_n,pinch.xy);
		vec4 grain_y = texture(sandstone_cracks_n,pinch.xz*1.87);
		vec4 fissures = texture(dry_riverbed_rock_n,vec2(crack_plane.x*.18,height*.21));
		vec4 ledge = ledge_x*tri.x+ledge_z*tri.z+lid*vec4(.34,.405,.48,1.)*tri.y;
		float incision = smoothstep(.4,.76,(1.-depth)*.38+.36*(1.-band)+.21*strata.a+.27*(1.-ledge.a));
		incision *= 1.-top;
		vec3 stain=mix(vec3(.9,.9,.93),vec3(1.19,.77,.68),shale*.78+(1.-shale)*.23);
		vec3 colours = mix(ledge.rgb*.88,strata.rgb*vec3(1.19,1.04,.84),incision*.81)*stain;
		colours *= (.57+.34*band+.28*depth+.13*mottling)*(1.-crack*.31);
		colours *= clamp(.72+ledge.a*.51,.56,1.13)*COLOR.r;
		ALBEDO=mix(ALBEDO,colours,.79*seen);
		float steepness=1.-abs(face.y);
		ROUGHNESS=mix(ROUGHNESS,mix(.91,clamp(fissures.a,.56,.92),steepness*incision),seen);
		vec2 nx=grain_x.rg-.5;
		vec2 ny=grain_y.rg-.537;
		vec2 nz=grain_z.rg-.5;
		vec2 ns=fissures.rg-.5;
		vec3 facets=vec3(0.,nx.y,nx.x)*tri.x+vec3(ny.x,0.,ny.y)*tri.y+vec3(nz,0.)*tri.z;
		vec3 cleft=vec3(0.,ns.y,ns.x)*tri.x+vec3(ns,0.)*tri.z;
		flake=mix(flake,mix(facets,cleft,incision*.69)*1.57,seen);
		AO=mix(1.,clamp(.45+.84*ledge.a-.14*incision,.24,1.),seen);
	}
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*flake*.89);
}
