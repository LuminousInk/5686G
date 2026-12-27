extends RefCounted

const Plan = preload("res://world/cities/plan.gd")
static var texture: ImageTexture


# Each city has a quadrant. Red holds street widths, green holds the
# former paved lots. Both masks remain registered when a lot is destroyed.
static func raster(urban: Dictionary) -> ImageTexture:
	if texture:
		return texture
	var atlas := Image.create(2048,2048,false,Image.FORMAT_RG8)
	var index := 0
	for id in Plan.AREAS:
		var zone: Rect2 = Plan.AREAS[id]
		var origin := Vector2(index%2,index/2)*1024.+Vector2.ONE*3
		for site: Array in urban[id].sites:
			var uv := (Vector2(site[0],site[1])-zone.position)/zone.size
			var p := Vector2i(origin+uv*1017.)
			var seed_value := posmod(int(site[0])*37+int(site[1])*131,251)
			var pad := Vector2(11.+seed_value%8,10.+seed_value%13)
			var radius := Vector2i((pad*1017./zone.size).ceil())
			var ink := Color(0.,.57+.41*(seed_value/251.),0.)
			atlas.fill_rect(Rect2i(p-radius,radius*2+Vector2i.ONE).intersection(Rect2i(Vector2i(origin),Vector2i(1018,1018))),ink)
		for kind in ["edges","roads"]:
			var radius := 2 if kind=="roads" else 1
			var shade := Color.WHITE if radius==2 else Color(.53,.82,0)
			for row in urban[id][kind]:
				var prev := Vector2.ZERO
				for i in range(0,row.size(),2):
					var uv := (Vector2(row[i],row[i+1])-zone.position)/zone.size
					var point := origin+uv*1017.
					if i>0:
						var steps := maxi(1,ceili(prev.distance_to(point)))
						for k in steps+1:
							var p := Vector2i(prev.lerp(point,float(k)/steps))
							var r := Vector2i(radius,radius)
							atlas.fill_rect(Rect2i(p-r,r*2+Vector2i.ONE),shade)
					prev = point
		index += 1
	atlas.generate_mipmaps()
	texture = ImageTexture.create_from_image(atlas)
	return texture


static func streets(urban: Dictionary) -> String:
	var index := 0
	var code := ""
	for id in Plan.AREAS:
		var r: Rect2 = Plan.AREAS[id]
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
			if (min(q.x,q.y)>=0. && max(q.x,q.y)<=1.) {
				float distance_m,blast=100.,fallout=5000.;
				%s
				vec2 street_uv = (q*1017.+vec2(%f,%f))/2048.;
				vec2 pavement = textureLod(city_grid,street_uv,0.).rg;
				float road = pavement.r;
				float verge = smoothstep(.025,.58,road);
				vec2 metres = min(q,1.-q)*vec2(%f,%f);
				float fade = smoothstep(22.,112.,min(metres.x,metres.y)+115.*(strata_mask-.5));
				float concrete_mix=0., cracks=0., worn_oil=0., slab_joint=0., paving_mix=0.;
				if (pavement.g>.03) {
					vec2 slabs = pos/4.33;
					slabs += .023*(grit.rg-.12);
					float cut = max(abs(fract(slabs.x)-.5),abs(fract(slabs.y)-.5));
					float joint = smoothstep(.471,.491,cut)*(1.-smoothstep(.1,.41,length(fwidth(slabs))));
					float piece = tx_hash(floor(slabs));
					float oil = tx_noise(pos*.119)+.4*grit.b;
					float cement = smoothstep(.27,.86,pavement.g)*fade;
					float damage = smoothstep(.46,.79,seams*.6+piece*.32+.28*oil);
					vec3 slab = mix(vec3(.075,.069,.062),vec3(.148,.136,.119),piece);
					float fissure = 1.-smoothstep(.022,.071,abs(tx_noise(pos*.34+grit.gb*.24)-.54));
					slab *= (.57+1.41*grit.g+.24*oil)*(1.-.32*fissure)*(1.-.51*joint);
					ALBEDO = mix(ALBEDO,slab,cement*(.81-.63*damage));
					ROUGHNESS = mix(ROUGHNESS,.69,cement);
					concrete_mix = cement;
					cracks = damage;
					worn_oil = oil;
					slab_joint = joint;
				}
				// Faded gutters follow the scanned street edges. Wind drifts
				// break up long runs of pavement and expose the soil below.
				if (road>.025) {
					float drift = tx_noise(pos*.067)+.25*grit.r+.12*seams;
					float patches = tx_noise(pos*.287)+.12*grit.g;
					float rim = 1.-smoothstep(.012,.12,abs(road-.43));
					float joints = abs(tx_noise(pos*.49+.19*grit.gb)-.52);
					float crust = smoothstep(.017,.047,joints);
					vec3 tar = mix(vec3(.024,.022,.021),vec3(.072,.066,.061),patches);
					tar *= (.72+.79*grit.g+seams*.22)*mix(.55,1.,crust);
					tar += vec3(.087,.068,.051)*rim*smoothstep(.3,.78,patches);
					float cover = .99-.78*smoothstep(.66,1.04,drift);
					paving_mix = verge*fade*cover;
					ALBEDO = mix(ALBEDO,tar,paving_mix);
				}
				float broken = 1.-smoothstep(.73,1.58,blast+grit.g*.26);
				if (max(concrete_mix,paving_mix)>.01 && dist_m<500. && tx_zone>0.) {
					vec2 lifted = normal_rough.xz;
					float near_st = .31*(1.-smoothstep(142.,500.,dist_m))+.69*tx_near;
					tx_paving(tx_detail,tx_dx,tx_dy,tx_relief_uv,near_st,
						concrete_mix*tx_zone,paving_mix*tx_zone,cracks,broken,worn_oil,slab_joint,
						ALBEDO,lifted,ROUGHNESS,AO);
					normal_rough.xz=lifted;
				}
				ALBEDO *= mix(1.,.115+.27*grit.r,broken);
				float pit = blast+(seams-.5)*.31;
				float hot = (1.-smoothstep(.07,.68,pit))*.52;
				hot += (1.-smoothstep(.0,.16,abs(pit-.82)))*(.07+.51*scorch);
				float density = smoothstep(.0,240.,min(metres.x,metres.y)+(basin-.5)*460.);
				float storm = %f*(1.-smoothstep(395.,645.,fallout+360.*(strata_mask-.5)))*density;
				storm *= smoothstep(.17,.61,basin*.51+seams*.26+strata_mask*.31);
				ALBEDO *= mix(vec3(1.),vec3(.25,.91,.18),storm*fade);
				EMISSION += mix(vec3(.18,.041,.006),vec3(.16,1.,.019),%f)
					*(hot*.61+storm*(.011+.061*seams)*(1.-.7*verge)*fade);
			}
		}
		"""%[r.position.x,r.position.y,r.size.x,r.size.y,mask,
			index%2*1024+3.5,index/2*1024+3.5,r.size.x,r.size.y,float(id=="dfw"),float(id=="dfw")]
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
			// Granite on Congress, lime around the mission, pressed bricks
			// at the cattle exchange. Chipping follows the actual bed joints.
			if (tx_near>0.) {
				float height_st;
				vec3 normal_st;
				vec3 exposed = tx_sample(tx_detail*.346,10.,tx_dx*.346,tx_dy*.346,
					tx_relief_uv*.32,height_st,normal_st);
				float erosion = smoothstep(.414,.81,1.-height_st+.38*joint+.21*lost);
				vec3 aggregate = mix(exposed*vec3(.715,.608,.497),exposed*vec3(.74,.383,.197),cattle);
				float ink = mix(.24,.72,erosion)*tx_near;
				surface = mix(surface,aggregate*(.781+.36*wear)*(1.-.62*joint),ink);
				float showing = paving*tx_near;
				normal_rough.xz = mix(normal_rough.xz,normal_st.xy*(.54+.5*erosion),showing);
				AO *= 1.-.37*joint*showing;
				ROUGHNESS = mix(ROUGHNESS,mix(.66,.95,erosion),showing);
			}
			ALBEDO = mix(ALBEDO,surface,paving*(1.-lost*.64));
			EMISSION *= 1.-paving*.9;
		}
	"""
	return code+preload("res://beta/blast.gd").FINISH
