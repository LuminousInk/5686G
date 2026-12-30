class_name BuildWorks
extends BuildDress

# Machines, heaps and landmarks that more than one building uses.

# Everything drawn so far as merged meshes, by [tier, course].
func meshes(id: String, faction: Dictionary) -> Dictionary:
	var made_of := {}
	for chunk in chunks:
		var spot := [chunk[1],chunk[2]]
		if not made_of.has(spot):
			made_of[spot] = ArrayMesh.new()
		BuildSite.add(made_of[spot],chunks[chunk],BuildSite.coat(chunk[0],id,faction))
	return made_of


# A pile: a mound with loose pieces lying over it.
func heap(x: float, z: float, w: float, h: float, d: float, count: int, fins: Array, under := "rust") -> void:
	ball(under,Vector3(x,0,z),Vector3(w,h*1.7,d),.12,8,13)
	for i in count:
		var a := roll(0,TAU)
		var out := sqrt(dice.randf())*.92
		var y := h*.85*sqrt(maxf(0,1-out*out))
		var at := Vector3(x+cos(a)*out*w*.5,y+.02,z+sin(a)*out*d*.5)
		var fin: String = fins[i%fins.size()]
		push(at.x,at.y,at.z,roll(0,360),roll(-28,28),roll(-28,28))
		match i%5:
			0: tube(fin,Vector3(-roll(.3,.7),0,0),Vector3(roll(.3,.7),0,0),roll(.03,.07),-1,7)
			1: sheet(fin,Vector3(-.3,0,.35),Vector3(roll(.4,.7),0,0),Vector3(0,0,-roll(.5,.9)))
			2: box(fin,0,-.04,0,roll(.3,.6),roll(.06,.24),roll(.2,.45))
			3: box(fin,0,0,0,roll(.7,1.2),.05,.09)
			4: rod(fin,0,-.03,0,roll(.1,.22),roll(.05,.2),-1,10)
		pop()
	solid(x,0,z,w*.7,h*.8,d*.7)


func star(x: float, y: float, z: float, r: float, fin := "brass") -> void:
	var points := []
	for i in 10:
		var a := PI*.5+TAU*i/10
		points.append(Vector3(x+cos(a)*r*(1.0 if i%2==0 else .42),y+sin(a)*r*(1.0 if i%2==0 else .42),z))
	for i in 10:
		leaf(fin,[Vector3(x,y,z+r*.12),points[i],points[(i+1)%10]])


# A wound coil on an insulator, with a ball that glows.
func coil(x: float, y: float, z: float, high: float, r := .22, tip := "cold") -> void:
	rod("dark",x,y,z,r*1.5,.14,-1,12)
	rod("iron",x,y+.14,z,r*.55,high-.14,-1,10)
	var count := int((high-.5)/.13)
	for i in count:
		rod("copper" if i%4 else "brass",x,y+.24+i*.13,z,r,.075,-1,12)
	rod("clay",x,y+high-.2,z,r*.8,.09,-1,12)
	ball(tip,Vector3(x,y+high+r*.7,z),Vector3.ONE*r*1.7,0,6,10)


# A dish looking out along +Z, tipped up, on its own post.
func dish(x: float, y: float, z: float, r: float, yaw := 0.0, tip := -35.0, fin := "white") -> void:
	rod("steel",x,y,z,.05,r*.9,-1,8)
	push(x,y+r*.9,z,yaw,tip)
	for ring in 3:
		var a := r*(ring/3.0)
		var b := r*((ring+1)/3.0)
		tube(fin,Vector3(0,0,a*a/r*.45),Vector3(0,0,b*b/r*.45),maxf(a,.02),b,16,false)
	for i in 3:
		var a := TAU*i/3
		tube("dark",Vector3(cos(a)*r*.8,sin(a)*r*.8,r*.3),Vector3(0,0,r*.75),.012,-1,4,false)
	ball("dark",Vector3(0,0,r*.75),Vector3.ONE*.12,0,5,8)
	pop()


# The upright of an arch along the wall's X, made of standing sheets cut to the curve.
func arch_wall(fin: String, w: float, high: float, holes := []) -> void:
	var count := roundi(w/.4)
	for i in count:
		var a := -w*.5+w*i/count
		var b := a+w/count
		var mid := (a+b)*.5
		var top := high*sqrt(maxf(0,1-pow(mid/(w*.5),2)))
		for row in pieces(w/count,top,holes.map(func(o): return [o[0]-mid,o[1],o[2]-mid,o[3]])):
			sheet(fin,Vector3(mid+row[0]-row[2]*.5-.01,row[1],0),Vector3(row[2]+.02,0,0),Vector3(0,row[3],0))
			solid(mid+row[0],row[1],0,row[2],row[3],.12)


# A suit frame hung for work: boots, greaves, chest and an empty helmet.
func suit(x: float, y: float, z: float, fin := "trim", parts := 3) -> void:
	push(x,y,z)
	for side: float in [-.19,.19]:
		box("iron",side,0,.05,.22,.16,.4)
		rod(fin,side,.14,0,.13,.42,.15)
		rod("dark",side,.56,0,.09,.12)
		rod(fin,side,.64,0,.15,.36,.17)
	box("dark",0,.95,0,.42,.16,.3)
	ball(fin,Vector3(0,1.38,0),Vector3(.74,.66,.56),0,7,12)
	if parts>1:
		for side: float in [-.5,.5]:
			ball(fin,Vector3(side,1.6,0),Vector3(.36,.34,.4),0,6,10)
			tube(fin,Vector3(side*1.05,1.5,0),Vector3(side*1.15,1.12,.05),.1,-1,8)
			tube(fin,Vector3(side*1.15,1.06,.05),Vector3(side*1.1,.76,.15),.12,.09,8)
	if parts>2:
		ball(fin,Vector3(0,1.86,.03),Vector3(.32,.36,.36),0,6,10)
		box("glow",0,1.86,.19,.2,.045,.04)
	pop()


# Diesel engine and alternator on a skid, along X.
func genset(x: float, z: float, fin := "ochre", yaw := 0.0, long := 2.6) -> void:
	push(x,0,z,yaw)
	for side: float in [-.4,.4]:
		box("dark",0,.05,side,long,.16,.12)
	box(fin,-long*.16,.21,0,long*.5,.75,.66)
	for i in 4:
		box("iron",-long*.36+i*long*.13,.96,0,long*.09,.16,.5)
		tube("rust",Vector3(-long*.36+i*long*.13,.85,.33),Vector3(-long*.36+i*long*.13,.8,.52),.05,-1,7)
	tube("rust",Vector3(-long*.42,.79,.54),Vector3(long*.06,.79,.54),.07,-1,8)
	tube("steel",Vector3(long*.12,.62,0),Vector3(long*.46,.62,0),.36,-1,14)
	for i in 5:
		tube("dark",Vector3(long*(.16+i*.06),.62,0),Vector3(long*(.17+i*.06),.62,0),.375,-1,14)
	box("dark",-long*.47,.25,0,.12,.85,.74)
	for i in 6:
		box("steel",-long*.47-.07,.32+i*.12,0,.02,.04,.66)
	solid(0,0,0,long,1.1,.95)
	pop()


# Rollers and a belt, climbing from one end to the other.
func conveyor(from: Vector3, to: Vector3, wide := .7, fin := "trim") -> void:
	var way := to-from
	var side := way.normalized().cross(Vector3.UP).normalized()*wide*.5
	beam("rubber",from,to,.05,wide-.08)
	for s: float in [-1.0,1.0]:
		beam(fin,from+side*s,to+side*s,.13,.05)
	var count := maxi(2,roundi(way.length()/.55))
	for i in count+1:
		var at := from+way*i/count
		tube("zinc",at-side+Vector3.DOWN*.06,at+side+Vector3.DOWN*.06,.05,-1,8)
		if i%3==0:
			for s: float in [-1.0,1.0]:
				beam("iron",at+side*s,Vector3(at.x,0,at.z)+side*s*1.15,.06)
	var mid := (from+to)*.5
	solids.append([pose*Transform3D(Basis(Vector3.UP,atan2(-way.z,way.x)),Vector3(mid.x,mid.y*.5,mid.z)),Vector3(Vector2(way.x,way.z).length(),mid.y,wide)])


# Beam on two posts with a trolley, chain and hook.
func gantry(x: float, z: float, w: float, high: float, fin := "trim", hang := 1.2, yaw := 0.0) -> void:
	push(x,0,z,yaw)
	for side: float in [-.5,.5]:
		box(fin,side*w,0,0,.2,high,.2)
		box("slab",side*w,0,0,.42,.12,.42)
		beam(fin,Vector3(side*w,high-.75,0),Vector3(side*(w-1.4),high-.05,0),.09)
		solid(side*w,0,0,.22,high,.22)
	for y: float in [0.0,.26]:
		box(fin,0,high+y,0,w+.5,.05,.24)
	box(fin,0,high+.03,0,w+.5,.25,.05)
	box("dark",w*.12,high-.2,0,.42,.24,.36)
	tube("iron",Vector3(w*.12,high-.2,0),Vector3(w*.12,high-hang,0),.022,-1,5,false)
	tube("iron",Vector3(w*.12,high-hang,0),Vector3(w*.12+.12,high-hang-.16,0),.03,-1,6)
	tube("iron",Vector3(w*.12+.12,high-hang-.16,0),Vector3(w*.12+.02,high-hang-.24,0),.03,-1,6)
	pop()


# Bars from floor to ceiling, for cages and cells.
func bars(w: float, h: float, step := .16) -> void:
	for i in roundi(w/step)+1:
		tube("iron",Vector3(-w*.5+i*step,0,0),Vector3(-w*.5+i*step,h,0),.014,-1,5,false)
	for y: float in [.05,h*.5,h-.05]:
		box("iron",0,y,0,w,.05,.03)
	solid(0,0,0,w,h,.08)


# Upright round tank with hoops, a manhole and a gauge.
func vessel(x: float, z: float, r: float, high: float, fin := "white", y := 0.0, hoop := "iron") -> void:
	rod(fin,x,y,z,r,high,-1,20)
	ball(fin,Vector3(x,y+high,z),Vector3(r*2,r*.5,r*2),0,6,20)
	for i in maxi(2,roundi(high/.8)+1):
		rod(hoop,x,y+.05+(high-.13)*i/maxi(1,roundi(high/.8)),z,r+.025,.06,-1,20)
	tube("glow",Vector3(x+r*.5,y+high*.2,z+r*.9),Vector3(x+r*.5,y+high*.75,z+r*.9),.02,-1,5)
	solid(x,y,z,r*1.75,high,r*1.75)


func chimney(x: float, z: float, w: float, high: float, fin := "brick") -> void:
	box(fin,x,0,z,w*1.25,high*.35,w*1.25)
	box(fin,x,high*.35,z,w,high*.65,w)
	box("slab",x,high*.35,z,w*1.32,.07,w*1.32)
	box(fin,x,high-.22,z,w*1.22,.22,w*1.22)
	box("soot",x,high,z,w*.7,.02,w*.7)
	solid(x,0,z,w*1.25,high,w*1.25)


func candle(x: float, y: float, z: float, high := .16) -> void:
	rod("bone",x,y,z,.028,high,.024,7)
	ball("glow",Vector3(x,y+high+.035,z),Vector3(.026,.06,.026),0,4,5)


func bell(x: float, y: float, z: float, r: float, fin := "brass") -> void:
	rod(fin,x,y-r*1.5,z,r,r*.35,r*.72,14)
	rod(fin,x,y-r*1.15,z,r*.72,r*.8,r*.5,14)
	ball(fin,Vector3(x,y-r*.35,z),Vector3(r,r*.6,r),0,5,12)
	ball("dark",Vector3(x,y-r*1.6,z),Vector3.ONE*r*.35,0,5,8)
	tube("tie",Vector3(x-r*1.3,y,z),Vector3(x+r*1.3,y,z),.05,-1,6)
