extends RefCounted

# A local patch in the existing pullout material. Use the terrain's own
# sampled turf, rough stone and earth. No overlay geometry or extra textures.
# The path follows the player route from the coach turn to the valve house.
const PAINT := """
	{
		vec2 hollow = pos - vec2(-722.,5409.);
		vec2 limit = (hollow-vec2(16.,-22.))/vec2(272.,240.);
		if(dot(limit,limit)<1.){
			float margin = length(limit) + (seams-.5)*.24;
			float cover = 1.-smoothstep(.53,.91,margin);
			float grain = dot(grit,vec3(.28,.55,.17));
			float loam = dot(earth,vec3(.45,.42,.13));
			float stand = tx_noise(hollow*.151+warp*2.);
			float moisture = 1.-smoothstep(.5,21.,v_vertex.y+6.*(seams-.5));
			float mottling = clamp(turf.g*1.38+grain*.41+loam*.57,0.,1.);
			float moss = smoothstep(.28,.76,.38*seams+.48*moisture+.22*stand+.24*mottling);
			vec3 mat = mix(vec3(.097,.061,.033),vec3(.039,.069,.021),moss);
			mat *= .27+1.16*mottling+.64*loam;
			float drifts = .22*seams+.32*stand+.29*strata_mask+.51*grain+.19*straw.g;
			float litter = smoothstep(.664,.806,drifts);
			vec3 leaves = vec3(.164,.047,.017)*(.35+loam*.94+grain*.83+straw.g*.57);
			mat = mix(mat,leaves,litter*.86);
			float rock = smoothstep(.064,.218,slope+.033*seams+.04*(stone.g-.26));
			vec3 scarp = vec3(.175,.144,.103)*(.39+1.31*stone.g+.27*salt+.32*stand);
			mat = mix(mat,mix(scarp,shelf*.73,.26),rock);
			float wear = 0.;
			float gravel_turn = 0.;
			if(dot(hollow,hollow)<10404.){
				__PATH__
				vec2 pivot = hollow-vec2(12.92,-2.54);
				// The driver rounds the old tree island and parks above the pool.
				vec2 pace = vec2(dot(pivot,vec2(.8,.6)),dot(pivot,vec2(.6,-.8)));
				float circle = abs(length(pivot)-7.45);
				float spur = abs(pace.y-7.45+smoothstep(4.,41.,pace.x)*19.14);
				float wheel = mix(circle,spur,smoothstep(0.,4.,pace.x));
				float fade = 1.-smoothstep(17.,37.,pace.x);
				float tracks = (1.-smoothstep(.11,.48,abs(wheel-.96)+.11*(grit.r-.26)))*fade;
				gravel_turn = (1.-smoothstep(1.73,3.81,wheel+.49*(seams-.5)))*fade;
				vec3 chalk_road = vec3(.212,.154,.096)*(.49+grain*1.04+.56*clay.g);
				mat = mix(mat,mix(vec3(.128,.075,.039),chalk_road,.74),wear);
				mat = mix(mat, chalk_road*(1.-.27*tracks),gravel_turn);
			}
			float use = max(wear,gravel_turn);
			ALBEDO = mix(ALBEDO,mat,cover*.98);
			float gloss = .86-.23*moisture*(1.-rock)*(1.-use)-.12*grit.b;
			ROUGHNESS = mix(ROUGHNESS,gloss,cover);
			SPECULAR = mix(SPECULAR,.24+.12*moisture,cover);
			normal_rough.xz = mix(normal_rough.xz,
				mix(earth_n*.62,rock_xy*.82,rock*(1.-use))*near_mask,cover*.76);
		}
	}
"""


static func paint() -> String:
	# The spillway path and the foot of the ridge get pedestrian wear.
	# Less-used forest paths remain open but unpaved.
	var paths := [
		[[-3.,6.],[1.,-7.],[10.,-9.],[20.,-10.],[31.,-10.6],[38.,-15.5],
			[38.,-23.],[36.5,-31.5],[29.,-35.],[19.,-35.],[14.,-32.],[10.,-28.]],
		[[1.,-7.],[1.,-16.],[5.9,-24.],[10.,-28.],[12.4,-33.8],[15.,-38.],[15.,-45.]],
		[[-28.,16.],[-32.,8.],[-30.,1.],[-33.,-7.],[-32.,-14.],[-27.,-22.]]]
	var trail := """
				float strand = 10000.;
				vec2 offset;
				vec2 run;
	"""
	for path: Array in paths:
		for i in range(1,path.size()):
			var start: Array = path[i-1]
			var next: Array = path[i]
			trail += """
				offset = hollow-vec2(%f,%f);
				run = vec2(%f,%f);
				offset -= run*clamp(dot(offset,run)/dot(run,run),0.,1.);
				strand = min(strand,dot(offset,offset));
			""" % [start[0],start[1],next[0]-start[0],next[1]-start[1]]
	trail += """
				float breakup = (seams-.41)*.58+(grit.b-.27)*.49;
				wear = (1.-smoothstep(.32,1.53,sqrt(strand)+breakup))*.85;
	"""
	return PAINT.replace("__PATH__",trail)
