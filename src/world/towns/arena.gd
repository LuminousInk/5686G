extends "res://world/towns/fittings.gd"

# The surviving concrete cores are the original sector collision volumes.
# Roof ribs and the last press boxes lean inwards over the rig floor.
const TYPES := ["robco_dome","foundry_bay","foundry_smelter","foundry_sign"]
const SOOT := "373433"
const RUBY := "922817"
const BLAST := "f85a19"
const COPPER := "985435"
const LIME := "c7ae89"


func build(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	match kind:
		"robco_dome": pier()
		"foundry_bay": service()
		"foundry_smelter": furnace()
		"foundry_sign": marquee()


func pier() -> void:
	var h := s.y
	var n := str(number+1).pad_zeros(2)
	var paint := RUBY if number%3!=1 else IRON
	box(0,h*.5-1.41,0,16.95,h+2.64,8.96,SOOT)
	box(0,1.71,0,17.19,7.79,9.16,"765648","brick")
	for side: int in [-1,1]:
		var z := side*4.67
		for x: float in [-7.95,7.95]:
			box(x,h*.46-1.,z,.94,h*.97+3.4,1.31,SAND)
			box(x,h*.54,side*5.38,.46,h*.8,.38,paint,"steel")
			for y in [4.74,8.14,h-2.94]:
				box(x,y,side*5.56,1.03,.34,.26,LIME,"steel")
		for i in range(7,int(h)-2,5):
			box(0,i,z,17.4,.73,1.18,LIME)
			box(0,i+.51,z,16.98,.29,1.24,paint,"steel")
			for j in 5:
				var x := (j-2)*2.99
				if i+5>h and rng.randf()<.38:
					continue
				box(x,i+2.61,z,2.83,3.24,.39,GLASS if rng.randf()>.27 else BLACK)
				box(x+1.42,i+2.58,z+.24*side,.19,3.93,.44,STEEL,"steel")
				if rng.randf()>.35:
					box(x,i+2.99,side*4.982,2.91,.14,.21,IRON,"steel")
					box(x,i+2.42,side*4.97,.13,3.54,.14,STEEL,"steel")
				elif i+5<h:
					box(x,i+1.49,side*5.05,2.84,1.11,.16,COPPER,"steel",Basis(Vector3.BACK,.19))
	shutter(Vector3(-1.54,.11,4.55),7.4,4.91,paint,.22 if number%4 else 1.66)
	box(4.88,3.25,4.74,3.65,4.93,.29,IRON,"steel")
	label(Vector3(4.88,3.6,4.93),2.4,n)
	label(Vector3(4.88,1.69,4.93),.48,"CONCOURSE",GOLD)
	box(0,5.8,5.27,15.52,.37,2.51,paint,"steel")
	for x in [-6.,-3.,0.,3.,6.]:
		beam(Vector3(x,6.89,4.9),Vector3(x,5.66,6.52),.09,STEEL)
		box(x,5.51,6.1,.6,.14,.28,LAMP,"lamp")
	# Concrete rake and ripped seats stay within the old wall at ground level.
	for i in 5:
		var z := -4.8-(4-i)*.78
		box(0,6.24+i*.67,z,16.21,.49,.91,LIME)
		for j in 13:
			if rng.randf()<.37:
				continue
			var x := (j-6)*1.22
			box(x,6.55+i*.67,z,.91,.19,.61,paint,"steel")
			box(x,6.88+i*.67,z+.32,.88,.7,.11,paint,"steel",Basis(Vector3.RIGHT,.18))
	for x in [-7.67,-3.6,3.6,7.67]:
		beam(Vector3(x,2.72,-4.),Vector3(x,6.29,-8.14),.46,IRON)
		beam(Vector3(x,6.22,-8.14),Vector3(x,9.1,-4.65),.34,IRON)
	box(0,h-.45,0,17.61,.94,10.,LIME)
	for j in 9:
		var x := -7.6+j*1.9
		var top := h+rng.randf_range(.13,1.42)
		if j%2:
			box(x,h-.64,0,1.93,1.33,10.41,SAND,"stone",Basis(Vector3.RIGHT,rng.randf_range(-.18,.18)))
		beam(Vector3(x,h-.6,4.6),Vector3(x+.22,top,4.37),.084,IRON)
	flanks(h,paint)
	rib(h,paint)
	if number%3==0:
		floodlights(h)
	elif number%3==2:
		wire(Vector3(-7.,h+.13,5.3),Vector3(7.,h-3.1,5.3),5.1,.099)


func rib(h: float,paint: String) -> void:
	# A segmented, buckled bowstring truss. Adjacent fragments terminate
	# at different depths so the silhouette reads from both approaches.
	var count := rng.randi_range(2,6)
	var drop := -.59 if number in [1,4,10] else .0
	var twist := rng.randf_range(-.11,.11)
	var a := Vector3(-3.37,h-.75,4.)
	var b := a+Vector3.RIGHT*6.74
	for j in count:
		var pitch := .74-.115*j+drop
		var reach := Vector3(twist, sin(pitch),-cos(pitch))*6.25
		var c := a+reach+Vector3.RIGHT*.27
		var d := b+reach-Vector3.RIGHT*.27
		gantry(a,c,1.94,3,.29,paint)
		gantry(b,d,1.94,3,.29,paint)
		beam(a,b,.27,IRON)
		beam(c,d,.39,IRON)
		beam(a,d,.19,STEEL)
		beam(b,c,.19,IRON)
		if j<count-1 and rng.randf()<.68:
			k.place("steel",(a+b+c+d)*.25+Vector3.UP*2.,
				Vector3(b.x-a.x+1.2,.17,6.31),COPPER if j%2 else IRON,Basis(Vector3.RIGHT,pitch))
		a = c
		b = d
	if number%2:
		var anchor := Vector3(7.94,h,4.)
		wire(anchor,b,3.3,.091)
		beam(b,b+Vector3.DOWN*(.41*count+2.),.077,BLACK)
		beam(b+Vector3.UP*1.81,b+Vector3(2.,1.56,-2.33),.17,paint)


func floodlights(h: float) -> void:
	var tilt := Basis(Vector3.RIGHT,-.34)
	for x in [3.47,7.1]:
		beam(Vector3(x,h-1.,0),Vector3(x,h+5.42,-1.),.27,IRON)
		beam(Vector3(x,h-1.,3.),Vector3(x,h+4.42,-1.),.16,STEEL)
	var p := Vector3(5.26,h+4.56,-1.5)
	k.place("steel",p,Vector3(7.2,2.51,.54),SOOT,tilt)
	for j in 8:
		for i in 3:
			var q := p+tilt*Vector3((j-3.5)*.88,(i-1)*.78,-.32)
			k.place("round",q,Vector3(.66,.66,.35),STEEL)
			k.place("beacon" if rng.randf()<.36 else "round",q-tilt.z*.11,Vector3(.58,.58,.36),LAMP)


func service() -> void:
	var side := 1 if number==14 else -1
	box(0,3.7,0,14.93,10.37,29.99,"76412c","brick")
	box(0,9.11,0,15.44,.67,30.4,SOOT,"steel")
	for z in [-14.,-7.,0.,7.,14.]:
		box(0,4.52,z,15.63,9.32,.51,IRON,"steel")
		for y in [1.,4.21,7.14]:
			box(side*7.77,y,z,.32,.52,.81,COPPER,"steel")
	for direction: int in [-1,1]:
		for i in 4:
			var z := (i-1.5)*7.
			box(direction*7.48,5.99,z,.38,3.83,6.28,BLACK)
			for j in 6:
				box(direction*7.72,6.12,z+(j-2.5)*.99,.18,3.71,.12,STEEL,"steel")
			for j in 4:
				box(direction*7.72,4.51+j*.94,z,.2,.112,6.21,RUST,"steel")
			if i%2:
				cooler(Vector3(direction*4.7,9.42,z),1.39)
		beam(Vector3(direction*7.92,3.82,-14.),Vector3(direction*7.92,3.82,14.),.39,RUBY,"patinated")
	gantry(Vector3(0,9.5,-15.),Vector3(0,9.5,15.),2.4,12,.24,RUST)
	box(0,10.66,0,4.42,2.37,30.,GLASS)
	box(0,11.83,0,5.15,.41,30.76,IRON,"steel")
	for j in 15:
		box(0,10.71,(j-7)*2.,4.62,2.46,.16,STEEL,"steel")
	shutter(Vector3(0,.09,15.13),10.76,6.5,COPPER,2.22 if side==1 else .39)
	box(0,8.1,15.21,11.33,2.12,.54,SOOT,"steel")
	label(Vector3(0,8.11,15.57),1.41,"RIG BAY   /   "+("01" if side==1 else "02"))
	for x in [-6.64,6.64]:
		beam(Vector3(x,-.5,15.28),Vector3(x,9.55,15.28),.59,RUBY)
		for j in 9:
			box(x,.4+j*.54,15.68,.68,.28,.16,GOLD,"steel",Basis(Vector3.BACK,-side*.47))
		box(x,9.87,15.3,.43,.51,.43,BLAST,"beacon")


func furnace() -> void:
	var h := 24. if number==15 else 19.
	box(0,5.42,0,8.92,13.46,8.92,"64382c","brick")
	box(0,12.91,0,9.12,1.61,9.21,IRON,"steel")
	box(0,12.8,0,6.87,7.67,6.87,COPPER,"patinated")
	for y in [11.71,13.87,14.36,16.21]:
		box(0,y,0,7.26,.31,7.26,SOOT,"patinated")
	for side: int in [-1,1]:
		var x := side*2.01
		var length := h+side*1.7
		box(x,15.+length*.5,-.42,2.54,length,2.54,"733a25","patinated")
		for i in 6:
			box(x,15.21+length*i/6.,-.42,2.76,.32,2.76,IRON,"patinated")
		box(x,14.1+length,-.42,2.66,1.41,2.66,BLACK,"patinated")
		box(x,15.+length,-.42,2.75,.49,2.75,RUST,"patinated")
		box(x,15.26+length,-.42,2.12,.1,2.12,BLACK,"drum")
		var a := Vector3(side*4.9,1.,2.93)
		var b := a+Vector3.UP*14.72
		beam(a,b,.78,COPPER,"patinated")
		beam(b,b+Vector3(-side*3.,2.,-2.58),.77,COPPER,"patinated")
		for i in 8:
			k.place("patinated",a+Vector3.UP*(i*1.99),Vector3(1.,.28,1.),IRON)
		for z in [-4.16,4.16]:
			box(side*4.23,6.44,z,.83,14.51,.83,IRON,"steel")
	box(0,2.41,4.54,6.89,4.85,.34,BLACK)
	for j in 11:
		var x := (j-5)*.54
		var rise := 2.1+1.53*cos(x*.59)
		box(x,rise*.47,4.73,.46,rise,.15,BLAST,"lamp")
		box(x,rise*.21,4.86,.38,rise*.33,.14,LAMP,"beacon")
	for y in [1.84,3.03,4.12]:
		box(0,y,4.98,6.96,.17,.19,IRON,"steel")
	for y in [5.2,9.6,12.38]:
		box(0,y,0,10.64,.54,11.47,SOOT,"steel")
		guard(Vector3(-4.79,y+.24,5.47),Vector3(4.79,y+.24,5.47),6,GOLD)
	ladder(4.82,5.91,.36,13.04)
	box(0,7.64,4.76,6.9,2.22,.48,RUBY,"steel")
	label(Vector3(0,7.57,5.04),1.11,"IRONHIDE")


func marquee() -> void:
	box(0,2.26,0,17.2,4.68,1.02,SOOT,"steel")
	box(0,2.81,.48,16.42,2.83,.21,RUBY)
	for side: int in [-1,1]:
		box(7.48*side,-.04,0,.46,10.87,.58,IRON,"steel")
		for j in 8:
			box(8.39*side,.26+j*.57,.56,.2,.2,.18,LAMP,"beacon")
	for y in [.13,4.48]:
		box(0,y,.5,17.53,.22,.18,LIME,"steel")
		for i in 28:
			if (i*7)%9<6:
				box(-8.1+.6*i,y,.63,.1,.1,.09,LAMP,"beacon")
	label(Vector3(0,2.84,.68),2.43,"RobCo DOME")
	label(Vector3(0,.82,.72),.77,"RIG ENTRANCE    /    SOUTH",GOLD)
	gantry(Vector3(-8.,4.6,.1),Vector3(8.,4.6,.1),1.35,8,.12,COPPER)
	wire(Vector3(-7.49,5.2,.76),Vector3(7.49,5.2,.76),.91,.054)


func flanks(h: float,paint: String) -> void:
	for side: int in [-1,1]:
		var x := 8.54*side
		for y in range(6,int(h)-1,5):
			box(x,y,0,.71,.72,9.14,LIME)
			box(x+side*.19,y-.41,.0,.26,.21,9.,paint,"steel")
			if (number+side)%3!=1:
				box(x,y+2.51,-1.29,.48,3.27,5.31,BLACK)
				for i in 8:
					box(x+side*.33,y+1.17+i*.38,-1.29,.27,.19,5.24,IRON,"steel")
				if y==6:
					beam(Vector3(x,2.1,3.),Vector3(x,h-.26,3.),.31,COPPER,"patinated")
			else:
				var a := Vector3(x,y+.23,-3.68)
				var b := Vector3(x,y+4.94,3.74)
				beam(a,b,.29,IRON)
				beam(a+Vector3.UP*4.7,b-Vector3.UP*4.7,.29,IRON)
		if number in [0,4,7,11,13]:
			box(x+side*.61,h*.57,.04,.27,11.63,6.92,paint,"steel")
			for j in [-1,1]:
				box(x+side*.84,h*.57+j*5.43,0,.17,.21,6.93,GOLD,"steel")
			label(Vector3(x+side*.83,h*.57+3.23,0),1.41,"ROBCO",BONE,side*PI*.5)
			label(Vector3(x+side*.83,h*.57-.67,0),4.73,str(number+1).pad_zeros(2),BONE,side*PI*.5)
			label(Vector3(x+side*.83,h*.57-3.93,0),.92,"TICKETS",BONE,side*PI*.5)


func yard(site) -> void:
	k = site.kit
	var left: Vector3 = site.location(-33.,-55.)
	var right: Vector3 = site.location(3.,-55.)
	var mid := left.lerp(right,.5)
	# The old scoreboard is a crane rail. The original cipher remains
	# reachable via the wide passage underneath the suspended machinery.
	for z in [-2.8,2.8]:
		var offset := Vector3(0,14.91,z)
		gantry(left+offset,right+offset,2.14,15,.31,COPPER)
		wire(left+offset,right+offset,2.42,.093)
		for i in range(1,7):
			var p := left.lerp(right,i/7.)+offset
			beam(p,p+Vector3.FORWARD*2.*z,.27,IRON)
	var sign := mid+Vector3(0,17.16,3.54)
	k.place("steel",sign,Vector3(17.6,6.73,.86),COPPER)
	k.place("stone",sign+Vector3.BACK*.47,Vector3(16.88,6.14,.24),BLACK)
	for h in [-2.87,2.87]:
		k.place("steel",sign+Vector3(0,h,.67),Vector3(16.51,.25,.11),GOLD)
	for side: int in [-1,1]:
		var p := sign+Vector3(side*5.71,1.75,.72)
		label(p,.97,"HOME" if side<0 else "VISITOR",LIME)
		label(p+Vector3.DOWN*2.47,2.33,"07" if side<0 else "21",LAMP)
		beam(p+Vector3(-1.4*side,1.22,-1.),p+Vector3(-1.4*side,4.3,-1.),.11,STEEL)
		wire(p+Vector3(-1.4*side,4.2,-1.),(left if side<0 else right)+Vector3.UP*27.,2.,.085)
	label(sign+Vector3(0,1.25,.72),1.62,"0:00",GOLD)
	label(sign+Vector3(0,-1.52,.72),.92,"QUARTER  4",BONE)
	var winch := mid+Vector3(8.67,14.72,.14)
	k.place("steel",winch,Vector3(2.91,2.39,6.31),GOLD)
	for shift in [-.63,.63]:
		var a := winch+Vector3(shift,0,1.1)
		beam(a,a+Vector3.DOWN*6.33,.09,BLACK)
	k.place("patinated",winch+Vector3(0,-6.36,1.1),Vector3(.92,1.88,.92),RUST,Basis(Vector3.BACK,PI*.5))
	for side: int in [-1,1]:
		var p := left if side<0 else right
		var fire := OmniLight3D.new()
		fire.omni_range = 9.7
		fire.light_energy = 3.62
		fire.light_color = Color(BLAST)
		fire.position = p+Vector3(0,2.16,5.96)
		site.root.add_child(fire)
		var effects := preload("res://world/worksites.gd").new()
		effects.layout = site
		effects.plume(p+Vector3(2.01,38. if side<0 else 33.,-.42),43.,false)
		# Scrap rails terminate at the pour lip. No pieces on the rig paths.
		for j in [-1,1]:
			var a := p+Vector3(1.27*j,.046,4.98)
			var b: Vector3 = site.location(-15.+18.*side+1.27*j,-41.)+Vector3.UP*.062
			beam(a,b,.14,STEEL)
			for i in 11:
				k.place("timber",a.lerp(b,i/11.)+Vector3(-j*.79,-.08,0),Vector3(1.87,.13,.32),SOOT)
		for i in 3:
			var q := p+Vector3(side*5.42,.61,4.6-i*1.8)
			k.place("patinated",q,Vector3(1.45,1.46,1.45),IRON if i else COPPER)
			k.place("drum",q+Vector3.UP*.76,Vector3(1.28,.19,1.28),SOOT)
