extends RefCounted

# Nonperiodic, world-space value noise. Jittering the domain at two different
# scales avoids using a stretched copy of the cracked mud as the macro mask.
const FUNCTIONS := """
varying float tx_hollow;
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

# Centre the grade at the actual lattice vertex. The stock forward difference
# shifts the lighting of a crest half a cell downhill. Fade back to the stock
# normal before clipmap morphing, without displacing any terrain vertices.
const GRADE := """
	tx_hollow = 0.;
	float reach = (_mesh_size+4.)*_vertex_spacing;
	if (v_vertex_xz_dist<reach && scale==_vertex_spacing) {
		ivec3 west_cell = get_index_coord(start_pos-vec2(1.,0.));
		ivec3 north_cell = get_index_coord(start_pos-vec2(0.,1.));
		if (west_cell.z>=0 && north_cell.z>=0) {
			float west_h = texelFetch(_height_maps,west_cell,0).r;
			float north_h = texelFetch(_height_maps,north_cell,0).r;
			float local = 1.-smoothstep(.55*reach,reach,v_vertex_xz_dist);
			vec2 bend = .5*(vec2(u,v)+vec2(west_h,north_h))-h;
			tx_hollow = local*(bend.x+bend.y)/_vertex_spacing;
			u -= local*bend.x;
			v -= local*bend.y;
		}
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
	// Ecotone across the fault belt. The eastern flats accumulate darker
	// Blackland loam. Exposed western shoulders retain chalkier substrate.
	float prairie = smoothstep(-1280.,780.,gps.x-.095*gps.y+730.*(basin-.5));
	float eroded = abs(tx_relief(gps*vec2(.005,.0095))-.515);
	float drainage = 1.-smoothstep(.002,.045,eroded);
	float dist_m = length(CAMERA_POSITION_WORLD-v_vertex);
	float near_mask = 1.-smoothstep(55.,290.,dist_m);
	vec2 bent = pos+warp*3.;
	vec3 grit = texture(_texture_array_albedo,vec3(bent*.215,3.)).rgb;
	vec3 clay = texture(_texture_array_albedo,vec3(tx_turn(bent)*.063,3.)).rgb;
	float salt = smoothstep(.46,.74,seams+.2*strata_mask);

	// Break up the repeated field texture with a second cut at a different
	// scale and bearing. Use fine grass and stone elevations at the margins.
	vec3 turf = texture(_texture_array_albedo,vec3(bent*.112,1.)).rgb;
	vec3 straw = texture(_texture_array_albedo,vec3(tx_turn(bent)*.193,1.)).rgb;
	turf = mix(turf,straw,smoothstep(.30,.69,seams+.18*(clay.r-.28)));
	vec2 earth_uv = bent*.157;
	vec3 earth = texture(_texture_array_albedo,vec3(earth_uv,0.)).rgb;
	vec2 earth_n = texture(_texture_array_normal,vec3(earth_uv,0.)).rg*2.-1.;
	float flakes = clamp(.5+.73*(grit.b-.25)+.58*(clay.r-.28),0.,1.);
	float grass_line = basin*.45+seams*.37+prairie*.13+.12*strata_mask;
	__PASTURE__
	float dry_grass = pasture.x+.78*pasture.y+.49*pasture.z;
	grass_line += dry_grass*(.11+.06*seams);
	float tuft = smoothstep(.39,.59,grass_line-slope*1.6+near_mask*(turf.g-.32)*.35);
	vec3 clay_pan = mix(vec3(.105,.051,.034),vec3(.253,.137,.067),strata_mask);
	clay_pan = mix(clay_pan,vec3(.083,.060,.042),.56*prairie*(1.-salt));
	vec3 grass_pan = mix(vec3(.115,.097,.052),vec3(.291,.203,.092),basin);
	vec3 earth_detail = earth*vec3(1.76,3.03,7.15);
	clay_pan *= mix(vec3(1.),(.50+grit.r*.46+clay.g*.72)*mix(vec3(1.),earth_detail,.54),near_mask);
	grass_pan *= mix(vec3(1.),.32+turf*vec3(1.95,2.1,5.35),near_mask);
	clay_pan = mix(clay_pan,clay_pan*vec3(.64,.76,.91),pasture.x);
	clay_pan *= mix(vec3(1.),vec3(.89,1.03,1.19),pasture.y+pasture.z);
	grass_pan *= mix(vec3(1.),vec3(1.15,1.21,1.17),dry_grass);
	vec3 soil = mix(clay_pan,grass_pan,tuft);

	// Sedimentary beds of unequal thickness. Project the same Rock023
	// pair on the two cliff axes only where the face starts to turn.
	vec3 facing = normalize(v_normal);
	vec3 side = pow(abs(facing),vec3(3.));
	side /= max(dot(side,vec3(1.)),.001);
	vec2 rock_uv = tx_turn(bent)*.138;
	vec3 stone = texture(_texture_array_albedo,vec3(rock_uv,2.)).rgb;
	vec2 rock_n = texture(_texture_array_normal,vec3(rock_uv,2.)).rg*2.-1.;
	vec3 relief_n = vec3(.8*rock_n.x-.6*rock_n.y,0.,-.6*rock_n.x-.8*rock_n.y);
	vec3 ledge = vec3(bent.x,-v_vertex.y+seams*.62,bent.y)*vec3(.107,.176,.113);
	vec3 cut_x = dFdx(ledge);
	vec3 cut_y = dFdy(ledge);
	if (side.y<.99) {
		vec2 flip = vec2(-sign(facing.x),1.);
		vec2 turn_z = vec2(sign(facing.z),1.);
		vec3 uv_x = vec3(ledge.zy*flip,2.);
		vec3 uv_z = vec3(ledge.xy*turn_z,2.);
		vec3 west = textureGrad(_texture_array_albedo,uv_x,cut_x.zy*flip,cut_y.zy*flip).rgb;
		vec3 south = textureGrad(_texture_array_albedo,uv_z,cut_x.xy*turn_z,cut_y.xy*turn_z).rgb;
		stone = stone*side.y+west*side.x+south*side.z;
		vec2 nx = textureGrad(_texture_array_normal,uv_x,cut_x.zy*flip,cut_y.zy*flip).rg*2.-1.;
		vec2 nz = textureGrad(_texture_array_normal,uv_z,cut_x.xy*turn_z,cut_y.xy*turn_z).rg*2.-1.;
		relief_n = side.y*relief_n+side.x*vec3(0.,nx.y,nx.x*flip.x)+side.z*vec3(nz*turn_z,0.);
	}
	float layer = v_vertex.y*.35+basin*3.1+strata_mask*.89+seams*.38;
	float beds = tx_noise(vec2(layer,4.1));
	float joint_width = max(fwidth(layer),.018);
	float ledge_line = 1.-smoothstep(.025,.065+joint_width,abs(fract(layer)-.5));
	ledge_line *= 1.-smoothstep(.04,.35,joint_width);
	vec3 shelf = mix(vec3(.193,.129,.081),vec3(.411,.344,.249),beds);
	shelf *= (1.-.39*ledge_line)*mix(vec3(1.),.31+2.5*stone,near_mask);
	float breakline = smoothstep(.025,.121,slope+.024*seams);
	float rind = smoothstep(.60,.84,basin+.21*strata_mask-.073*prairie);
	float chalk = max(breakline,rind*(.18+.56*salt));
	// Thin soil exposes chalk on convex shoulders. On the downslope side
	// silt collects in shallow hollows, broken up by the cracked clay mask.
	float bare = smoothstep(.018,.094,-tx_hollow)*(.28+.46*salt);
	float fill = smoothstep(.012,.076,tx_hollow)*(1.-breakline);
	chalk = max(chalk,bare)*(1.-.78*fill);
	chalk = smoothstep(.09,.88,chalk+near_mask*(stone.g-.27)*.77);
	chalk *= 1.-.84*pasture.x-.64*pasture.z;
	chalk = mix(chalk,smoothstep(.023,.087,slope)*smoothstep(.19,.62,seams),pasture.y);
	shelf = mix(shelf,shelf*vec3(.92,1.13,1.35),pasture.y);
	soil = mix(soil,shelf,chalk);

	vec2 river = pos.y>__DIVIDE__ ? __SOUTH__ : __NORTH__;
	float dx = pos.x-river.x;
	float bed = abs(pos.y-river.y-sin(dx*.014)*42.-sin(dx*.039)*7.);
	float wash = (1.-smoothstep(20.,48.,bed+seams*7.))*(1.-smoothstep(312.,440.,abs(dx)));
	vec3 silt = mix(vec3(.058,.038,.024),vec3(.268,.177,.094),smoothstep(.22,.76,seams));
	silt *= mix(1.,.52+flakes*.66+clay.g*.32,near_mask);
	float sediment = max(drainage*.64*(1.-breakline),fill*(.38+.43*flakes));
	// The dry stems remain visible above the finer soil in shallow draws.
	// Break the swath with the two scales of the existing ground map.
	float stems = dry_grass*tuft*(1.-chalk)*smoothstep(.16,.64,seams+.16*basin);
	sediment *= 1.-.64*stems;
	soil = mix(soil,silt,sediment);
	vec3 hay = mix(vec3(.24,.184,.073),vec3(.41,.33,.17),strata_mask);
	hay *= mix(1.,.48+1.34*turf.g+.65*straw.r,near_mask);
	soil = mix(soil,hay,.62*stems);
	float gravel = smoothstep(.55,.76,flakes+.28*(stone.r-.27))*near_mask;
	soil = mix(soil,mix(silt*(.63+salt*.58),shelf,gravel*.65),wash);

	float damp = 0.;
	__POOLS__
	damp *= wash*(1.-smoothstep(14.,24.,bed));
	float scorch = smoothstep(.59,.78,tx_relief(gps*.0091)+.22*seams);
	ALBEDO = soil*(.73+.5*strata_mask)*(1.-.55*scorch)*(1.-.47*damp);
	ROUGHNESS = clamp(.92-.24*seams+.12*salt-.08*wash+.16*(flakes-.5)-.42*damp+.08*fill,.29,.99);
	SPECULAR = .28+.20*damp;
	// Transform the projected rock sample back to Terrain3D tangent space.
	vec2 rock_xy = vec2(dot(TBN[0],relief_n),dot(TBN[1],relief_n));
	float exposed = max(chalk,gravel*wash);
	normal_rough.xz = mix(earth_n*(.53-.22*tuft-.16*fill),rock_xy*.78,exposed)*near_mask;
	normal_rough.y = 1.;
"""


# The same horizontal planes and pool lengths used by landmarks.crossing.
# Damp silt fades out within 2.5 m of the waterline, preserving dry reaches.
static func ground(profile) -> String:
	var pools := ""
	for center in profile.crossings:
		for pool in profile.pools(center):
			pools += """
			damp = max(damp,(1.-smoothstep(%f,%f,abs(pos.x-(%f))))*
				(1.-smoothstep(.13,2.5,v_vertex.y-(%f)+.23*(flakes-.5)))*
				(1.-smoothstep(60.,85.,abs(pos.y-(%f)))));
			""" % [pool.y,pool.y+10.,center.x-profile.depot.x+pool.x,
				center.y+profile.WATER_Y-profile.depot.y,center.z-profile.depot.z]
	var pasture := preload("res://world/regional_relief.gd").surface(profile)
	return GROUND.replace("__POOLS__",pools).replace("__PASTURE__",pasture)
