extends RefCounted

# Ruts flare into the verge directly on the terrain. No floating decal.
static func paint(profile) -> String:
	var zones := ""
	for site: Dictionary in profile.pullouts:
		zones += """
		{
			vec2 delta = pos-vec2(%f,%f);
			if(dot(delta,delta)<650.){
				vec2 axis = vec2(%f,%f);
				court_pos = vec2(dot(delta,axis),dot(delta,vec2(-axis.y,axis.x)));
				has_court = true;
			}
		}
		"""%[site.x-profile.depot.x,site.z-profile.depot.z,cos(site.yaw),-sin(site.yaw)]
	return """
	{
		vec2 court_pos = vec2(0.);
		bool has_court = false;
		%s
		if(has_court){
			float sweep = smoothstep(4.,19.,court_pos.y);
			float track = abs(abs(court_pos.x)-3.1-5.4*sweep);
			float breakup = (seams-.45)*1.45+(grit.x-.3)*1.4;
			float lane = (1.-smoothstep(1.45,3.45,track+breakup))*smoothstep(1.,7.,court_pos.y);
			lane *= 1.-smoothstep(15.,18.,court_pos.y);
			float forecourt = 1.-smoothstep(.79,1.09,length((court_pos-vec2(0.,1.6))/vec2(13.,10.))+.09*breakup);
			float tread = (1.-smoothstep(.06,.28,abs(track-.91)+.036*breakup))*lane;
			vec3 packed_soil = mix(vec3(.113,.076,.042),vec3(.293,.214,.138),.38+grit.r*.57+salt*.11);
			packed_soil *= (.66+clay.r*.87+grit.b*.32)*(1.-tread*.42);
			float scuff = max(lane,forecourt)*.85;
			ALBEDO=mix(ALBEDO,packed_soil,scuff);
			ROUGHNESS=mix(ROUGHNESS,.81-.17*tread,scuff);
		}
	}
	"""%zones + preload("res://world/eden/floor.gd").paint()
