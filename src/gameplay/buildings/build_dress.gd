class_name BuildDress
extends BuildShell

# The things people put in and around a building.

func barrel(x: float, z: float, fin := "rust", y := 0.0) -> void:
	rod(fin,x,y,z,.29,.88,-1,14)
	for up: float in [.02,.3,.58,.85]:
		rod(fin,x,y+up,z,.305,.03,-1,14)
	solid(x,y,z,.5,.88,.5)


func crate(x: float, z: float, size := .7, y := 0.0, yaw := 0.0, fin := "wood") -> void:
	push(x,y,z,yaw)
	box(fin,0,.03,0,size-.05,size-.06,size-.05)
	for side: float in [-.5,.5]:
		for high: float in [0.0,size-.09]:
			box("pale",0,high,side*size,size,.09,.03)
			box("pale",side*size,high,0,.03,.09,size)
		for end: float in [-.5,.5]:
			box("pale",side*size,0,end*size,.05,size,.05)
	solid(0,0,0,size,size,size)
	pop()


func pallet(x: float, z: float, y := 0.0, yaw := 0.0) -> void:
	push(x,y,z,yaw)
	for i in 3:
		box("grey",0,0,(i-1)*.45,1.2,.09,.09)
	for i in 6:
		box("grey",-.52+i*.208,.09,0,.13,.025,1.0)
	pop()


func tyre(x: float, y: float, z: float, r := .42, flat := true, yaw := 0.0) -> void:
	push(x,y,z,yaw,0.0 if flat else 90.0)
	var fat := r*.55
	for i in 14:
		var a := TAU*i/14
		var b := TAU*(i+1)/14
		var m := r-fat*.4
		tube("rubber",Vector3(cos(a)*m,fat*.5,sin(a)*m),Vector3(cos(b)*m,fat*.5,sin(b)*m),fat*.46,-1,7,false)
	pop()


func tyres(x: float, z: float, count: int, r := .42) -> void:
	for i in count:
		tyre(x+roll(-.05,.05),i*r*.5,z+roll(-.05,.05),r)
	solid(x,0,z,r*1.7,count*r*.5,r*1.7)


func bottle(x: float, z: float, fin := "red", y := 0.0) -> void:
	rod(fin,x,y,z,.12,1.15,-1,10)
	rod(fin,x,y+1.15,z,.12,.12,.04,10)
	rod("brass",x,y+1.27,z,.035,.09,-1,6)


func sack(x: float, y: float, z: float, yaw := 0.0, fin := "sack") -> void:
	push(x,y,z,yaw)
	ball(fin,Vector3(0,.1,0),Vector3(.62,.22,.4),.05,5,9)
	pop()


# A wall of sandbags, bonded like brick.
func bags(x: float, z: float, w: float, rows: int, yaw := 0.0) -> void:
	push(x,0,z,yaw)
	for j in rows:
		var count := int(w/.56)
		for i in count:
			sack(-w*.5+.28+i*.56+.28*(j%2)*(1 if i<count-1 else 0),j*.17,roll(-.03,.03),roll(-8,8))
	solid(0,0,0,w,rows*.17,.42)
	pop()


func table(x: float, z: float, w := 1.6, d := .75, fin := "wood", yaw := 0.0, high := .82) -> void:
	push(x,0,z,yaw)
	var count := maxi(3,roundi(d/.18))
	for i in count:
		box(fin,0,high,-d*.5+d*(i+.5)/count,w,.045,d/count-.01)
	for sx: float in [-.5,.5]:
		for sz: float in [-.5,.5]:
			box(fin,sx*(w-.14),0,sz*(d-.14),.08,high,.08)
		box(fin,sx*(w-.14),.2,0,.06,.07,d-.2)
	solid(0,0,0,w,high,d)
	pop()


func seat(x: float, z: float, w := 1.6, yaw := 0.0) -> void:
	push(x,0,z,yaw)
	box("grey",0,.42,0,w,.05,.3)
	for side: float in [-.4,.4]:
		box("grey",side*w,0,0,.07,.42,.26)
	pop()


func bunk(x: float, z: float, yaw := 0.0, blanket := "main_cloth", floors := 2) -> void:
	push(x,0,z,yaw)
	for sx: float in [-.95,.95]:
		for sz: float in [-.4,.4]:
			box("iron",sx,0,sz,.05,.5+floors*.85,.05)
	for n in floors:
		var y := .4+n*.95
		box("iron",0,y,0,1.9,.05,.82)
		box("canvas",0,y+.05,0,1.86,.13,.78)
		box(blanket,.2,y+.11,0,1.4,.09,.82)
		box("canvas",-.75,y+.17,0,.3,.1,.55)
	solid(0,0,0,2,.4+floors*.8,.85)
	pop()


# Shelves with odd boxes and tins on them.
func shelves(x: float, z: float, w := 1.6, yaw := 0.0, floors := 3, fin := "wood", y := 0.0, stock := ["wood","rust","trim","canvas","dark"]) -> void:
	push(x,y,z,yaw)
	for side: float in [-.5,.5]:
		box(fin,side*w,0,0,.05,floors*.5+.12,.36)
	for n in floors:
		box(fin,0,.1+n*.5,0,w,.035,.38)
		var at := -w*.5+.14
		while at<w*.5-.14:
			var wide := roll(.1,.26)
			var tone: String = stock[dice.randi()%stock.size()]
			if dice.randf()<.35:
				rod(tone,at,.135+n*.5,roll(-.05,.05),wide*.4,roll(.14,.3),-1,8)
			elif dice.randf()<.85:
				box(tone,at,.135+n*.5,roll(-.05,.05),wide,roll(.12,.33),roll(.18,.3),roll(-9,9))
			at += wide+roll(.03,.12)
	solid(0,0,0,w,floors*.5,.38)
	pop()


# Pendant or bracket lamp. A real light only where the caller asks for one.
func lamp(x: float, y: float, z: float, tone := "glow", power := 0.0, reach := 6.0) -> void:
	rod("dark",x,y+.12,z,.17,.12,.04,10)
	ball(tone,Vector3(x,y+.09,z),Vector3(.13,.16,.13),0,5,8)
	if power>0:
		light(x,y-.1,z,{"glow":"ffc27a","cold":"d5e6ff","ember":"ff7a3a"}.get(tone,"ffd9a0"),power,reach)


# A cable that hangs.
func wire(from: Vector3, to: Vector3, sag := .3, r := .015, fin := "dark", bulbs := "") -> void:
	var steps := 10
	var last := from
	for i in range(1,steps+1):
		var t := float(i)/steps
		var next := from.lerp(to,t)+Vector3.DOWN*sag*4*t*(1-t)
		tube(fin,last,next,r,-1,4,false)
		if bulbs and i<steps:
			ball(bulbs,next+Vector3.DOWN*.07,Vector3(.09,.12,.09),0,4,6)
		last = next


func pipe(points: Array, r := .06, fin := "iron") -> void:
	for i in points.size()-1:
		tube(fin,points[i],points[i+1],r,-1,10)
		if i>0:
			ball(fin,points[i],Vector3.ONE*r*2.6,0,5,8)


func railing(from: Vector3, to: Vector3, fin := "wood", high := 1.0) -> void:
	var count := maxi(1,roundi(from.distance_to(to)/1.2))
	for i in count+1:
		var at := from.lerp(to,float(i)/count)
		beam(fin,at,at+Vector3.UP*high,.07)
	for up: float in [high,high*.5]:
		beam(fin,from+Vector3.UP*up,to+Vector3.UP*up,.06)


# Open treads climbing towards +X from the foot at the origin, with a rail on the +Z side.
func stairs(run: float, high: float, wide := .9, fin := "wood") -> void:
	var count := roundi(high/.2)
	for i in count:
		box(fin,run*(i+.5)/count,high*(i+1)/count-.045,0,run/count+.04,.045,wide)
	for side: float in [-.5,.5]:
		beam(fin,Vector3(0,0,side*wide),Vector3(run,high-.05,side*wide),.05,.2)
	railing(Vector3(.1,.1,wide*.5),Vector3(run,high,wide*.5),fin,.95)
	solids.append([pose*Transform3D(Basis(Vector3.BACK,atan2(high,run)),Vector3(run*.5,high*.5-.06,0)),Vector3(Vector2(run,high).length(),.1,wide)])


func ladder(x: float, y: float, z: float, high: float, yaw := 0.0, fin := "iron") -> void:
	push(x,y,z,yaw)
	for side: float in [-.21,.21]:
		box(fin,side,0,0,.045,high,.045)
	for i in int(high/.3):
		tube(fin,Vector3(-.21,.2+i*.3,0),Vector3(.21,.2+i*.3,0),.014,-1,6,false)
	pop()


# Four braced legs.
func tower(w: float, d: float, high: float, fin := "steel", leg := .1, lift := 1.6) -> void:
	var feet := [Vector3(-w*.5,0,-d*.5),Vector3(w*.5,0,-d*.5),Vector3(w*.5,0,d*.5),Vector3(-w*.5,0,d*.5)]
	var steps := maxi(1,roundi(high/lift))
	for i in 4:
		var a: Vector3 = feet[i]
		var b: Vector3 = feet[(i+1)%4]
		beam(fin,a,a+Vector3.UP*high,leg)
		solid(a.x,0,a.z,leg+.06,high,leg+.06)
		for n in steps:
			var low := Vector3.UP*high*n/steps
			var top := Vector3.UP*high*(n+1)/steps
			beam(fin,a+low,b+top,leg*.45)
			if n%2==0 or lift<1.5:
				beam(fin,b+low,a+top,leg*.45)
			beam(fin,a+top,b+top,leg*.6)


# Painted board on two battens: words, or the faction's mark, or both side by side.
func sign_board(x: float, y: float, z: float, w: float, h: float, text := "", art := false, back := "main", ink := "trim", yaw := 0.0) -> void:
	push(x,y,z,yaw)
	box(back,0,0,0,w,h,.05)
	for side: float in [-.5,.5]:
		box(ink,side*(w-.05),0,.012,.05,h,.05)
		box(ink,0,(side+.5)*(h-.05),.012,w,.05,.05)
	var shift := 0.0
	if art:
		var wide := minf((h-.14)*1.5,w-.14)
		mark(0.0 if not text else -w*.5+wide*.5+.09,h*.5,.032,wide)
		shift = (wide+.05)*.5 if text else 0.0
	if text:
		words(ink,text,shift,h*.5,.03,h*.5,0,w-.24-shift*2)
	pop()


# Shipping container, end doors on +X. Openings are cut in the long side facing +Z.
func container(fin: String, long := 6.06, holes := [], high := 2.59, open := 0.0, posts := true) -> void:
	var wide := 2.44
	box("grey",0,.12,0,long-.1,.05,wide-.1)
	for z: float in [-.5,.5]:
		for y: float in [0.0,high-.12]:
			box(fin,0,y,z*(wide-.12),long,.14,.12)
		for x: float in [-.5,.5]:
			box(fin,x*(long-.16),0,z*(wide-.16),.16,high,.16)
	for x: float in [-.5,.5]:
		for y: float in [0.0,high-.12]:
			box(fin,x*(long-.12),y,0,.12,.14,wide)
	for turn: float in [0.0,180.0]:
		push(0,.13,0,turn)
		push(0,0,wide*.5-.07)
		tin(fin,long-.3,high-.24,holes if turn==0 else [])
		pop()
		pop()
	push(-long*.5+.06,.13,0,-90)
	tin(fin,wide-.3,high-.24)
	pop()
	sheet(fin,Vector3(-long*.5+.05,high-.02,wide*.5-.05),Vector3(long-.1,0,0),Vector3(0,.001,-wide+.1))
	solid(0,high-.1,0,long,.1,wide)
	solid(0,0,0,long,.17,wide)
	for side: float in [-1.0,1.0]:
		push(long*.5-.05,.14,side*(wide*.5-.1),90+side*open)
		var way := side*1.12*.5
		box(fin,way,0,0,1.1,high-.28,.05)
		for bar: float in [.3,.7]:
			tube("zinc",Vector3(side*1.12*bar,.02,.05),Vector3(side*1.12*bar,high-.3,.05),.018,-1,6)
		if posts:
			solid(way,0,0,1.1,high-.3,.08)
		pop()


func plant(x: float, y: float, z: float, high := .4, fin := "leaf", blades := 6) -> void:
	for i in blades:
		var a := TAU*i/blades+roll(-.4,.4)
		var out := Vector3(cos(a),0,sin(a))
		var side := out.cross(Vector3.UP)*high*.17
		var root := Vector3(x,y,z)
		var mid := root+out*high*.28+Vector3.UP*high*roll(.55,.8)
		var tip := root+out*high*roll(.5,.75)+Vector3.UP*high*roll(.6,1.0)
		leaf(fin,[root,mid+side,tip,mid-side])


# A drooping awning on two poles, from the wall at the origin out to +Z.
func awning(fin: String, w: float, out: float, drop: float, legs := 0.0, other := "") -> void:
	var count := maxi(2,roundi(w/.5))
	for i in count:
		var a := -w*.5+w*i/count
		var b := -w*.5+w*(i+1)/count
		var tone := other if other and i%2 else fin
		leaf(tone,[Vector3(a,-drop,out),Vector3(b,-drop,out),Vector3(b,-drop*.62,out*.5),Vector3(a,-drop*.62,out*.5)])
		leaf(tone,[Vector3(a,-drop*.62,out*.5),Vector3(b,-drop*.62,out*.5),Vector3(b,0,0),Vector3(a,0,0)])
		leaf(tone,[Vector3(a,-drop-.18,out+.01),Vector3((a+b)*.5,-drop-.25,out+.01),Vector3(b,-drop-.18,out+.01),Vector3(b,-drop,out),Vector3(a,-drop,out)])
	if legs>0:
		for x: float in [-.5,.5]:
			beam("wood",Vector3(x*(w-.1),-legs,out),Vector3(x*(w-.1),-drop,out),.07)


func vent(x: float, y: float, z: float, r := .2, high := .6) -> void:
	rod("zinc",x,y,z,r*.7,high)
	ball("zinc",Vector3(x,y+high+r*.5,z),Vector3(r*2.2,r*1.7,r*2.2),0,6,12)


func stack_pipe(x: float, y: float, z: float, r: float, high: float, fin := "rust", stays := true) -> void:
	rod(fin,x,y,z,r,high,-1,14)
	rod(fin,x,y+high-.1,z,r*1.18,.08,-1,14)
	rod("soot",x,y+high,z,r*.86,.02,-1,14)
	if stays:
		for a: float in [.6,2.7,4.8]:
			tube("dark",Vector3(x,y+high*.8,z),Vector3(x+cos(a)*high*.35,y,z+sin(a)*high*.3),.008,-1,4,false)
