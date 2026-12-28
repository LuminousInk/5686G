extends "res://world/towns/fittings.gd"

# Exchange Avenue. The Stockyards arch is the centre line, five metres
# west of the sector marker. Keep the three original counters accessible.
const GREEN := "458878"
const RED_OXIDE := "963920"
const NAVY := "344c5e"
const TAR := "392a21"
const INK := "212122"
const WORN := "b49669"
const BOARDS := ["905b37","6b3e28","865537","735236","604637"]
var yard


static func staff(site,_key: String) -> void:
	new().fill(site)


func fill(site) -> void:
	yard = site
	start(site.art,Vector3.ONE)
	rng.seed = 531807
	approach()
	gateway()
	gallery(-1)
	gallery(1)
	preload("res://world/population/traders.gd").new().fill(site)
	preload("res://world/population/gardens.gd").new().fill(site)
	preload("res://world/population/stock_car.gd").new().fill(site)
	paving()
	yard = null
	k = null


func approach() -> void:
	# The old livestock chutes are now two receiving pens and a truck lane.
	for side: int in [-1,1]:
		var x := side*9.1
		for j in 3:
			var t := 38.27+3.23*j
			var a := Vector2(x+side*.41*j,t)
			var b := a+Vector2(.41*side,3.23)
			yard.rail(a,b,false,1.43+.093*j)
			if j==1:
				var p: Vector3 = yard.at(a.x,a.y)
				yard.plank_sign(p+Vector3.UP*.92,"BIDS" if side<0 else "CASH",1.39,RED_OXIDE,side*.936,.54)
			for i in 3:
				box(x+side*(.12+j*.41),.56+i*.35,t+1.28,.094,.19,2.61,
					BOARDS[(i+j)%5],"timber",Basis(Vector3.UP,side*.128)*Basis(Vector3.RIGHT,.09*(i-1)))
		var top := Vector3(side*7.69,3.76,46.95)
		var post := Vector3(7.32*side,-.21,46.74)
		beam(post,top,.132,TAR,"timber")
		beam(top+Vector3(-.51,0,0),top+Vector3(.51,0,0),.109,TAR,"timber")
		yard.lamp(top+Vector3(-.37*side,-.124,0))
		wire(top,Vector3(side*10.86,6.94,35.63),1.83,.038)
		yard.rubble(13.83*side,50.,3.74,13)
		yard.dust.gather(yard,side*7.74,44.71,2.52,88)
		yard.stack(11.17*side,38.09,.22*side,4)
		yard.piece("oil_drums",yard.at(side*7.96,38.5),1.88,side*.721,true)
		yard.piece("barrels",yard.at(side*8.81,45.93),1.77,-.252,true)
		for j in 4:
			var y := .26+j*.435
			k.place("patinated",Vector3(7.22*side+.15*j,y,37.95),Vector3(1.14,.421,1.14),INK,Basis(Vector3.BACK,-.044*j))
			k.place("patinated",Vector3(7.22*side+.15*j,y+.216,37.95),Vector3(.716,.021,.716),IRON)
	yard.vehicle(44,-13.08,44.86,-2.43)
	yard.vehicle(45,6.84,43.17,.27)
	yard.vehicle(47,6.32,40.39,.04)
	yard.hire("shale-1","Arlo Peck",5.35,37.76,-.63,
		"Three families own this street. None of them own the arch.|Nobody draws under the horns.")
	yard.hire("porter-carbon-2","Dani Tovar",-6.84,43.68,.98,
		"She'll run on a patch. Just keep your speed down.","tire","case")
	yard.dust.park(yard,-1.84,51.,-.084,.851,.281,27.6)
	yard.dust.park(yard,2.17,43.8,.065,.84,.29,21.3)


func gateway() -> void:
	# Scales, shutters and the seized gate motors are fixed to the old
	# masonry. The central span is still high enough for a caravan truck.
	for side: int in [-1,1]:
		var x := 12.*side
		for y in [2.26,5.74,9.1]:
			k.place("patinated",Vector3(x,y,35.),Vector3(2.83,.334,2.83),TAR)
			for i in 11:
				var m := Basis(Vector3.UP,i*TAU/11.)
				k.place("round",Vector3(x,y,35.)+m.z*1.42,Vector3.ONE*.144,STEEL)
		for j in 7:
			var offset := x+(j-3)*.291
			var height := rng.randf_range(2.32,4.36)
			box(offset,1.01+height*.5,36.41,.331,height,.146,BOARDS[j%5],"timber",Basis(Vector3.BACK,.022*(j-3)))
			box(offset,1.01+height,36.58,.082,.126,.121,WORN,"steel")
		for y in [1.71,3.28]:
			box(x,y,36.59,2.4,.18,.124,IRON,"steel",Basis(Vector3.BACK,.14*side))
		yard.plank_sign(Vector3(x,4.21,36.81),"WEST" if side<0 else "EAST",2.32,INK,0.,.634)
		yard.plank_sign(Vector3(x,2.32,36.88),"02" if side<0 else "03",1.86,RED_OXIDE,0.,1.24)
		beam(Vector3(x,5.61,36.31),Vector3(x,14.47,36.31),.132,TAR)
		beam(Vector3(x,10.79,36.31),Vector3(x+3.46*side,14.07,36.31),.135,TAR)
		beam(Vector3(x-.92*side,14.13,36.31),Vector3(x+3.84*side,14.13,36.31),.186,IRON)
		for i in 8:
			var h := rng.randf_range(3.1,4.52)-.42*sin(i*.771)
			var px := x+side*(.71+i*.373)
			box(px,14.13-.5*h,36.34,.386,h,.073,RED_OXIDE if side==1 else GREEN,"flaking",Basis(Vector3.BACK,-.047))
			box(px-.055,13.842,36.43,.38,.161,.078,WORN,"timber")
			box(px-.083,11.821+.248*absf(i-3.5),36.425,.387,.523,.084,TAR)
		for z in [33.8,36.22]:
			beam(Vector3(x,6.74,z),Vector3(side*8.86,9.22,z),.213,TAR,"timber")
			beam(Vector3(x,9.07,z),Vector3(side*6.06,9.07,z),.155,IRON)
		wire(Vector3(side*15.38,14.11,36.32),Vector3(side*15.,10.63,20.),2.15,.079)
		wire(Vector3(x,7.18,36.21),Vector3(side*6.4,4.98,26.4),1.76,.069)
		for j in 6:
			var lip := Vector3(side*(9.27+.391*j),8.972,35.58)
			beam(lip,lip+Vector3(.17*side,-rng.randf_range(.61,2.28),.115),.091,IRON)
		beam(Vector3(side*6.91,9.21,35.29),Vector3(side*6.91,6.28,35.29),.117,TAR)
		for i in 12:
			var p := Vector3(side*6.91,8.879-i*.219,35.39)
			k.place("patinated",p,Vector3(.209,.118,.22),STEEL,Basis(Vector3.RIGHT,PI*.5 if i%2 else 0.))
	yard.plank_sign(Vector3(0,6.609,35.39),"HALF-LIFE  SYNDICATE",13.97,INK,0.,1.497)
	for y in [5.85,7.35]:
		for i in 6:
			if y>7. and i==1: continue
			box(-5.85+i*2.35,y,35.49,2.29,.066,.108,"e29a51","lamp")
	horns(Vector3(0,12.933,35.63),1.19)


func horns(p: Vector3,scale_by: float) -> void:
	# Sun-bleached cattle skull above the enamel, built from shaped
	# brow, muzzle, eye ridges and tapered segmented horns.
	var width := 1.68*scale_by
	k.place("round",p,Vector3(width,width*.813,width*.49),BONE)
	k.place("round",p-Vector3.UP*.485*width,Vector3(.59,1.19,.395)*width,WORN)
	for side: int in [-1,1]:
		var b := Basis(Vector3.BACK,side*.15)
		k.place("round",p+Vector3(.32*side,-.141,.205)*width,Vector3(.293,.331,.081)*width,TAR,b)
		k.place("round",p+Vector3(.367*side,.032,.19)*width,Vector3(.421,.161,.154)*width,BONE,b)
		k.place("round",p+Vector3(.08*side,-.798,.16)*width,Vector3(.087,.331,.098)*width,TAR,b)
		var last := p+Vector3(.321*side,.194,0)*width
		for j in range(1,13):
			var t := j/12.
			var q := Vector3(.32+t*1.62,.2+.26*sin(t*4.9)+.843*t*t*t,.331*t*t)
			var pt := p+Vector3(side*q.x,q.y,q.z)*width
			beam(last,pt,(.284-.254*t)*width,BONE if j<10 else TAR,"patinated")
			last = pt


func gallery(side: int) -> void:
	var x := 9.36*side
	var tint := GREEN if side<0 else NAVY
	var top: Vector3 = yard.shade(x,26.,6.81,5.56,4.62,tint)
	var text := "CATTLE  OFFICE" if side<0 else "WEIGH  HOUSE"
	yard.plank_sign(top+Vector3(0,-.67,2.85),text,6.34,"402a21",0.,.967)
	yard.desk(x,27.34,.0,"AUCTION" if side<0 else "TICKETS",71,true)
	yard.stack(x+side*2.18,24.58,.081,3)
	yard.stack(x+side*2.56,27.33,-.44,2)
	yard.piece("barrels",yard.at(x-side*2.76,28.94),1.34,.14)
	yard.piece("pallets",yard.at(x,22.54),2.14,-.04)
	yard.rail(Vector2(x-.45*side,28.43),Vector2(x-.45*side,32.84),true)
	yard.rail(Vector2(x-3.37*side,28.43),Vector2(x-3.37*side,32.91),true)
	yard.lamp(top+Vector3(side*.127,-1.28,2.71))
	yard.hire("porter-houston-1" if side<0 else "porter-baggers-1",
		"Alma Bee" if side<0 else "Gideon Nix",x,26.16,.06,
		"Take a number. You can hear the bids from here." if side<0 else "I can trade your wire before the weigh-in.",
		"" if side<0 else "parts","case")
	for i in range(7):
		var px := x-2.74+i*.827
		var h := rng.randf_range(.37,.78)
		box(px,3.82-h*.5,28.47,.805,h,.073,BOARDS[i%5] if i%2 else tint,"flaking")
	beam(top+Vector3(.87*side,.05,-1.),top+Vector3(.87*side,3.64,-1.),.145,IRON)
	wire(top+Vector3(.87*side,3.64,-1.),Vector3(side*14.18,9.07,20.),1.21)


func paving() -> void:
	# Reclaimed granite setts thin into bare dirt towards the chutes.
	for j in 178:
		var z := -39.4+j*.51
		var width := 6.92+sin(z*.61)*.68+sin(z*.24)*1.31
		var end := 44.72+.37*width
		var x := -width+rng.randf_range(-.62,.31)
		while x<width:
			var w := rng.randf_range(.514,1.137)
			var cx := x+.5*w
			x += w
			# Wheel paths lose stones as the tracks split into the open lot.
			var edge := z-end+1.32*sin(cx*1.721)+.291*cx
			var worn := minf(absf(cx-1.3),absf(cx+1.62))
			var trench := maxf(0.,1.-worn)*(smoothstep(34.,48.,z)+.28)
			if edge>rng.randf_range(-.71,1.36)-trench*2.6 or rng.randf()<.008:
				continue
			var p: Vector3 = yard.at(cx,z)
			var b := Basis(Vector3.UP,rng.randf_range(-.019,.019))*Basis(Vector3.RIGHT,.016*sin(z*.5+cx))
			var tint: String = ["81604a","715442","76533f","825f48","80644d","775a44","765841"][rng.randi()%7]
			var h := rng.randf_range(-.042,-.032)-.019*trench
			k.place("flaking",p+Vector3.UP*h,Vector3(w-.011,.121,.499),tint,b)
	for i in 39:
		var x := rng.randf_range(-6.74,6.74)
		var z := 46.39+1.11*sin(x*1.721)-.25*x+rng.randf_range(-.61,.74)
		var p: Vector3 = yard.at(x,z)
		var b := Basis(Vector3.UP,rng.randf_range(-.58,.55))*Basis(Vector3.RIGHT,.09*sin(x*2.21))
		k.place("flaking",p-Vector3.UP*.032,Vector3(rng.randf_range(.14,.48),.14,.29),"72523d",b)
		if i%6==0:
			yard.dust.gather(yard,x,z,1.68,47)
	for i: float in [-1.,1.]:
		for j in 19:
			var z := j*4.14-34.1
			var p: Vector3 = yard.at(4.2*i,z)
			k.place("steel",p+Vector3.UP*.037,Vector3(.076,.046,4.09),TAR)
			if j%2==0:
				yard.dust.gather(yard,i*rng.randf_range(4.19,7.55),z,2.74,33)
			for n in 3:
				var q: Vector3 = yard.at(i*rng.randf_range(4.1,8.71),z+.31*n)
				k.place("timber",q+Vector3.UP*.055,Vector3(.143,.038,rng.randf_range(.21,.76)),
					BOARDS[n],Basis(Vector3.UP,rng.randf_range(-PI,PI)))
