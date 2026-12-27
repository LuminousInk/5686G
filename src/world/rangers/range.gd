extends RefCounted

# The survey, farm geometry, travel pins and vehicle entrances share the
# sector centres. Positive local Z is the gate and faces a real road.
const REGISTER := "res://world/rangers/tracts.json"
const OFFICES := {
	"ut":["UT Tower","Supply post",-48.,3341.,0.],
	"radio":["Congress Radio","Ranger dispatch",-125.,3367.,1.0996],
	"east":["East Side","Lookout",244.,3347.,-.3491]}
static var sites: Dictionary = {}


static func setup(sectors: Array) -> void:
	if not sites.is_empty():
		return
	var chart: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REGISTER))
	for sector: Dictionary in sectors:
		if not chart.has(sector.id):
			continue
		var site: Dictionary = chart[sector.id]
		site.id = sector.id
		site.title = sector.title
		site.center = Vector2(sector.xz[0],sector.xz[1])
		site.end = Vector2(site.road[0],site.road[1])
		var vector: Vector2 = site.end-site.center
		site.length = vector.length()
		site.angle = atan2(vector.x,vector.y)
		site.radius = 51. if site.kind=="Village" else 38.
		sites[sector.id] = site


static func reserve(point: Vector2,radius: float) -> bool:
	if point.y<2120.-radius or point.y>4620.+radius:
		return false
	for site: Dictionary in sites.values():
		if point.distance_squared_to(site.center)<pow(site.radius+radius,2):
			return true
		var nearest := Geometry2D.get_closest_point_to_segment(point,site.center,site.end)
		if point.distance_squared_to(nearest)<pow(7.6+radius,2):
			return true
	return false


# Strip the old paving from beneath each holding. Sample actual dirt,
# pebbles and broken clay, cutting shallow furrows through the soil.
const BRANCH := """
	{
		vec2 origin = vec2(%f,%f);
		vec2 lane = vec2(%f,%f);
		float span = %f;
		vec2 st = vec2(dot(pos-origin,vec2(lane.y,-lane.x)),dot(pos-origin,lane));
		float hold = %f;
		float land_code = %f;
		float run = clamp(st.y,0.,span);
		float dogleg = smoothstep(32.,61.,run)*(1.-smoothstep(.79,.98,run/span))*sin(run*.066)*2.65;
		float reach = abs(st.x-dogleg);
		if((max(abs(st.x),abs(st.y))<hold+7. || (reach<8. && st.y>0. && st.y<span)) && dist_m<1150.){
			float wander = sin(st.y*.206)*.103+cos(st.y*.097)*.273;
			float bend = abs(st.x-dogleg-wander)+.31*fracture.x+.148*grit.b;
			float fleck = tx_noise(pos*1.89);
			float path = (1.-smoothstep(2.2,4.9,bend+seams*.78))*
					smoothstep(-23.,-11.,st.y)*(1.-smoothstep(span-11.,span,st.y));
			float rut = abs(bend-.988);
			float track = 1.-smoothstep(.073,.318,rut);
			float lag = tx_noise(st*vec2(.56,.16)+vec2(41.,2.74));
			track *= smoothstep(.246,.731,.33*fleck+.78*lag+.2*grit.r);
			float loose = smoothstep(.37,.62,tx_noise(pos*vec2(.24,.413)+84.)*.73+.38*fleck);
			float weather = tx_noise(pos*.078+tx_turn(pos)*.034);
			float line = smoothstep(.013,.045,abs(fract(bend*14.)-.5));
			float yard = 1.-smoothstep(hold*.73,hold+1.,length(st*vec2(1.07,.947))+.42*fracture.x+seams*4.);
			float press = smoothstep(.11,.57,tx_noise(pos*.102)+.34*fleck);
			float dark = 0.;
			float seedbed = 0.;
			if(land_code<3.5){
				// Maize seedbed to the east of the cart track, succulents on
				// the bee terraces. Rotation follows their irrigation pipe.
				vec2 field = st-vec2(14.35,1.);
				seedbed = 1.-smoothstep(.84,1.,max(abs(field.x)*.115,abs(field.y)*.054));
				float row = cos((field.x+.12*fracture.x)*5.027);
				dark = seedbed*(.19+.38*smoothstep(-.7,.55,row)+.14*fleck);
				vec2 lean = vec2(lane.y,-lane.x)*sin(field.x*5.027)*.23;
				normal_rough.xz += lean*seedbed*tx_near;
			}
			float top_h;
			vec3 grit_n;
			vec3 dirt = tx_sample(tx_detail*.256,13.,tx_dx*.256,tx_dy*.256,tx_relief_uv*.4,top_h,grit_n);
			float stone_h;
			vec3 stone_n;
			vec3 chips = tx_sample(tx_detail*.406,4.,tx_dx*.406,tx_dy*.406,tx_relief_uv*.42,stone_h,stone_n);
			float mixed = loose*(1.-.56*path)*(1.-.81*seedbed)*smoothstep(.24,.72,weather+.14*stone_h);
			vec3 hue = mix(vec3(.593,.443,.367),vec3(.814,.708,.56),press);
			vec3 powder = dirt*hue*(.66+.58*grit.r+.24*fleck);
			powder = mix(powder,chips*vec3(.846,.693,.59),mixed*.829);
			powder *= (1.-dark)*(.735+.295*weather+.192*loose);
			grit_n.xy = mix(grit_n.xy,stone_n.xy,mixed);
			// The downwind shoulder carries a light berm and intermittent ruts.
			powder += smoothstep(.172,.301,rut)*(1.-smoothstep(.315,.497,rut))*
				vec3(.025,.017,.009)*path*lag;
			powder = mix(powder,powder*vec3(1.175,1.12,1.05),path);
			powder *= 1.-track*(.145+.231*press-.067*line)*path;
			float mask = max(max(yard*.926,path),seedbed)*(1.-smoothstep(740.,1150.,dist_m));
			ALBEDO = mix(ALBEDO,powder,mask);
			normal_rough.xz = mix(normal_rough.xz,grit_n.xy*.91,mask*(.77-dark*.5));
			ROUGHNESS = mix(ROUGHNESS,clamp(.72+.29*grit_n.z-.3*dark,.55,.98),mask);
			AO *= 1.-mask*(.21*dark+.17*(1.-top_h));
		}
	}
"""


static func tracks() -> String:
	var code := "\nif(pos.y>2100. && pos.y<4690.){\n"
	for site: Dictionary in sites.values():
		var line: Vector2 = site.center.direction_to(site.end)
		code += BRANCH%[site.center.x,site.center.y,line.x,line.y,site.length,site.radius,
			4. if site.kind=="Village" else 1.]
	return code+"}\n"
