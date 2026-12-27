extends RefCounted

# Extras share the lot's existing atlas material, batch, archive tag and culling.
# Alpha selects masonry, unfenestrated metal, or illuminated glass in that shader.
const IRON := Color(.13,.14,.135,.63)
const RUST := Color(.36,.17,.085,.63)
const DARK := Color(.057,.058,.051,.63)
const BONE := Color(.63,.52,.39,.63)
const PAINT := [
	Color(.48,.21,.105,.63),Color(.135,.27,.265,.63),
	Color(.48,.33,.125,.63),Color(.185,.23,.14,.63)]
const BULB := Color(.85,.395,.125,.12)


static func detail(kit, batch, p: Vector3, size: Vector3, seed_value: int, ruin: bool,
		wall: Color, roof: Color) -> void:
	var sign_x := 1 if seed_value&8 else -1
	var sign_z := 1 if seed_value&16 else -1
	var style := (seed_value>>12)&3
	var metal: Color = PAINT[(seed_value>>8)&3]
	if not ruin:
		if size.y<24.:
			shops(kit,batch,p,size,sign_x,style,metal)
		else:
			tower(kit,batch,p,size,sign_x,sign_z,style,roof)
		return
	# Follow the two surviving walls exactly. Keep new ground-level pieces inside
	# their collision footprints and all projecting lintels above the open route.
	var h := maxf(2.5,snappedf(size.y*(.11+.081*(seed_value%8)),3.5))
	var low := maxf(2.,snappedf(h*.52,1.))
	var z := (size.z*.5-1.5)*sign_z
	var x := (size.x*.5-1.5)*sign_x
	var corner := p+Vector3(x,0,z)
	var head := p+Vector3(0,h,z)
	var y := maxf(3.45,low+.42)
	var lean := sign_x*(.12+.04*((seed_value>>15)&3))
	match style:
		0:
			# The upper lift machinery is exposed on the service core.
			var rise := 3.5+1.75*((seed_value>>18)&3)
			kit.box(batch,corner+Vector3.UP*(h+rise)*.5,Vector3(2.8,h+rise,3.24),wall.darkened(.42))
			var lid := corner+Vector3.UP*(h+rise)
			kit.box(batch,lid,Vector3(3.2,.34,3.52),roof)
			for i in [-1,1]:
				var foot := lid+Vector3(i*1.05,0,0)
				kit.box(batch,foot+Vector3.UP*1.27,Vector3(.18,2.65,1.98),RUST)
				kit.box(batch,foot+Vector3(0,-rise*.5,sign_z*1.68),Vector3(.14,rise,.17),IRON)
			kit.box(batch,lid+Vector3.UP*2.5,Vector3(2.7,.27,2.34),IRON,.08)
			kit.box(batch,lid+Vector3.UP*.89,Vector3(1.62,1.48,1.7),metal)
			kit.box(batch,lid+Vector3.UP*1.3,Vector3(.15,3.22,.16),RUST,.68)
			kit.box(batch,head+Vector3(-x*.45,-.63,-sign_z*1.5),Vector3(size.x*.57,.67,1.2),roof,-lean)
		1:
			# Torn open street elevation. Leave the old steel grid and just
			# a few spandrels above the player's head.
			var span := size.x-2.9
			var tip := p+Vector3(x,y,-z)
			var post_h := y+3.28+float((seed_value>>16)&3)
			kit.box(batch,tip+Vector3.UP*(post_h*.5-y),Vector3(.53,post_h,.64),RUST)
			kit.box(batch,tip,Vector3(.81,.4,3.47),IRON)
			for floor_id in 2:
				var arm := span*(.89-.38*floor_id)
				var beam := tip+Vector3(-sign_x*arm*.5,3.12*floor_id,0)
				kit.box(batch,beam,Vector3(arm,.28,.34),IRON)
				kit.box(batch,beam+Vector3.UP*.195,Vector3(arm,.17,.68),RUST)
			kit.box(batch,tip+Vector3(-sign_x*1.92,1.55,0),Vector3(5.06,.2,.24),RUST,-sign_x*.68)
			kit.box(batch,tip+Vector3(-sign_x*span*.71,.89,0),Vector3(3.08,1.69,.24),metal,lean)
			kit.box(batch,tip+Vector3(-sign_x*span*.47,1.89,0),Vector3(.21,3.83,.32),IRON)
			kit.box(batch,tip+Vector3(0,-.43,sign_z*1.23),Vector3(2.25,.3,3.46),roof,lean)
			kit.box(batch,head+Vector3(-x*.6,.76,0),Vector3(3.14,2.3,2.86),wall.darkened(.5),-lean)
		2:
			# A blown-out boiler hall. One stack stops at the first collar.
			for i in 2:
				var chimney := head+Vector3(sign_x*(size.x*.23-2.13*i),0,0)
				var height := 2.1 if i else 5.6+float((seed_value>>19)&3)
				kit.box(batch,chimney+Vector3.UP*height*.5,Vector3(1.22,height,1.22),RUST)
				kit.box(batch,chimney+Vector3.UP*(height-.25),Vector3(1.45,.39,1.45),BONE)
				kit.box(batch,chimney+Vector3.UP*height,Vector3(1.11,.15,1.11),DARK)
			var top := head+Vector3(-x*.4,1.,-sign_z*.22)
			kit.box(batch,top,Vector3(size.x*.5,.36,3.41),IRON,-lean)
			kit.box(batch,top+Vector3(0,-.14,-sign_z*1.44),Vector3(size.x*.51,.42,.16),RUST,-lean)
			for i in 3:
				var fin := p+Vector3(x+sign_x*1.47,low*.5,(i-1)*2.16)
				kit.box(batch,fin,Vector3(.34,low+.66,.45),roof)
		_:
			# Cantilevered floors broken at unequal lengths, with a hung wall
			# panel and bent reinforcement over the inner corner.
			for i in 3:
				var reach := size.x*(.55-.13*i)
				var slab := corner+Vector3(-sign_x*reach*.5,y+i*2.55,-sign_z*2.17)
				kit.box(batch,slab,Vector3(reach+.6,.48,4.3),roof,lean*(1.-i*.55))
				kit.box(batch,slab+Vector3(0,.11,-sign_z*2.13),Vector3(reach,.19,.22),RUST,lean*(1.-i*.55))
			var remnant := corner+Vector3(-sign_x*.23,(y+5.42)*.5,-sign_z*2.84)
			kit.box(batch,remnant,Vector3(.94,y+5.42,1.02),roof)
			kit.box(batch,remnant+Vector3(sign_x*.71,2.,0),Vector3(.54,4.86,3.11),metal,lean)
			for i in 3:
				var stitch := corner+Vector3(-sign_x*(.22+i*.34),y+5.47,-sign_z*3.1)
				kit.box(batch,stitch,Vector3(.11,1.62+i*.39,.11),RUST,lean*i)


static func shops(kit,batch,p:Vector3,size:Vector3,side:int,style:int,paint:Color) -> void:
	for face in [-1,1]:
		var street := p+Vector3(0,0,face*size.z*.5)
		var entrance := street+Vector3(side*size.x*.19,0,0)
		var wide := 4.21 if style==0 else 2.28
		kit.box(batch,entrance+Vector3(0,1.11,.032*face),Vector3(wide,3.48,.135),DARK)
		kit.box(batch,entrance+Vector3(0,2.85,.1*face),Vector3(wide+.29,.21,.22),paint)
		var window := street+Vector3(-side*size.x*.21,1.52,.05*face)
		kit.box(batch,window,Vector3(size.x*.31,1.8,.116),IRON)
		if style==1:
			for i in [-1,1]:
				kit.box(batch,window+Vector3(0,i*.22,face*.081),Vector3(size.x*.32,.19,.085),RUST,i*.23)
		else:
			kit.box(batch,window+Vector3(0,-.95,face*.05),Vector3(size.x*.33,.19,.31),BONE)
			kit.box(batch,window+Vector3(0,0,face*.076),Vector3(.15,1.8,.1),paint)
		var bulb := BULB if face==side and style==3 else BONE
		kit.box(batch,street+Vector3(0,3.88,face*.76),Vector3(size.x*.43,.12,.065),bulb)


static func tower(kit,batch,p:Vector3,size:Vector3,side:int,face:int,style:int,stone:Color) -> void:
	var front := p+Vector3(0,0,face*size.z*.5)
	var belt := size.y*.42
	if style<2:
		for i in range(-2,3):
			var fin := front+Vector3(i*size.x*.137,size.y*.5,face*.05)
			kit.box(batch,fin,Vector3(.29,size.y+.36,.46),stone if style==0 else BONE)
	else:
		for i in 4:
			var deck := p+Vector3(side*(size.x*.5-.67),belt+i*3.5,face*size.z*.25)
			kit.box(batch,deck,Vector3(3.6,.32,size.z*.45),IRON)
			kit.box(batch,deck+Vector3(side*1.7,.52,0),Vector3(.14,.98,size.z*.45),RUST)
	kit.box(batch,front+Vector3(0,3.77,face*.88),Vector3(size.x*.65,.61,2.52),stone)
	kit.box(batch,front+Vector3(0,1.51,face*.12),Vector3(size.x*.53,3.71,.29),DARK)
	if size.y>=104.:
		return
	var pole := p+Vector3(-size.x*.28,size.y,size.z*.26)
	var mast := 3.42+style*2.38
	kit.box(batch,pole+Vector3.UP*mast*.5,Vector3(.26,mast,.26),RUST)
	kit.box(batch,pole+Vector3.UP*mast*.83,Vector3(2.36,.14,.26),IRON)
	kit.box(batch,pole+Vector3.UP*mast,Vector3(.29,.34,.29),BULB)
