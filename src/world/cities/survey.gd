extends RefCounted

const Plan = preload("res://world/cities/plan.gd")
static var texture: ImageTexture


# Each city has a quadrant. Main roads cover 5 texels, inferred edges one.
static func raster(urban: Dictionary) -> ImageTexture:
	if texture:
		return texture
	var atlas := Image.create(2048,2048,false,Image.FORMAT_R8)
	var index := 0
	for id in Plan.AREAS:
		var zone: Rect2 = Plan.AREAS[id]
		var origin := Vector2(index%2,index/2)*1024.+Vector2.ONE*3
		for kind in ["edges","roads"]:
			var radius := 2 if kind=="roads" else 0
			var shade := Color.WHITE if radius else Color(.56,0,0)
			for row in urban[id][kind]:
				var prev := Vector2.ZERO
				for i in range(0,row.size(),2):
					var uv := (Vector2(row[i],row[i+1])-zone.position)/zone.size
					var point := origin+uv*1017.
					if i>0:
						var steps := maxi(1,ceili(prev.distance_to(point)))
						for k in steps+1:
							var p := Vector2i(prev.lerp(point,float(k)/steps))
							if radius:
								atlas.fill_rect(Rect2i(p-Vector2i(2,2),Vector2i(5,5)),shade)
							else:
								atlas.set_pixelv(p,shade)
					prev = point
		index += 1
	atlas.generate_mipmaps()
	texture = ImageTexture.create_from_image(atlas)
	return texture


static func streets(urban: Dictionary, owner_roads := false) -> String:
	var index := 0
	var code := ""
	for id in Plan.AREAS:
		var r: Rect2 = Plan.AREAS[id]
		var asphalt := ""
		# Use the unmarked Road City asphalt where the survey has no lane
		# direction. Keep the survey mask, flood channels and impact damage.
		if owner_roads and id in ["austin","antone"]:
			asphalt = """
				vec2 local_road = pos*.16667;
				float lod_m = clamp(log2(max(1.,max(city_pixel.x,city_pixel.y)*156.)),0.,9.);
				vec3 base_road = textureLod(road_city,local_road,lod_m).rgb;
				vec3 alt_road = textureLod(road_city,vec2(-local_road.y,local_road.x)*.71,lod_m).rgb;
				pavement = mix(base_road,alt_road,smoothstep(.28,.61,clay.g))*(.55+.24*grit.g+.16*flakes);
			"""
		var local_hits: bool = id=="antone" and urban[id].get("radiant",false)
		var strike := ""
		if local_hits:
			# Contain the hot glass to the irregular scar and its ejecta.
			# The approach streets, concrete and the mission stay dusty.
			strike = """
				// Dust drifts along the broken street edges. Use the existing
				// caliche, stone and street maps all the way to the service alleys.
				float district = 1.-smoothstep(317.,556.,length((pos-vec2(-901.,7354.))*vec2(.88,1.1)));
				float drift = smoothstep(.37,.72,seams+.39*(clay.g-.28)+.23*(grit.r-.28));
				float edge = min(1.,(1.-verge)+.87*fringe);
				float ravel = district*intact*edge*(.41+.52*drift);
				vec3 ash = mix(pavement*.95,shoulder*.63,smoothstep(.17,.93,drift+.14*strata_mask));
				ALBEDO = mix(ALBEDO,ash,ravel*(1.-broken));
				// The crater floor contains pockets of melted glass.
				float cracked = tx_relief(tx_turn(pos)*.071+vec2(seams,basin));
				float lip = blast+.47*(seams-.5)+.16*(strata_mask-.5)+.16*(cracked-.5);
				float scar = 1.-smoothstep(.61,1.34,lip);
				vec3 clinker = stone*(.052+.56*abs(cracked-.51)+.25*grit.g);
				ALBEDO = mix(ALBEDO,clinker,scar*.87);
				float pool = 1.-smoothstep(.24,.49,lip);
				float veins = (1.-smoothstep(.0,.061,abs(cracked-.43)))*smoothstep(.44,.75,seams+.12*grit.r);
				float burn = pool*(.34+1.25*drift)+scar*scar*veins*.71;
				EMISSION += mix(vec3(.088,.47,.023),vec3(.63,1.52,.028),drift)*burn;
				ROUGHNESS = mix(ROUGHNESS,.26+.44*cracked,pool);
			"""
		var mask := ""
		for hit in urban[id].impacts:
			mask += """
			distance_m = length(pos-vec2(%f,%f));
			blast = min(blast,distance_m/%f);
			fallout = min(fallout,distance_m-%f);
			"""%[hit[0],hit[1],hit[2],hit[2]]
		code += """
		{
			vec2 q = (pos-vec2(%f,%f))/vec2(%f,%f);
			// Derivatives are undefined inside branches crossing a quadrant edge.
			vec2 city_pixel = fwidth(q)*1017.;
			if (min(q.x,q.y)>=0. && max(q.x,q.y)<=1.) {
				float distance_m,blast=100.,fallout=5000.;
				%s
				vec2 street_uv = (q*1017.+vec2(%f,%f))/2048.;
				// The broad stroke follows a surveyed artery. Thin inferred block
				// boundaries get a dusty trail, never a solid asphalt river crossing.
				float map_lod = clamp(log2(max(1.,max(city_pixel.x,city_pixel.y))),0.,4.);
				float road = textureLod(city_grid,street_uv,map_lod).r;
				float apron_mask = textureLod(city_grid,street_uv,max(1.,map_lod)).r;
				float grain_mask = (grit.b-.25)*.23+(clay.r-.28)*.18;
				float verge = smoothstep(.27,.82,road*.59+apron_mask*.41+grain_mask);
				float fringe = smoothstep(.018,.33,apron_mask)*(1.-verge);
				float intact = (1.-smoothstep(.2,.91,wash))*(1.-smoothstep(.03,.17,slope));
				vec2 metres = min(q,1.-q)*vec2(%f,%f);
				float fade = smoothstep(22.,112.,min(metres.x,metres.y)+115.*(strata_mask-.5));
				vec3 pavement = vec3(.043,.039,.033)*(.41+grit.g+.44*flakes);
				%s
				vec3 shoulder = mix(vec3(.109,.084,.057),vec3(.223,.166,.105),seams);
				// Keep the surveyed centreline and masks. The existing road and
				// apron texels identify the ravelled shoulder; reuse the real
				// caliche/gravel samples for a graded, dusty pavement edge.
				float ragged_edge = (1.-smoothstep(.52,.96,verge))*smoothstep(.27,.66,road);
				ragged_edge *= smoothstep(.30,.72,seams+.18*grain_mask);
				vec3 loose_edge = shoulder*(.55+.9*flakes);
				pavement = mix(pavement,loose_edge,ragged_edge*.46);
				ALBEDO = mix(ALBEDO,loose_edge,fringe*fade*intact*.76);
				ALBEDO = mix(ALBEDO,pavement,verge*fade*intact);
				ROUGHNESS = mix(ROUGHNESS,mix(.68+.17*grit.g,.94,ragged_edge*.62),verge*fade*intact);
				float broken = 1.-smoothstep(.73,1.58,blast+grit.g*.26);
				ALBEDO *= mix(1.,.115+.27*grit.r,broken);
				float pit = blast+(seams-.5)*.31;
				float hot = (1.-smoothstep(.07,.68,pit))*.52;
				hot += (1.-smoothstep(.0,.16,abs(pit-.82)))*(.07+.51*scorch);
				float density = smoothstep(.0,240.,min(metres.x,metres.y)+(basin-.5)*460.);
				float storm = %f*(1.-smoothstep(395.,645.,fallout+360.*(strata_mask-.5)))*density;
				storm *= smoothstep(.17,.61,basin*.51+seams*.26+strata_mask*.31);
				ALBEDO *= mix(vec3(1.),vec3(.25,.91,.18),storm*fade);
				EMISSION += mix(vec3(.18,.041,.006),vec3(.16,1.,.019),%f)
					*(hot*%f+storm*(.011+.061*seams)*(1.-.7*verge)*fade);
				%s
			}
		}
		"""%[r.position.x,r.position.y,r.size.x,r.size.y,mask,
			index%2*1024+3.5,index/2*1024+3.5,r.size.x,r.size.y,asphalt,float(id=="dfw"),float(id=="dfw" or local_hits),.045 if local_hits else .61,strike]
		index += 1
	# Faded paving, alternating stretcher bond and spalled expansion joints.
	code += """
		vec2 congress = pos-vec2(8.,3289.);
		vec2 patio = pos-vec2(-771.,7517.);
		vec2 exchange = pos-vec2(-2614.,-5923.);
		float court = max(1.-smoothstep(3.8,4.5,abs(congress.x)),1.-smoothstep(16.,17.,congress.y));
		court *= 1.-smoothstep(.97,1.06,max(abs(congress.x)*.033,abs(congress.y-11.)*.026));
		float plaza = 1.-smoothstep(.95,1.02,max(abs(patio.x)/16.,abs(patio.y-19.)/23.));
		float cattle = 1.-smoothstep(.95,1.02,max(abs(exchange.x)/14.,abs(exchange.y+18.)/61.));
		float paving = max(max(court,plaza),cattle);
		if(paving>0.){
			vec2 tile = pos*mix(vec2(.64),vec2(2.8,5.6),cattle);
			tile.x+=.5*mod(floor(tile.y),2.);
			float wear = tx_hash(floor(tile));
			float edge = max(abs(fract(tile.x)-.5),abs(fract(tile.y)-.5));
			float joint = smoothstep(.46,.5,edge)*(1.-smoothstep(.05,.42,length(fwidth(tile))));
			vec3 lime = mix(vec3(.24,.185,.125),vec3(.20,.077,.039),cattle);
			vec3 surface = lime*(.51+.43*wear+.81*grit.r)*(1.-joint*.72);
			float lost = smoothstep(.36,.68,wear*.3+seams*.54+grit.g*.6);
			ALBEDO = mix(ALBEDO,surface,paving*(1.-lost*.64));
			EMISSION *= 1.-paving*.9;
		}
	"""
	return code+preload("res://beta/blast.gd").FINISH
