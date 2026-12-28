extends RefCounted

# Keep the original survey at array indices 0–3. Distances are metres, and the
# texture pairs store colour + displacement and tangent normal + roughness.
const SETS := ["dry_ground_rocks","mud_cracked_dry_03","dry_river_pebbles","dry_riverbed_rock",
	"rock_face_03","concrete_debris","cracked_concrete_02","aerial_asphalt_01",
	"dirt_aerial_03","rocky_trail_02","rubble","sandstone_cracks"]

const FUNCTIONS := """
// The fine scans share a much smaller domain distortion than the watershed.
// Silt fills a depression before it covers a stone. Tangents on rotated samples
// turn back to the terrain basis so a sunlit edge always faces the same way.
vec2 tx_tangent(vec2 xy) {
	return vec2(dot(xy,vec2(.8,-.6)),dot(xy,vec2(.6,.8)));
}
float tx_contact(float deposit,float height_a,float height_b) {
	return smoothstep(.19,.81,deposit+min(deposit,1.-deposit)*.93*(height_b-height_a));
}
vec3 tx_sample(vec2 uv,float layer,vec2 dx_uv,vec2 dy_uv,vec2 parallax,
			   out float height,out vec3 grain_n) {
	vec3 sample_pos = vec3(uv,layer);
	if (dot(parallax,parallax)>.00000004) {
		float h = textureGrad(_texture_array_albedo,sample_pos,dx_uv,dy_uv).a;
		sample_pos.xy += parallax*(h-.51);
	}
	vec4 tint = textureGrad(_texture_array_albedo,sample_pos,dx_uv,dy_uv);
	vec4 micro = textureGrad(_texture_array_normal,sample_pos,dx_uv,dy_uv);
	height = tint.a;
	grain_n = vec3((micro.rg-.5)*2.,micro.a);
	return tint.rgb;
}
void tx_paving(vec2 p,vec2 dx_uv,vec2 dy_uv,vec2 parallax,float depth_fade,
			   float paving,float road,float damage,float impact,float oil,float joint,
			   inout vec3 surface,inout vec2 emboss,inout float matte,inout float shade) {
	vec3 cement_n,debris_n,rubble_n,tar_n;
	float cement_h,debris_h,rubble_h,tar_h;
	vec3 cement_rgb = tx_sample(p*.331,10.,dx_uv*.331,dy_uv*.331,parallax*.22,cement_h,cement_n);
	vec3 debris_rgb = tx_sample(tx_turn(p)*.411,9.,tx_turn(dx_uv)*.411,tx_turn(dy_uv)*.411,
		tx_turn(parallax)*.41,debris_h,debris_n);
	vec3 rubble_rgb = tx_sample(p*.216,14.,dx_uv*.216,dy_uv*.216,parallax*.28,rubble_h,rubble_n);
	vec3 tar_rgb = tx_sample(tx_turn(p)*.052,11.,tx_turn(dx_uv)*.052,tx_turn(dy_uv)*.052,
		vec2(0.),tar_h,tar_n);
	float loose = tx_contact(clamp(damage*.84+impact*.49,0.,1.),cement_h,debris_h);
	float tilt = tx_contact(clamp(oil*.74+impact*.39+damage*.31-.06,0.,1.),debris_h,rubble_h);
	// Broken slabs in impact zones, pea gravel on the margins, stained seams on asphalt.
	vec3 pile = mix(debris_rgb*vec3(.56,.52,.48),rubble_rgb*vec3(.49,.45,.41),tilt);
	vec3 blocks = mix(cement_rgb*vec3(1.23,1.21,1.19),pile,loose);
	blocks *= (1.-joint*.58)*(.83+.28*oil);
	debris_n.xy=tx_tangent(debris_n.xy);
	tar_n.xy=tx_tangent(tar_n.xy);
	vec3 grain = mix(cement_n,mix(debris_n,rubble_n,tilt),loose);
	float collapse = mix(cement_h,mix(debris_h,rubble_h,tilt),loose);
	float border = smoothstep(.1,.88,(1.-road)*.78+impact*.53+damage*.34);
	// A coarse asphalt scan supplies tar repairs. The finer aggregate
	// runs on a different bearing, with gravel exposed in the splits.
	vec3 chip_n;
	float chip_h;
	vec3 chip_rgb = tx_sample(p*.616,3.,dx_uv*.616,dy_uv*.616,parallax*.61,chip_h,chip_n);
	float sand = smoothstep(.21,.79,.46*oil+.13*damage+.42*debris_h+.25*chip_h-.18);
	vec3 binder = tar_rgb*vec3(.397,.412,.429);
	vec3 aggregate = chip_rgb*vec3(.42,.428,.44);
	vec3 tar_seal = mix(binder,aggregate,(.26+.43*sand)*depth_fade);
	vec3 paved = mix(tar_seal,pile,border*.72);
	paved *= (.63+.47*oil+.23*cement_h)*mix(1.,clamp(.48+1.29*chip_h,.52,1.52),depth_fade);
	vec3 crown_n = mix(tar_n+vec3(cement_n.xy*.32+chip_n.xy*.79,0.),debris_n,border);
	float kind = smoothstep(.11,.85,road);
	float visible = clamp(max(paving,road)*(.29+.61*depth_fade),0.,1.);
	surface = mix(surface,mix(blocks,paved,kind),visible);
	grain = mix(grain,crown_n,kind);
	emboss = mix(emboss,grain.xy,visible*depth_fade);
	matte = mix(matte,clamp(grain.b-.09*oil,.32,.99),visible);
	shade *= 1.-visible*depth_fade*clamp(.45-mix(collapse,tar_h,kind),0.,.36);
}
"""

const GROUND := """
	vec2 tx_detail = pos + fracture*.17+veer*.37+warp*1.13;
	vec2 tx_dx = dFdx(tx_detail);
	vec2 tx_dy = dFdy(tx_detail);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD-v_vertex);
	vec2 tx_relief_uv = .034*to_eye.xz/max(abs(to_eye.y),.32)*(1.-smoothstep(2.2,11.,dist_m));
	float tx_zone = smoothstep(158.,234.,max(abs(pos.x),abs(pos.y)));
	float tx_near = 1.-smoothstep(52.,315.,dist_m);
	vec3 tx_wall_uv = v_vertex*.19;
	vec3 face_dx = dFdx(tx_wall_uv), face_dy = dFdy(tx_wall_uv);
	if (tx_zone>0.) {
		// Twenty-five-metre aerial photogrammetry carries stones, stains
		// and scuffs across the transition to the long valley view.
		vec2 aerial_uv = tx_turn(pos+warp*15.+veer*1.4)*.032;
		vec4 dunes = texture(_texture_array_albedo,vec3(aerial_uv,12.));
		vec4 drift_tx = texture(_texture_array_albedo,vec3(pos*.0097+warp,4.));
		vec3 dusting = mix(dunes.rgb*vec3(.86,.87,.97),drift_tx.rgb*vec3(.52,.55,.75),
			smoothstep(.32,.75,strata_mask+veer.x*.26));
		float ferric = smoothstep(.28,.77,basin*.46+survey_mask.b*.31+scree*.27);
		vec3 oxide = mix(vec3(.89,.98,1.07),vec3(1.17,.88,.75),ferric);
		float mottling = clamp(.56+dunes.a*.73+drift_tx.a*.24,.54,1.28);
		vec3 tint_tx = mix(ALBEDO*mottling,dusting*oxide*variation,
			(.19+.24*middle)*(1.-.76*scorch)*(1.-.59*chalk));
		float grit_height = .45;
		vec3 makeup = vec3(normal_rough.xz,ROUGHNESS);
		float exposed = smoothstep(.12,.92,max(wash,max(runoff,.7*gully+.37*sediment)));
		if (tx_near>.0) {
			vec3 trail_n,pebble_n,crust_n;
			float trail_h,pebble_h,crust_h;
			vec3 grit_rgb = tx_sample(tx_detail*.238,4.,tx_dx*.238,tx_dy*.238,tx_relief_uv*.27,pebble_h,pebble_n);
			vec3 trail_rgb = tx_sample(tx_turn(tx_detail)*.443,13.,tx_turn(tx_dx)*.443,tx_turn(tx_dy)*.443,
				tx_turn(tx_relief_uv)*.42,trail_h,trail_n);
			vec3 crust_rgb = tx_sample(tx_detail*.52,5.,tx_dx*.52,tx_dy*.52,tx_relief_uv*.26,crust_h,crust_n);
			trail_n.xy = tx_tangent(trail_n.xy);
			float grit_mix = tx_contact(smoothstep(.23,.82,splay+.25*fracture.y+.34*(seams-.5)),trail_h,pebble_h);
			grit_height = mix(trail_h,pebble_h,grit_mix);
			vec3 loose_rgb = mix(trail_rgb*vec3(.53,.54,.68),grit_rgb*vec3(.54,.57,.77),grit_mix);
			vec3 grains = mix(trail_n,pebble_n,grit_mix);
			float crust = smoothstep(.43,.82,sediment*.31+seams*.51+scab*.24+wash*.34-.43*scorch);
			float cakes = tx_contact(crust,grit_height,crust_h);
			loose_rgb = mix(loose_rgb,crust_rgb*vec3(.283,.296,.335),cakes);
			grains = mix(grains,crust_n,cakes);
			grit_height = mix(grit_height,crust_h,cakes);
			if (exposed>.001) {
				vec3 shale_n,wash_n;
				float shale_h,wash_h;
				vec3 shale = tx_sample(tx_turn(tx_detail)*.322,7.,tx_turn(tx_dx)*.322,tx_turn(tx_dy)*.322,
					tx_turn(tx_relief_uv)*.32,shale_h,shale_n);
				vec3 gravel = tx_sample(tx_detail*.468,6.,tx_dx*.468,tx_dy*.468,tx_relief_uv*.51,wash_h,wash_n);
				shale_n.xy = tx_tangent(shale_n.xy);
				float cover = tx_contact(clamp(.19+.62*splay+.21*gully-.17*lip,0.,1.),shale_h,wash_h);
				float fill_h = mix(shale_h,wash_h,cover);
				float reach = tx_contact(exposed,grit_height,fill_h);
				loose_rgb = mix(loose_rgb,mix(shale*vec3(1.19,1.13,1.),gravel*.76,cover),reach);
				grains = mix(grains,mix(shale_n,wash_n,cover),reach);
				grit_height = mix(grit_height,fill_h,reach);
			}
			float rocks = clamp(chalk*.88+scarp*.41,0.,1.);
			float packed = tx_near*(1.-rocks*.8)*(.87-.64*scorch-.14*meadow);
			loose_rgb *= oxide*(.68+.39*scree+.24*dunes.a)*variation;
			loose_rgb *= 1.-.49*survey_mask.r;
			tint_tx = mix(tint_tx,loose_rgb,packed);
			makeup = mix(makeup,grains,packed);
		}
		if (chalk>.01) {
			// Side projections follow bedding height, not horizontal distance.
			// Project normals back into the same tangent frame as the ground.
			vec3 cap_n,west_n,south_n;
			float cap_h,west_h,south_h;
			vec3 cap = tx_sample(tx_wall_uv.xz*1.65,15.,face_dx.xz*1.65,face_dy.xz*1.65,tx_relief_uv*.24,cap_h,cap_n);
			vec3 west = tx_sample(tx_wall_uv.zy,8.,face_dx.zy,face_dy.zy,vec2(0.),west_h,west_n);
			vec3 south_face = tx_sample(tx_wall_uv.xy+vec2(.38,.17),8.,face_dx.xy,face_dy.xy,vec2(0.),south_h,south_n);
			vec3 cap_color = cap*vec3(.341,.375,.447)*axis.y;
			vec3 clip_color = (cap_color+(west*axis.x+south_face*axis.z)*vec3(.88,.83,.79))*bands;
			clip_color *= mix(vec3(.94,1.,1.06),vec3(1.18,.84,.75),chalk_basin*.71+ferric*.23);
			vec2 cliff_n = vec2(west_n.y*sign(v_normal.x),-west_n.x)*axis.x;
			cliff_n += vec2(south_n.x,-south_n.y*sign(v_normal.z))*axis.z + cap_n.xy*axis.y;
			float rocks = chalk*(.31+.54*tx_near);
			makeup = mix(makeup,vec3(cliff_n,.87),rocks);
			tint_tx = mix(tint_tx,clip_color*mottling*(1.-.54*survey_mask.r),rocks);
			grit_height = mix(grit_height,dot(vec3(west_h,cap_h,south_h),axis),rocks);
		}
		float micro_shadow = clamp(.76+grit_height*.53,.63,1.12);
		tint_tx *= mix(1.,micro_shadow,tx_near)*(1.-.49*wet_tx);
		ALBEDO = mix(ALBEDO,tint_tx,tx_zone);
		normal_rough.xz = mix(normal_rough.xz,makeup.xy*1.14*tx_near,tx_zone);
		ROUGHNESS = mix(ROUGHNESS,mix(clamp(makeup.b,.48,.985),.25,wet_tx),tx_zone*tx_near*(1.-scorch));
		AO *= min(1.,mix(1.,micro_shadow,tx_near*tx_zone));
	}
"""
