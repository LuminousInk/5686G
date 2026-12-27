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
	float dist_m = length(CAMERA_POSITION_WORLD-v_vertex);
	float near_mask = 1.-smoothstep(45.,275.,dist_m);
	vec2 warp = vec2(tx_relief(pos*.0048),tx_relief(tx_turn(pos)*.0053+214.))-.5;
	vec2 gps = pos+warp*129.;
	float basin = tx_relief(gps*.0027);
	float strata_mask = tx_relief(tx_turn(gps)*.014);
	float seams = tx_relief(pos*.043+warp*2.);
	float slope = 1.-abs(normalize(v_normal).y);
	float eroded = abs(tx_relief(gps*vec2(.005,.0095))-.515);
	// Rain shadow, sediment and outcrops come from the actual slope
	// network. Perturb at sub-cell scales to break the raster boundaries.
	vec2 drainage_uv = ((pos+vec2(4800.,7680.)+5.3*warp)/8.+.5)/vec2(1024.,2048.);
	vec3 survey_mask = texture(catchment,drainage_uv).rgb;
	float gully = smoothstep(.18,.65,survey_mask.g+.43*(seams-.51));
	float drainage = max(gully,.45*(1.-smoothstep(.002,.045,eroded)));
	float cliff_mix = smoothstep(.072,.219,slope);
	float chalk_basin = (1.-smoothstep(770.,1280.,length((pos-vec2(-2650.,-3590.))*vec2(.78,1.35))));
	float gorge = 1.-smoothstep(415.,960.,length(pos-vec2(-501.,5680.)));
	float south = smoothstep(1800.,5000.,pos.y);
	float oilfield = (1.-smoothstep(240.,596.,abs(pos.x-1180.)))*smoothstep(4700.,5650.,pos.y);
	// Independent scales and bearings break up the four source scans.
	vec2 fracture = vec2(tx_noise(pos*.19+21.),tx_noise(tx_turn(pos)*.14-3.))-.5;
	vec2 bent = pos+warp*5.4+vec2(seams,-seams)*2.92+fracture*1.38;
	vec3 grit = texture(_texture_array_albedo,vec3(bent*.215,3.)).rgb;
	vec3 axis = pow(abs(normalize(v_normal)),vec3(4.));
	axis /= dot(axis,vec3(1.));
	vec3 uvw = v_vertex*.129;
	vec4 limestone = texture(_texture_array_albedo,vec3(uvw.xz,2.))*axis.y
		+texture(_texture_array_albedo,vec3(uvw.zy,2.))*axis.x
		+texture(_texture_array_albedo,vec3(uvw.xy,2.))*axis.z;
	vec3 stone = limestone.rgb;
	vec4 clay_tx = texture(_texture_array_albedo,vec3(tx_turn(bent)*.202,0.));
	vec4 turf_tx = texture(_texture_array_albedo,vec3(bent*.25,1.));
	vec4 tar_tx = texture(_texture_array_albedo,vec3(tx_turn(bent)*.173,3.));
	vec2 veer = vec2(tx_noise(pos*.04),tx_noise(tx_turn(pos)*.053+7.))-.5;
	vec4 scatter = texture(_texture_array_albedo,vec3(tx_turn(pos)*.053+warp*3.+veer*.76,1.));
	// The near face retains the survey scans. Across a valley those texels
	// give way to independent gravel patches and slower mineral staining.
	float middle = smoothstep(18.,117.,dist_m);
	float pebbles = tx_noise(pos*.71+fracture*1.7);
	float splay = tx_relief(pos*.112+warp*4.3+veer);
	vec3 rough_ground = vec3(.09,.068,.05)*(.63+splay*.7+.17*(pebbles-.5));
	clay_tx.rgb = mix(clay_tx.rgb,rough_ground,middle*.83);
	turf_tx.g = mix(turf_tx.g,.139*(.46+splay),middle*.74);
	tar_tx.rgb = mix(tar_tx.rgb,vec3(.062,.049,.043)*(.42+splay),middle*.77);
	float mosaic = smoothstep(.29,.68,splay+veer.y*.23);
	clay_tx.a = mix(clay_tx.a,.21+mosaic*.36,middle*.72);
	turf_tx.a = mix(turf_tx.a,.53-mosaic*.27,middle*.78);
	float scorch = (.08+.91*oilfield)*smoothstep(.31,.79,seams*.55+basin*.36+strata_mask*.25);
	float chalk = max(cliff_mix,.69*smoothstep(.02,.137,slope+.15*(strata_mask-.44)));
	float meadow = smoothstep(.32,.78,seams*.41+basin*.32+strata_mask*.27)*(.81-.51*chalk_basin);
	vec4 tx_w = vec4((1.-meadow)*(1.-scorch),meadow*(1.-scorch),0.,scorch)*(1.-chalk);
	tx_w.z = chalk;
	vec4 tx_h = tx_w + .61*vec4(clay_tx.a,turf_tx.a,limestone.a,tar_tx.a);
	float tx_top = max(max(tx_h.x,tx_h.y),max(tx_h.z,tx_h.w));
	tx_w *= max(tx_h-tx_top+.50,vec4(0.));
	tx_w /= max(.0001,dot(tx_w,vec4(1.)));
	// Dark shale seams and sun-bleached caps run across the sides of the cuts.
	float bed_level = v_vertex.y+.012*pos.x-.029*pos.y+strata_mask*4.6+seams*.48;
	float strata = sin(.71*bed_level)+.44*sin(2.72*bed_level)+.31*sin(5.35*bed_level);
	float lip = 1.-smoothstep(.02,.145,abs(fract(bed_level*.218)-.15));
	float bands = .9+.085*strata-.18*lip;
	float scree = tx_relief(vec2(pos.x*.086+v_vertex.y*.01,pos.y*.113)+veer*.79);
	bands *= .69+.61*scree;
	float freckle = dot(scatter.rgb,vec3(.30,.54,.16));
	vec3 silt = vec3(.157,.101,.065);
	vec3 clay = mix(vec3(.107,.075,.052),vec3(.171,.067,.037),.17+chalk_basin*.70+.2*south);
	vec3 bench = mix(vec3(.186,.142,.103),vec3(.161,.076,.047),.21+chalk_basin*.59);
	bench = mix(bench,vec3(.23,.174,.128),smoothstep(.32,.62,strata_mask)*.72);
	bench *= mix(clamp(.37+dot(stone,vec3(4.,5.,1.)),.47,1.67),.94,middle*.69)*bands;
	vec3 soil = clay*(.27+clay_tx.g*8.8)*tx_w.x
		+mix(vec3(.162,.127,.087),vec3(.074,.078,.048),gorge)*(.29+turf_tx.g*2.4)*tx_w.y
		+bench*tx_w.z + tar_tx.rgb*.72*tx_w.w;
	float broken_soil = mix(.62,1.31,smoothstep(.10,.55,freckle));
	float variation = mix(.71,1.14,tx_noise(pos/123.))+ .36*(strata_mask-.5);
	soil *= mix(1.,broken_soil,.74-middle*.55)*variation;
	soil *= mix(.87,1.18,mosaic)*mix(vec3(.78,.83,.91),vec3(1.16,1.04,.91),smoothstep(.28,.72,scree+.43*(strata_mask-.5)));
	float scarp = smoothstep(.48,.95,survey_mask.b+.19*(seams-.51));
	float runoff = smoothstep(.12,.74,drainage+.44*(splay-.51))*(1.-cliff_mix);
	float sediment = (1.-smoothstep(.05,.5,survey_mask.b))*(1.-cliff_mix);
	float scab = smoothstep(.41,.68,splay+fracture.x*.18+seams*.26-.17);
	soil = mix(soil,clay*.63,runoff*.61);
	soil = mix(soil,vec3(.209,.144,.096)*(.35+1.07*splay),scab*sediment*.43);
	soil *= 1.05-.47*survey_mask.r+.19*scarp;
	soil *= .93+smoothstep(.23,.79,pebbles*.63+splay*.37)*.15;
	soil *= mix(1.,.57+.86*scree,cliff_mix*.72);
	AO = 1.-.57*survey_mask.r;
	vec2 river = pos.y>__DIVIDE__ ? __SOUTH__ : __NORTH__;
	if(pos.y>__SPLIT__) river = __THIRD__.xz;
	float dx = pos.x-river.x;
	float bed = abs(pos.y-river.y-sin(dx*.014)*42.-sin(dx*.039)*7.);
	float wash = (1.-smoothstep(20.,48.,bed+seams*7.))*(1.-smoothstep(312.,440.,abs(dx)));
	float tx_water = pos.y>__DIVIDE__ ? __LEVELS__.x : __LEVELS__.y;
	if(pos.y>__SPLIT__) tx_water = __THIRD__.y;
	float wet_tx = wash*(1.-smoothstep(0.,1.8,v_vertex.y-tx_water));
	soil = mix(soil,silt*broken_soil*(.29+7.6*clay_tx.g),wash*.62);
	ALBEDO = soil*(1.-.55*wet_tx);
	vec4 tx_n = texture(_texture_array_normal,vec3(tx_turn(bent)*.202,0.))*tx_w.x
		+texture(_texture_array_normal,vec3(bent*.25,1.))*tx_w.y
		+texture(_texture_array_normal,vec3(uvw.xz,2.))*tx_w.z
		+texture(_texture_array_normal,vec3(tx_turn(bent)*.173,3.))*tx_w.w;
	ROUGHNESS = mix(clamp(tx_n.a+.13*(grit.r-.5),.36,.98),.22,wet_tx);
	ROUGHNESS = mix(ROUGHNESS,.17,oilfield*scorch*smoothstep(.42,.65,seams));
	normal_rough.xz = ((tx_n.rg-.5)*1.3+(texture(_texture_array_normal,vec3(pos*.7,2.)).rg-.5)*.35)*near_mask;
""" + preload("res://world/cities/outwash.gd").GROUND + """
	// Upstream limestone carries two pale rings left by falling water.
	vec2 lake = pos-vec2(-711.,5305.);
	if (abs(lake.x)<134. && abs(lake.y)<67.) {
		float edge = max(abs(lake.x)/119.,abs(lake.y)/51.);
		float margin = (1.-smoothstep(.86,1.09,edge))*(1.-smoothstep(48.,50.,lake.y));
		float level = v_vertex.y-24.5+.24*(splay-.52)+.16*grit.g;
		float tide = 1.-smoothstep(.03,1.43,level);
		float chalkline = 1.-smoothstep(.09,.47,min(abs(level-2.62),abs(level-4.91)));
		float bleach = (1.-smoothstep(3.,5.2,level))*.23+.38*chalkline;
		vec3 weathered = mix(ALBEDO,vec3(.32,.225,.161)*(.46+splay),bleach);
		ALBEDO = mix(ALBEDO,weathered*(1.-.59*tide),margin);
		ROUGHNESS = mix(ROUGHNESS,.24,tide*margin);
	}
	// Truck ruts join the transfer yard to the outlying pump wells. The
	// tar weeps through loose fill on one side of the road after rain.
	vec2 yard = pos-vec2(1460.,7002.);
	if (length(yard)<202.) {
		float reach = (1.-smoothstep(127.,202.,length(yard)))*(1.-cliff_mix);
		float fleck = tx_noise(pos*1.37)+.42*(grit.g-.22);
		float crossroad = abs(yard.y-4.8+sin(yard.x*.062)*4.17+.26*(fleck-.48));
		float turnoff = abs(yard.x-9.+yard.y*.32+sin(yard.y*.084)*2.41+.18*(fleck-.5));
		float lane_tx = min(crossroad,turnoff);
		float dirt = 1.-smoothstep(1.74,4.6,lane_tx+1.35*(splay-.43));
		float rut = 1.-smoothstep(.084,.34,abs(lane_tx-1.11));
		float track = (.73*dirt-.61*rut)*reach*(.54+.43*fleck);
		vec3 dust_tx = vec3(.21,.139,.081)*(.35+.71*splay+.52*fleck);
		ALBEDO = mix(ALBEDO,dust_tx,track);
		ALBEDO *= 1.-.45*rut*reach;
		float bitumen = tx_noise(yard*vec2(.103,.23))*.46+.26*seams+.22*splay+.14*fleck;
		float spill = smoothstep(.614,.707,bitumen)*reach*(1.-.8*dirt);
		ALBEDO = mix(ALBEDO,vec3(.014,.012,.015)*(.57+.88*fleck),spill*.94);
		ROUGHNESS = mix(ROUGHNESS,.153,spill);
	}
"""
