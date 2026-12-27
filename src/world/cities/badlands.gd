extends RefCounted

# Nonperiodic, world-space value noise. Jittering the domain at two different
# scales avoids using a stretched copy of the cracked mud as the macro mask.
const FUNCTIONS := """
float tx_hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	h += dot(h,h.yzx+19.19);
	return fract((h.x+h.y)*h.z);
}
float tx_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(tx_hash(i),tx_hash(i+vec2(1.,0.)),f.x),
			   mix(tx_hash(i+vec2(0.,1.)),tx_hash(i+vec2(1.)),f.x),f.y);
}
vec2 tx_turn(vec2 p) {
	return vec2(.8*p.x-.6*p.y,.6*p.x+.8*p.y);
}
float tx_relief(vec2 p) {
	float n = tx_noise(p)*.52;
	p = tx_turn(p)*2.19+21.5;
	n += tx_noise(p)*.27;
	p = tx_turn(p)*2.31-8.4;
	n += tx_noise(p)*.14;
	return n+tx_noise(tx_turn(p)*2.17)*.07;
}
"""

const GROUND := """
	vec2 pos = v_vertex.xz;
	vec2 warp = vec2(tx_relief(pos*.0048),tx_relief(tx_turn(pos)*.0053+214.))-.5;
	vec2 gps = pos+warp*137.;
	float basin = tx_relief(gps*.0027);
	float strata_mask = tx_relief(tx_turn(gps)*.014);
	float seams = tx_relief(pos*.043+warp*2.);
	float slope = 1.-abs(normalize(v_normal).y);
	float height_band = v_vertex.y*.024+basin*1.35;
	float eroded = abs(tx_relief(gps*vec2(.005,.0095))-.515);
	float drainage = 1.-smoothstep(.002,.045,eroded);
	float frost = smoothstep(.58,.78,basin+.15*strata_mask);
	float dist_m = length(CAMERA_POSITION_WORLD-v_vertex);
	float near_mask = 1.-smoothstep(55.,290.,dist_m);
	vec2 bent = pos+warp*3.;
	vec3 grit = texture(_texture_array_albedo,vec3(bent*.215,3.)).rgb;
	vec3 tx_axis = pow(abs(normalize(v_normal)),vec3(5.));
	tx_axis /= dot(tx_axis,vec3(1.));
	float cliff_mix = smoothstep(1.-cos(radians(32.)),.31,slope);
	vec3 tx_uv = v_vertex*.205;
	vec4 limestone = texture(_texture_array_albedo,vec3(tx_uv.xz,2.));
	vec4 faces_tx = texture(_texture_array_albedo,vec3(tx_uv.zy,2.))*tx_axis.x
		+ texture(_texture_array_albedo,vec3(tx_uv.xy,2.))*tx_axis.z + limestone*tx_axis.y;
	limestone = mix(limestone,faces_tx,cliff_mix);
	vec3 stone = limestone.rgb;
	vec4 clay_tx = texture(_texture_array_albedo,vec3(tx_turn(bent)*.25,0.));
	vec4 turf_tx = texture(_texture_array_albedo,vec3(bent*.28,1.));
	vec4 tar_tx = texture(_texture_array_albedo,vec3(tx_turn(bent)*.17,3.));
	float scorch = smoothstep(.62,.81,tx_relief(gps*.0091)+.22*seams);
	float oilfield = 1.-smoothstep(75.,205.,length(pos-vec2(1410.,7000.)));
	scorch = max(scorch,oilfield*smoothstep(.24,.67,seams+.14*grit.b));
	float chalk = max(cliff_mix,max(smoothstep(.036,.163,slope),frost*.65));
	float meadow = smoothstep(.39,.65,seams*.39+basin*.61);
	vec4 tx_w = vec4((1.-meadow)*(1.-scorch),meadow*(1.-scorch),0.,scorch)*(1.-chalk);
	tx_w.z = chalk;
	vec4 tx_h = tx_w + .52*vec4(clay_tx.a,turf_tx.a,limestone.a,tar_tx.a);
	float tx_top = max(max(tx_h.x,tx_h.y),max(tx_h.z,tx_h.w));
	tx_w *= max(tx_h-tx_top+.24,vec4(0.));
	tx_w /= max(.0001,dot(tx_w,vec4(1.)));
	float bands = .87+.13*sin(height_band*20.+strata_mask*7.);
	vec3 soil = clay_tx.rgb*vec3(1.1,.64,.46)*tx_w.x + turf_tx.rgb*tx_w.y
		+ stone*vec3(1.38,1.2,.97)*bands*tx_w.z + tar_tx.rgb*.49*tx_w.w;
	vec2 river = pos.y>__DIVIDE__ ? __SOUTH__ : __NORTH__;
	if(pos.y>__SPLIT__) river = __THIRD__.xz;
	float dx = pos.x-river.x;
	float bed = abs(pos.y-river.y-sin(dx*.014)*42.-sin(dx*.039)*7.);
	float wash = (1.-smoothstep(20.,48.,bed+seams*7.))*(1.-smoothstep(312.,440.,abs(dx)));
	float tx_water = pos.y>__DIVIDE__ ? __LEVELS__.x : __LEVELS__.y;
	if(pos.y>__SPLIT__) tx_water = __THIRD__.y;
	float wet_tx = wash*(1.-smoothstep(0.,1.8,v_vertex.y-tx_water));
	soil = mix(soil,clay_tx.rgb*vec3(.82,.69,.5),max(wash,drainage)*.55);
	ALBEDO = soil*mix(.78,1.15,tx_noise(pos/143.))*(1.-.55*wet_tx);
	vec4 tx_n = texture(_texture_array_normal,vec3(tx_turn(bent)*.25,0.))*tx_w.x
		+texture(_texture_array_normal,vec3(bent*.28,1.))*tx_w.y
		+texture(_texture_array_normal,vec3(tx_uv.xz,2.))*tx_w.z
		+texture(_texture_array_normal,vec3(tx_turn(bent)*.17,3.))*tx_w.w;
	ROUGHNESS = mix(clamp(tx_n.a+.13*(grit.r-.5),.36,.98),.22,wet_tx);
	ROUGHNESS = mix(ROUGHNESS,.17,oilfield*scorch*smoothstep(.42,.65,seams));
	normal_rough.xz = ((tx_n.rg-.5)*1.3+(texture(_texture_array_normal,vec3(pos*.7,2.)).rg-.5)*.35)*near_mask;
"""
