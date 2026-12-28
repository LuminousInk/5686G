extends "res://world/towns/fittings.gd"

# Two retired livestock cars occupy the rail spur across from Navarro.
# The open side faces the avenue. Wheelsets, beams, slats and handbrakes
# share the existing steel and cedar batches.
const OXIDE := "853820"
const TEAL := "32605d"
const COPPER_COLOR := "96502e"
const OIL := "262524"
const GOLDEN := "c0924d"
const CEDAR := ["5f3926","945134","82432d","643f27","6e422c"]
var yard


func fill(site) -> void:
	yard = site
	start(site.art,Vector3.ONE)
	rng.seed = 40832
	track()
	car(-20.08,OXIDE,87)
	car(-34.37,TEAL,64)
	wires()
	services()
	yard = null
	k = null


func track() -> void:
	for side: float in [-1.,1.]:
		var x := 16.74+side*.815
		for i in 8:
			var z := -12.22-i*4.1
			var p: Vector3 = yard.at(x,z)
			k.place("steel",p+Vector3.UP*.108,Vector3(.093,.157,4.076),IRON)
			k.place("steel",p+Vector3.UP*.177,Vector3(.161,.041,4.073),STEEL)
	for n in 41:
		var p: Vector3 = yard.at(16.72,-10.63-n*.81)
		k.place("timber",p,Vector3(3.151,.15,.302),CEDAR[n%5],Basis(Vector3.UP,.02*sin(n)))
		for side: float in [-1.,1.]:
			k.place("steel",p+Vector3(.81*side,.064,0),Vector3(.295,.067,.224),OXIDE)
			if n%4==0:
				yard.dust.gather(yard,16.74+side*1.64,p.z,1.41,19)
	yard.shape(Vector3(16.74,2.2,-20.08),Vector3(3.3,3.79,13.57))
	yard.shape(Vector3(16.74,2.2,-34.37),Vector3(3.3,3.79,13.57))


func car(z: float,paint: String,serial: int) -> void:
	var x := 16.74
	for end: int in [-1,1]:
		var truck := z+end*4.36
		for axle: float in [-.79,.79]:
			var p := Vector3(x,.608,truck+axle)
			beam(p-Vector3.RIGHT*1.33,p+Vector3.RIGHT*1.33,.179,OIL,"patinated")
			for side: int in [-1,1]:
				var w := p+Vector3(.818*side,0,0)
				for i in 3:
					var dia := .891-.236*i
					k.place("patinated",w+Vector3(.091*i*side,0,0),Vector3(dia,.166,dia),
						STEEL if i==1 else OIL,Basis(Vector3.BACK,PI*.5))
		for side: int in [-1,1]:
			var b := Vector3(x+1.173*side,.64,truck)
			k.place("steel",b,Vector3(.183,.302,2.31),OIL)
			for j in 5:
				k.place("patinated",b+Vector3(0,.084*j,.0),Vector3(.423,.065,.423),IRON)
		box(x,.98,z+end*6.96,.44,.233,.79,OIL,"steel")
		var rear := z+end*6.764
		box(x,2.92,rear,3.254,3.37,.112,paint,"flaking")
		for sx: float in [-1.57,1.57]:
			beam(Vector3(x+sx,1.19,rear),Vector3(x-sx,4.47,rear),.091,IRON)
			for kx: float in [-.39,.39]:
				beam(Vector3(x+sx*.41+kx,1.33,rear+.11),Vector3(x+sx*.41+kx,4.71,rear+.11),.067,OIL)
			for m in 10:
				box(x+sx*.41,1.53+.288*m,rear+.13,.84,.068,.079,STEEL,"steel")
	box(x,1.135,z,3.34,.32,13.62,IRON,"steel")
	box(x,4.61,z,3.46,.22,13.93,paint,"steel")
	for seam in 19:
		box(x,4.74,z-6.681+seam*.745,3.51,.087,.061,COPPER_COLOR,"steel")
	for side: int in [-1,1]:
		var px := x+1.627*side
		for i in 9:
			var pz := z-6.72+1.68*i
			var a := Vector3(px,1.09,pz)
			if i==4 and side<0:
				continue
			beam(a,a+Vector3.UP*3.54,.132,paint)
			if i==8 or side<0 and i in [3,5]:
				continue
			beam(a,a+Vector3(0,3.47,1.67),.099,IRON)
			for j in 11:
				if rng.randf()<.064 or (i+j+serial)%19==3:
					continue
				box(px+.093*side,1.37+j*.294,pz+.841,.123,.227,1.685,
					paint if j%5==2 else CEDAR[(j+i)%5],"timber",Basis(Vector3.RIGHT,rng.randf_range(-.031,.031)))
			for j in 7:
				k.place("round",a+Vector3(side*.183,.28+.491*j,0),Vector3.ONE*.084,STEEL)
		for y in [1.38,4.29]:
			box(px,y,z,.28,.25,13.57,paint,"steel")
	for i in 4:
		var origin := Vector3(14.836,2.94,z+2.63+i*.607)
		var b := Basis(Vector3.RIGHT,rng.randf_range(-.261,.194))
		k.place("flaking",origin,Vector3(.089,2.39+.16*i,.623),TEAL if i==2 else OXIDE,b)
		for j in 4:
			var q := origin+Vector3(-.067,.0,(j-1.466)*.137)
			k.place("steel",q,Vector3(.074,2.4,.037),IRON,b)
	beam(Vector3(14.72,1.65,z+4.81),Vector3(14.72,3.776,z+2.1),.16,IRON)
	beam(Vector3(14.67,1.84,z+2.47),Vector3(14.68,2.311,z+5.77),.21,CEDAR[1],"timber")
	yard.plank_sign(Vector3(14.83,2.96,z-4.62),"FW   "+str(serial),2.23,OIL,-PI*.5,.76)
	hatch(z,paint,serial)


func hatch(z: float,paint: String,serial: int) -> void:
	for edge: int in [-1,1]:
		var p := Vector3(14.83,1.24,z+edge*2.02)
		beam(p,p+Vector3.UP*3.39,.18,STEEL)
		beam(p+Vector3.UP*1.37,p+Vector3(-2.33,2.58,0),.071,IRON)
	for j in 14:
		if j==10 and serial==64:
			continue
		var p := Vector3(13.84,4.067,z-1.982+j*.308)
		k.place("steel",p,Vector3(2.74,.076,.313),paint if j%3!=0 else GOLDEN,Basis(Vector3.BACK,.15))
		box(12.53,3.78,p.z,.071,.28,.301,paint if j%3!=0 else GOLDEN,"flaking")
	yard.plank_sign(Vector3(12.31,3.58,z),"LOCKERS" if serial==87 else "COLD   BEER",3.91,OIL,-PI*.5,.72)
	yard.lamp(Vector3(14.07,3.59,z))
	box(14.83,1.29,z,1.39,.124,3.92,CEDAR[1],"timber")
	yard.shape(Vector3(14.35,.655,z),Vector3(.551,1.37,3.97))
	for j in 2:
		var shelf := Vector3(16.74,1.89+j*.756,z)
		k.place("timber",shelf,Vector3(.87,.083,4.12),CEDAR[2])
		for n in 12:
			var p := shelf+Vector3(-.11,.046,-1.785+n*.325)
			bottle(p,paint)
	for i in 5:
		bottle(Vector3(14.423,1.353,z+.767+.17*i),paint)
	yard.piece("cans",yard.at(12.12,z+2.93),1.13,.45)
	yard.piece("barrels",yard.at(13.56,z-3.76),1.82,.114,true)
	yard.rubble(12.28,z-5.215,1.26,6)
	light(Vector3(14.88,2.58,z),"ffbb69",4.95,2.11)


func bottle(p: Vector3,tint: String) -> void:
	var height := rng.randf_range(.196,.34)
	k.place("patinated",p+Vector3.UP*.5*height,Vector3(.127,height,.127),tint)
	k.place("patinated",p+Vector3.UP*height,Vector3(.077,.157,.077),GOLDEN)
	k.place("drum",p+Vector3.UP*.44*height,Vector3(.134,.082,.134),BONE)


func light(p: Vector3,tint: String,reach: float,strength: float) -> void:
	var pool := OmniLight3D.new()
	pool.position = p
	pool.light_color = Color(tint)
	pool.light_energy = strength
	pool.omni_range = reach
	pool.omni_attenuation = 1.13
	pool.distance_fade_enabled = true
	pool.distance_fade_begin = 47.
	pool.distance_fade_length = 18.
	yard.body.add_child(pool)


func wires() -> void:
	var last := Vector3.ZERO
	for i in 3:
		var at: Vector3 = yard.at(12.04+i*.19,-12.026-i*15.11)
		var head := at+Vector3(.09*i,6.67+i*.476,.093*i)
		beam(at-Vector3.UP*.22,head,.199,CEDAR[1],"timber")
		beam(head-Vector3.RIGHT,head+Vector3.RIGHT,.202,IRON)
		for n: float in [-.745,0.,.745]:
			var pin := head+Vector3(n,.196,0)
			k.place("patinated",pin,Vector3(.14,.33,.14),TEAL)
			if i>0:
				wire(pin,last+Vector3(n,.196,0),1.46+.34*n,.059,n==0.)
		last = head
	wire(last,Vector3(9.29,5.18,-36.44),1.27,.05)
	beam(Vector3(9.29,.01,-36.44),Vector3(9.29,5.27,-36.44),.16,IRON)
	yard.plank_sign(Vector3(9.23,4.36,-36.44),"TRACK   2",3.46,OIL,-1.15,.85)
	for j in 4:
		var p: Vector3 = yard.at(11.32+j*.47,-29.13)
		box(p.x,p.y+.261,p.z,.45,.531,1.22,TEAL if j%2 else IRON,"steel")
		k.place("steel",p+Vector3.UP*.519,Vector3(.311,.045,1.153),GOLDEN)
	yard.piece("pallets",yard.at(13.51,-30.2),1.8,.67)
	yard.piece("junction",yard.at(12.96,-13.86),1.68,.24,false,true)
	yard.stack(14.31,-13.086,.131,3)


func services() -> void:
	for p: Vector3 in [Vector3(-12.,3.41,4.824),Vector3(11.7,3.23,5.9),Vector3(-11.,3.26,-31.45)]:
		var copper := p.x>0.
		var red := p.z<0.
		var tone := "ff994f" if red else ("ffbd76" if copper else "91ffe2")
		k.place("lamp",p+Vector3.UP*.56,Vector3(.18,.194,2.46),tone)
		for dz: float in [-1.04,1.04]:
			beam(p+Vector3(.0,.481,dz),p+Vector3(0,3.24,dz),.047,OIL)
		light(p,tone,8.83,5.24)
		if not copper:
			light(p+Vector3(3.85,-.96,-1.73),"f9b06b",6.8,2.12)
	yard.hire("porter-lon_star-2","Cal Sisk",13.36,-20.18,-1.43,
		"Locker 87. Bring the key when you sell me a box.","wire","parts")
	yard.hire("porter-houston-1","Jo Campos",13.4,-34.01,-1.4,
		"Beer runs out by noon. You're welcome to what's left in the pan.","lunch","food")
	yard.rail(Vector2(9.78,-41.57),Vector2(14.42,-41.57),false,1.23)
	yard.piece("oil_drums",yard.at(10.56,-40.14),1.66,-.22)
	yard.piece("pallets",yard.at(8.81,-18.453),1.76,.34)
	yard.dust.park(yard,7.6,-34.41,-.123,.957,.421,22.32)
	yard.vehicle(45,8.58,-23.31,-1.09)
	yard.vehicle(47,8.12,-25.62,-1.14)
