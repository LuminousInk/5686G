extends RefCounted

# Each texel points back to one segment in city_atlas. Reconstruct the
# carriageway in metres instead of stretching a row of raster squares.
const FUNCTIONS := """
uniform highp sampler2D lane_map : filter_nearest, repeat_disable;

vec3 tx_street(vec2 grid,vec2 step_m) {
	vec3 winner = vec3(22.,0.,0.);
	ivec2 corner = ivec2(floor(grid-.5));
	for (int n=0;n<4;n++) {
		ivec2 slot = corner+ivec2(n%2,n/2);
		vec4 packet = floor(texelFetch(lane_map,slot,0)*255.+.5);
		if (packet.w<.5) continue;
		vec4 ends = (packet-128.)*.1;
		vec2 line = ends.zw-ends.xy;
		vec2 point = (grid-vec2(slot)-.5)*step_m-ends.xy;
		float t = clamp(dot(point,line)/max(.01,dot(line,line)),0.,1.);
		float arterial = float(line.x>0. || (line.x==0. && line.y>0.));
		float half_m = 3.45+arterial*1.8;
		float edge_m = length(point-line*t)-half_m;
		if (edge_m<winner.x) {
			winner = vec3(edge_m,half_m,arterial);
		}
	}
	return winner;
}

// Road salt, whitewash, split kerbs and the remaining paint use the same
// signed distance to a street, so a block turning a corner keeps its width.
void tx_stripes(vec2 pos,vec3 lane,float chips,float crush,float grit_m,float fade,
				float range_m,float sweep,inout vec3 surface,inout float matte) {
	if (lane.x>2.7 || fade<=0.) return;
	float near_m = 1.-smoothstep(47.,149.,range_m);
	float damage = tx_noise(pos*.164+vec2(1.,14.3))+.42*grit_m;
	float grain = tx_noise(pos*4.23);
	float bare = smoothstep(.32,.85,damage+.53*grain-.56*sweep);
	float edge = lane.x+.052*(grain-.5);
	float axis = lane.x+lane.y;
	float track = 1.-smoothstep(.046,.396,abs(axis-(1.06+.56*lane.z)));
	float rub = smoothstep(.11,.75,damage+.27*chips-.24*sweep);
	float loss = clamp(1.-.82*crush-.34*chips,.0,1.);
	// Oxidised tar peels away in irregular islands. A dark lip frames
	// pale fines in a hole, with hairline fractures reaching the shoulder.
	vec2 warp = vec2(grain,tx_noise(pos*1.36+4.6))-.5;
	float peel = tx_noise(pos*.69+warp*.26);
	float breakage = .54*peel+.327*damage+.23*grit_m+.123*grain;
	float basin = smoothstep(.706,.794,breakage);
	float lip_edge = 1.-smoothstep(.012,.042,abs(breakage-.714));
	float split_mask = tx_noise(pos*.29+.16*warp+.23*peel);
	float gap = 1.-smoothstep(.003,.016,abs(split_mask-.51));
	gap *= smoothstep(.28,.66,peel+.27*grain);
	float asphalt = near_m*loss*fade*(1.-smoothstep(-.32,.33,edge));
	vec3 dust = vec3(.241,.153,.082)*(.28+.41*grain+.97*grit_m);
	surface = mix(surface,dust,asphalt*basin*(.54+.31*grain));
	surface *= 1.-asphalt*(.59*lip_edge+.38*gap+.12*grain);
	bare *= 1.-max(basin,max(lip_edge,gap)*.83);
	// Raised broken kerb. Keep small shadows local to each surviving section.
	float lip = smoothstep(.15,.32,edge)*(1.-smoothstep(.49,.73,edge));
	float gutter = 1.-smoothstep(.09,.26,abs(edge-.01));
	float split = tx_noise(pos*.535+5.9);
	float relief = smoothstep(.39,.75,.56*split+.56*damage+.33*grain-.28*sweep);
	vec3 concrete = vec3(.186,.159,.127)*(.43+1.28*grit_m+.27*grain);
	float verge = 1.-smoothstep(.44,1.92,edge+.54*split);
	surface = mix(surface,concrete*.57,verge*relief*smoothstep(.08,.51,edge)*.68*fade*loss);
	surface *= 1.-fade*loss*near_m*(.39*gutter*relief+.24*track*rub);
	surface = mix(surface,concrete,lip*relief*near_m*loss*fade);
	if (lane.z>.5 && near_m>.0) {
		float paint = (1.-smoothstep(.048,.087,abs(axis-.121)))*near_m;
		float stripe = (1.-smoothstep(.049,.098,abs(edge+.37)))*near_m;
		vec3 signal = mix(vec3(.48,.279,.076),vec3(.414,.369,.282),stripe);
		float cover = max(paint,stripe)*bare*loss*fade*(.46+.53*grain);
		surface = mix(surface,signal*(.52+grain*.49+grit_m*.59),cover*.78);
		matte = mix(matte,.73,cover);
	}
}
"""
