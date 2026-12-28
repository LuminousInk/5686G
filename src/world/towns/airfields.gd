extends "res://world/towns/fittings.gd"

const TYPES := ["crater_rim","hangar_ruin","military_hangar","blast_bunker","t51_pool","rad_sign"]
const OLIVE := "706e52"


func build(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	match kind:
		"crater_rim": impact()
		"hangar_ruin","military_hangar": vaulted(kind=="hangar_ruin")
		"blast_bunker": outer_door()
		"t51_pool": station()
		"rad_sign": warning()


func impact() -> void:
	# The rim faces north, across the impact bowl. Slipped runway panels,
	# cornices of ash and displaced soil expose the former taxiway.
	var h := s.y
	for i in 7:
		var x := -13.6+4.6*i
		var z := 1.34*sin(x*.41+number)
		var rise := h*rng.randf_range(.66,1.05)
		box(x,-2.,z,4.56,rise+1.74,9.69,"967966","outcrop"+str((i+number)%4))
		box(x,rise*.38,z-6.,4.51,.68,8.27,"a59380","stone",Basis.from_euler(Vector3(-.44+rng.randf_range(-.2,.2),.04*i,.3*sin(i))))
		for j in 5:
			var a := rng.randf_range(.39,2.4)
			box(x+rng.randf_range(-1.76,2.17),-1.14,z-rng.randf_range(8.,12.),a,a*rng.randf_range(.46,1.7),a*1.31,"998371","scree"+str(j%4))
		if i%3==0:
			for j in 4:
				var p := Vector3(x+j*.42,rise*.38,z-6.7)
				beam(p,p+Vector3(.3,rng.randf_range(.7,2.57),-3.2),.079,IRON)
	for j in 3:
		var mast := Vector3(-9+j*8.,h*.61,4.7)
		var q := mast+Vector3(rng.randf_range(-2.,3.),rng.randf_range(2.4,7.),-.93)
		beam(mast-Vector3.UP*5.,q,.24,STEEL,"patinated")
		beam(q-Vector3.RIGHT,q+Vector3.RIGHT,.18,STEEL)
		for i in [-.79,.0,.79]:
			k.place("beacon" if j==1 else "round",q+Vector3(i,.19,0),Vector3(.19,.28,.19),RED)
	match number:
		0: lattice()
		1: wreck(Vector3(-1,6.5,-5.82),Basis.from_euler(Vector3(.23,-.69,.49)))
		2:
			for i in 5:
				var p := Vector3(-9.+3.4*i,2.,-.4)
				var q := p+Vector3(4.2+i*.33,12.-1.62*i,-1.3)
				beam(p,q,1.11,BONE,"steel",3.44)
				beam(q,q-Vector3.RIGHT*2.36,.51,IRON)
			gantry(Vector3(-5.2,13.,-1.7),Vector3(12.,6.1,-1.6),.94,9,.17,IRON)
		3:
			var p := Vector3(-.3,11.,.2)
			for v: int in [-1,1]:
				beam(p+Vector3(v*6,-8.,0.),p+Vector3(v*6,1.8,0.),.36,STEEL)
			k.place("steel",p,Vector3(17.,4.26,.69),OLIVE)
			label(p+Vector3(0,0,-.42),2.31,"CARSWELL",BONE,PI)
			label(p+Vector3(0,0,.42),2.31,"CARSWELL",BONE)


func lattice() -> void:
	var a := Vector3(1.6,-3.11,.32)
	var b := Vector3(2.68,23.65,-.79)
	for i in 4:
		var angle := TAU*i/4.+.51
		var offset := Vector3(cos(angle),0,sin(angle))
		var next := Vector3(-offset.z,0.,offset.x)
		beam(a+offset*3.,b+offset*1.43,.34,STEEL)
		for j in 6:
			var t := j/6.
			var u := (j+1)/6.
			var lo := a.lerp(b,t)+offset*(3.-t*1.57)
			var hi := a.lerp(b,u)+next*(3.-u*1.57)
			beam(lo,hi,.14,IRON)
			beam(lo,a.lerp(b,t)+next*(3.-t*1.57),.16,RED)
	k.place("steel",b,Vector3(5.21,.43,5.33),IRON)
	k.place("drum",b+Vector3.UP*1.92,Vector3(1.,3.85,1.),BONE)
	var mid := b+Vector3.UP*4.
	for j in 13:
		var x := float(j-6)
		var post := mid+Vector3(x*.78,0.,-x*x*.031)
		beam(post-Vector3.UP*1.56,post+Vector3.UP*1.48,.16,STEEL)
		for t in [-1.5,-.72,.02,.71,1.43]:
			k.place("steel",post+Vector3.UP*t,Vector3(.85,.15,.21),RED if j%3 else BONE)
	k.place("beacon",mid+Vector3.UP*1.72,Vector3(.21,.39,.21),RED)


func wreck(at: Vector3,frame: Basis) -> void:
	# A sheared cargo fuselage and a single exposed spar.
	for j in 7:
		var p := at+frame*Vector3(j*2.45-6.,0,0)
		k.place("patinated",p,Vector3(4.34,2.43,4.34),BONE if j!=5 else RUST,frame*Basis(Vector3.BACK,PI*.5))
		k.place("steel",p+frame*Vector3(0,-.2,-2.16),Vector3(2.44,.3,.12),RED,frame)
		for x in [-.7,.0,.7]:
			k.place("round",p+frame*Vector3(x,.49,-2.067),Vector3(.4,.59,.32),BLACK,frame)
	for j in 3:
		k.place("steel",at+frame*Vector3(8.4+j*.87,2.75+j*1.61,0.),Vector3(4.8-j*.71,1.81,.36),RED if j==1 else BONE,frame)
	k.place("steel",at+frame*Vector3(7.34,.34,.0),Vector3(2.46,.27,11.5),STEEL,frame)
	for j in 6:
		var q := at+frame*Vector3(-1.+j*.43,-.7,-1.88)
		beam(q,q+frame*Vector3(3.,.25,-rng.randf_range(3.,8.)),.23,IRON)


func vaulted(ruin: bool) -> void:
	var span := s.x*.5
	var depth := s.z*.5
	var h := s.y
	var coat := RUST if ruin else (OLIVE if number==0 else "797461")
	box(0,h*.5-2.,0,s.x,h+4.,s.z,coat,"brick")
	var rise := 5.85 if ruin else 5.2
	for j in 16:
		var t := -1.+j*.125
		var v := t+.125
		var a := Vector3(t*span,h+rise*(1.-t*t),0.)
		var b := Vector3(v*span,h+rise*(1.-v*v),0.)
		var angle := atan2(b.y-a.y,b.x-a.x)
		var length := a.distance_to(b)
		for side: int in [-1,1]:
			var offset := Vector3.BACK*side*(depth+.2)
			beam(a+offset,b+offset,.32,BONE)
			beam(a+offset,Vector3(a.x,h-.4,offset.z),.17,IRON)
			beam(a+offset,Vector3(b.x,h-.4,offset.z),.084,STEEL)
		for bay in 5:
			var z := -depth+(bay+.5)*s.z/5.
			var p := a.lerp(b,.5)+Vector3.BACK*z
			if not ruin or j<3 or j>12 or (j*7+bay*11)%6<2:
				var tilt := angle if not ruin else angle+.09*sin(j*3.+bay)
				k.place("steel",p,Vector3(length+.08,.2,s.z/5.+.065),coat if j%6 else STEEL,Basis(Vector3.BACK,tilt))
			beam(a+Vector3.BACK*(z-s.z*.1),b+Vector3.BACK*(z-s.z*.1),.211,STEEL)
		if j%3==1:
			beam(a-Vector3.BACK*depth,a+Vector3.BACK*depth,.15,IRON)
	for side: int in [-1,1]:
		for j in 8:
			var z := (j-3.5)*s.z/8.
			box(side*span,h*.5-.21,z-.5*s.z/8.,.58,h+1.67,.47,BONE)
			box(side*(span+.04),h-1.67,z,.13,2.4,2.95,GLASS)
			for i in 4:
				box(side*(span+.13),h-1.67,z-1.25+i*.84,.12,2.38,.086,STEEL,"steel")
		box(0,h-.1,side*(depth+.41),s.x+.71,.61,.41,BONE)
		shutter(Vector3(side*6.43,.06,depth+.05),12.2,h*.83,coat,1.84 if ruin and side==1 else .16)
		for z in [-depth-.42,depth+.48]:
			box(side*14.65,h*.5,z,2.62,h+2.24,.64,RUST if ruin else OLIVE)
		label(Vector3(side*14.65,h*.69,depth+.87),1.57,"07" if ruin else ("11" if number==0 else "12"))
	box(0,h+1.6,depth+.61,19.93,2.73,.66,IRON,"steel")
	label(Vector3(0,h+1.66,depth+1.),1.58,"CARSWELL" if ruin else ("CONNALLY" if number==0 else "AIR CAV"))
	ladder(-13.,depth+1.3,.83,h+1.8)
	if ruin:
		wire(Vector3(-14,h+2.,depth+1.),Vector3(8.,h+.4,depth+1.41),4.41,.067)
		for j in 5:
			var x := 4.4+j*1.4
			beam(Vector3(x,-.4,depth+4.2),Vector3(x-.6,5.5,depth+.32),.32,STEEL,"steel",1.22)
	else:
		for j in 4:
			cooler(Vector3(0,h+rise-.04,-9.+6.*j),1.12)


func outer_door() -> void:
	# Replaced automatically by the door's furnished PackedScene up close.
	box(0,3.1,0,20.91,10.46,13.82,"767465")
	for j in range(-4,5):
		box(2.31*j,3.08,6.99,.1,10.29,.21,IRON,"steel")
	box(0,8.3,0,21.13,.26,14.14,IRON,"steel")
	box(0,4.86,7.,4.,3.42,.22,BLACK)
	box(0,7.24,7.2,5.6,1.28,.22,"81372a","steel")
	label(Vector3(0,7.27,7.39),.58,"FIELD DEPOT" if number==1 else "MOTOR POOL")
	for side: int in [-1,1]:
		label(Vector3(side*5.24,5.91,7.2),1.73,"02" if number==1 else "04")
		box(side*6.23,2.79,7.14,8.34,.18,.13,BONE)


func station() -> void:
	box(0,.14,0.,2.06,.28,2.,IRON,"steel")
	for side: int in [-1,1]:
		box(side*.84,1.27,-.64,.29,2.59,.38,OLIVE,"steel")
		box(side*.84,2.,0,.39,.32,1.29,GOLD,"steel")
	box(0,2.47,-.51,2.06,.46,.41,IRON)
	label(Vector3(0,2.51,-.27),.35,"T-51")
	for y in [.67,1.31,2.09]:
		box(0,y,-.64,1.54,.14,.13,IRON,"steel")


func warning() -> void:
	box(0,.34,0,.11,2.4,.11,IRON,"steel")
	box(0,1.37,0,1.42,1.03,.11,"d99b42")
	label(Vector3(0,1.36,.083),.21,"RADIATION\nKEEP OUT","312b23")
