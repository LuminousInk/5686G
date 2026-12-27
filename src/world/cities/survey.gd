extends RefCounted

const Plan = preload("res://world/cities/plan.gd")
static var texture: ImageTexture


# Each city has a quadrant. Red holds street widths, green holds the
# former paved lots, blue the parcel bearing, and alpha the amount of shelter
# from wind near the foundation. Road ink takes priority over all lot ink.
static func raster(urban: Dictionary) -> ImageTexture:
	if texture:
		return texture
	var atlas := Image.create(2048,2048,false,Image.FORMAT_RGBA8)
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
			var azimuth := fposmod(float(site[2]),180.)/180.
			var ink := Color(0.,.57+.41*(seed_value/251.),azimuth,.04)
			atlas.fill_rect(Rect2i(p-radius,radius*2+Vector2i.ONE).intersection(Rect2i(Vector2i(origin),Vector2i(1018,1018))),ink)
			# Footings trap litter, fallen plaster and roof tiles. Let filtering
			# soften the two bands while keeping the survey angle discrete.
			for band in [9.,6.]:
				var half := Vector2i((Vector2.ONE*(1017.*band)/zone.size).round())
				ink.a = .49 if band>7. else .96
				var footprint := Rect2i(p-half,half*2+Vector2i.ONE)
				atlas.fill_rect(footprint.intersection(Rect2i(Vector2i(origin),Vector2i(1018,1018))),ink)
		for kind in ["edges","roads"]:
			var radius := 2 if kind=="roads" else 1
			var shade := Color(1.,.88,0.,.0) if radius==2 else Color(.53,.82,0.,.0)
			for row in urban[id][kind]:
				var prev := Vector2.ZERO
				for i in range(0,row.size(),2):
					var uv := (Vector2(row[i],row[i+1])-zone.position)/zone.size
					var point := origin+uv*1017.
					if i>0:
						var tangent := (point-prev)*zone.size
						shade.b = fposmod(tangent.angle(),PI)/PI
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
				vec4 pavement = textureLod(city_grid,street_uv,0.);
				float angle = texelFetch(city_grid,ivec2(street_uv*2048.),0).b*PI;
				vec2 axis = vec2(cos(angle),sin(angle));
				vec2 concrete_uv = vec2(dot(pos,axis),dot(pos,vec2(-axis.y,axis.x)));
				float shoulder = smoothstep(.3,.9,pavement.a);
				float road = pavement.r;
				float verge = smoothstep(.025,.58,road);
				vec2 metres = min(q,1.-q)*vec2(%f,%f);
				float fade = smoothstep(22.,112.,min(metres.x,metres.y)+115.*(strata_mask-.5));
				float broken = 1.-smoothstep(.73,1.58,blast+grit.g*.26);
				float concrete_mix=0., cracks=0., worn_oil=0., slab_joint=0., paving_mix=0.;
				if (pavement.g>.03) {
					vec2 slabs = concrete_uv/vec2(3.98,3.73);
					float attrition = tx_noise(pos*.091+vec2(7.41,-1.6));
					float rake = tx_noise(pos*.46+fracture*.37);
					slabs += .023*(grit.rg-.12);
					float cut = max(abs(fract(slabs.x)-.5),abs(fract(slabs.y)-.5));
					float joint = smoothstep(.479,.496,cut)*(1.-smoothstep(.06,.32,length(fwidth(slabs))));
					joint *= smoothstep(.28,.66,attrition+.43*rake)*.81;
					float piece = tx_hash(floor(slabs));
					float oil = tx_noise(pos*.119)+.4*grit.b;
					float cement = smoothstep(.27,.86,pavement.g)*fade;
					float damage = smoothstep(.45,.78,seams*.23+piece*.208+.24*oil+.31*attrition+
						.123*rake+.19*shoulder+.18*joint+.17*broken);
					// Windrows creep across a slab in the lee of each block.
					float scour = smoothstep(.36,.77,.44*tx_noise(tx_turn(pos)*vec2(.19,.048))+.3*rake+.4*damage);
					cement *= 1.-.82*scour;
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
				if (max(concrete_mix,paving_mix)>.01 && dist_m<500. && tx_zone>0.) {
					vec2 lifted = normal_rough.xz;
					float near_st = .31*(1.-smoothstep(142.,500.,dist_m))+.69*tx_near;
					tx_paving(tx_detail,tx_dx,tx_dy,tx_relief_uv,near_st,
						concrete_mix*tx_zone,paving_mix*tx_zone,cracks,broken,worn_oil,slab_joint,
						ALBEDO,lifted,ROUGHNESS,AO);
					// Broken expansion cuts meet wandering stress fractures.
					// Faded paint survives only on the sheltered apron, between
					// the carriageway and the ruined lots.
					float fissure = abs(tx_noise(pos*.237+vec2(.09)*grit.rb+fracture*.18)-.515);
					float traces = 1.-smoothstep(.002,.012+.14*fwidth(fissure),fissure);
					float leak = smoothstep(.49,.82,worn_oil+grit.r*.25);
					float crumble = tx_noise(pos*.81+vec2(41.5,18.72))+.36*grit.g;
					float filth = smoothstep(.21,.76,crumble*.54+leak*.42+shoulder*.29);
					float dust = (1.-smoothstep(.1,.53,pavement.a))*crumble*cracks;
					float mix_level = near_st*tx_zone*max(concrete_mix,paving_mix);
					vec3 cake = ALBEDO*(1.-.59*traces*smoothstep(.08,.43,filth+cracks));
					cake *= 1.-.349*filth-.217*shoulder;
					cake = mix(cake,vec3(.174,.119,.076)*(.5+grit.r*1.12),dust*.8);
					vec2 bay = abs(fract(concrete_uv/vec2(2.78,6.24)+vec2(.39,.16))-.5);
					float paint = smoothstep(.48,.493,bay.x)*(1.-smoothstep(.275,.35,bay.y));
					paint *= smoothstep(.56,.72,worn_oil)*(1.-smoothstep(.33,.66,crumble+.12*grit.r));
					paint *= (1.-verge)*(1.-shoulder)*(1.-smoothstep(19.,58.,dist_m));
					cake = mix(cake,vec3(.483,.331,.16)*(.79+.67*grit.r),paint*.68);
					ALBEDO = mix(ALBEDO,cake,mix_level);
					AO *= 1.-mix_level*(.24*traces+.17*filth+.18*shoulder);
					normal_rough.xz = lifted;
				}
				ALBEDO *= mix(1.,.115+.27*grit.r,broken);
				float pit = blast+(seams-.5)*.31;
				float hot = (1.-smoothstep(.07,.68,pit))*.52;
				hot += (1.-smoothstep(.0,.16,abs(pit-.82)))*(.07+.51*scorch);
				float density = smoothstep(.0,240.,min(metres.x,metres.y)+(basin-.5)*460.);
				float storm = %f*(1.-smoothstep(395.,645.,fallout+360.*(strata_mask-.5)))*density;
				storm *= smoothstep(.17,.61,basin*.51+seams*.26+strata_mask*.31);
				ALBEDO *= mix(vec3(1.),vec3(.42,.78,.325),storm*fade);
				EMISSION += mix(vec3(.18,.041,.006),vec3(.16,1.,.019),%f)
					*(hot*.61+storm*(.006+.024*seams)*(1.-.7*verge)*fade);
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
