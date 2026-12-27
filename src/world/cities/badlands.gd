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
	vec3 clay = texture(_texture_array_albedo,vec3(tx_turn(bent)*.063,3.)).rgb;
	vec3 turf = texture(_texture_array_albedo,vec3(bent*.112,1.)).rgb;
	vec3 stone = texture(_texture_array_albedo,vec3(tx_turn(bent)*.138,2.)).rgb;
	float salt = smoothstep(.46,.74,seams+.2*strata_mask);
	vec3 clay_pan = mix(vec3(.089,.042,.026),vec3(.239,.11,.055),strata_mask);
	vec3 grass_pan = mix(vec3(.072,.067,.036),vec3(.265,.179,.079),basin);
	vec3 soil = mix(clay_pan,grass_pan,smoothstep(.4,.61,seams*.39+basin*.61));
	soil *= mix(.42+clay.g+grit.r,.62+turf.r*1.45,salt)*near_mask+(1.-near_mask);
	float banks = .5+.5*sin(height_band*20.+strata_mask*7.);
	vec3 shelf = mix(vec3(.221,.166,.104),vec3(.416,.338,.235),banks);
	float breakline = smoothstep(.037,.135,slope+.03*seams);
	float chalk = clamp(max(breakline,frost*.61)*(.54+salt*.65),0.,1.);
	soil = mix(soil,shelf*mix(1.,.44+1.44*stone.g,near_mask),chalk);
	vec2 river = pos.y>__DIVIDE__ ? __SOUTH__ : __NORTH__;
	float dx = pos.x-river.x;
	float bed = abs(pos.y-river.y-sin(dx*.014)*42.-sin(dx*.039)*7.);
	float wash = (1.-smoothstep(20.,48.,bed+seams*7.))*(1.-smoothstep(312.,440.,abs(dx)));
	vec3 silt = mix(vec3(.055,.035,.022),vec3(.282,.193,.104),smoothstep(.25,.83,seams));
	soil = mix(soil,silt,drainage*.64*(1.-breakline));
	soil = mix(soil,silt*(.63+salt*.58),wash);
	float scorch = smoothstep(.59,.78,tx_relief(gps*.0091)+.22*seams);
	ALBEDO = soil*(.73+.5*strata_mask)*(1.-.55*scorch);
	ROUGHNESS = clamp(.92-.24*seams+.15*salt-.08*wash,.55,.99);
	vec3 rock_n = texture(_texture_array_normal,vec3(tx_turn(bent)*.138,2.)).rgb*2.-1.;
	normal_rough.xz = mix(normal_rough.xz,rock_n.xy,near_mask*chalk*.74);
	normal_rough.xz += (grit.rb-.25)*.59*near_mask;
"""
