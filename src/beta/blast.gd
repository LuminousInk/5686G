extends RefCounted

# Ground-level fallout follows fractures and runoff, preserving the broad aerial mask.
const FINISH = """
	if (pos.y < -4675. && dist_m < 175.) {
		float weight = 1.-smoothstep(70.,175.,dist_m);
		vec2 plaza_uv = pos-vec2(-903.,-6643.);
		float apron = 1.-smoothstep(12.,22.,abs(plaza_uv.x)+3.*seams);
		apron *= 1.-smoothstep(22.,35.,abs(plaza_uv.y-14.));
		vec2 course = pos*vec2(.51,.39)+.05*(grit.rb-.5);
		vec2 offset = fract(course);
		vec2 edge = min(offset,1.-offset);
		float joint = smoothstep(.003,.021,min(edge.x,edge.y));
		float variation = tx_hash(floor(course));
		float gravel = tx_noise(pos*3.4)*.4+grit.g*.9+stone.g*.72;
		float seam = abs(tx_noise(pos*.28+grit.r*.28)-.49);
		float vein = 1.-smoothstep(.002,.041,seam);
		float patches = smoothstep(.54,.71,tx_relief(pos*.11)+.18*grit.r);
		float spill = clamp(patches*(.1+.69*vein+.29*(1.-joint)),0.,1.);
		vec3 ash = vec3(.055,.047,.037)*(.46+gravel);
		vec3 slab = mix(vec3(.08,.069,.055),vec3(.215,.183,.149),variation);
		slab *= (.37+.78*gravel)*(.27+.73*joint)*(1.-.57*vein);
		vec3 surface = mix(ash,slab,apron*smoothstep(.15,.51,variation+grit.r*.53));
		// Preserve the broken asphalt and fill channels under the ash.
		float pile = clamp(.29+.39*seams+.18*apron+.23*spill,.26,.87);
		vec3 charred = ALBEDO*mix(vec3(.56,.58,.56),vec3(.92,.86,.77),apron);
		ALBEDO = mix(ALBEDO,mix(charred,surface,pile),weight);
		EMISSION *= mix(1.,.006+spill,weight);
		ROUGHNESS = mix(ROUGHNESS,.86-.39*spill,weight);
	}
"""
