extends RefCounted

# Poseidon east transfer station. The spur remains open below the pipe rack.
const RED := "834130"
const GOLD := "c69646"
const IRON := "3b3432"
const BLUE := "406469"
const GREY := "968c79"
const PALE := "c8b897"
var rig
var art
var site
var rng := RandomNumberGenerator.new()


func build(works) -> void:
	rig = works
	art = rig.kit
	site = rig.layout
	rng.seed = 141196
	var skid: Vector3 = rig.foot(14.,-42.)
	var rack: Vector3 = rig.foot(-33.,-45.)
	relay(skid,rack)
	headers(skid)
	var frame := lattice(-62.,73.,30.,false)
	var cut := lattice(-146.,16.,16.4,true)
	rig.cable(frame,rig.foot(-47.,51.)+Vector3.UP*.28,6.34,.089)
	rig.cable(frame,rig.foot(-88.,57.)+Vector3.UP*.28,4.82,.078)
	rig.cable(cut,rig.foot(-134.,-17.)+Vector3.UP*.39,4.22,.103)
	for i in 3:
		var p: Vector3 = rig.foot(-104.+i*19.,-4.+sin(i*3.)*8.)
		rig.cistern(p,3.64+i*.93,6.9+i*1.74,i)
	var salvage := preload("res://world/salvage.gd").new()
	for i in 5:
		var p: Vector3 = rig.foot(6.9+i*5.81,-65.+sin(i*4.18)*6.)
		var v := Vector3.FORWARD.rotated(Vector3.UP,2.38*i+.51)
		var forward: Vector3 = rig.foot(p.x+v.x,p.z+v.z)-p
		salvage.add(site.root,p,forward.normalized(),[7,3,8,11,5][i])
	windbreak()


func relay(a: Vector3,b: Vector3) -> void:
	# Keep the low point of the crossing above the high shoulder, even
	# where the road has been cut into the old slopes.
	var level := maxf(maxf(a.y,b.y),rig.foot(-12.,-44.).y)+9.84
	a.z = -45.
	var east := Vector3(a.x,level,a.z)
	var west := Vector3(b.x,level,b.z)
	for x: float in [a.x,.5,b.x]:
		var p: Vector3 = rig.foot(x,-45.)
		var y := level-p.y
		for side: float in [-1.,1.]:
			var axis := p+Vector3(0.,0.,side*2.45)
			rig.bar(axis-Vector3.UP*2.,axis+Vector3.UP*(y+1.),.36,IRON)
			var brace := axis+Vector3.UP*(y-2.63)
			rig.bar(brace,brace+Vector3(0.,2.1,-side*2.31),.163,RED)
		var crossbar := Vector3(x,level-.63,-45.)
		rig.bar(crossbar-Vector3.BACK*2.89,crossbar+Vector3.BACK*2.89,.45,IRON)
	for i in 4:
		var offset := Vector3.BACK*(i*1.19-1.82)
		var pigment: String = [RED,GREY,GOLD,RED][i]
		var width := .76 if i!=1 else .48
		rig.bar(east+offset,west+offset,width,pigment,"patinated")
		for j in 12:
			var p := east.lerp(west,j/12.)+offset
			rig.bar(p,p+Vector3.LEFT*.24,width+.22,IRON,"patinated")
		for end: Vector3 in [east,west]:
			var p: Vector3 = end+offset
			rig.bar(p,p-Vector3.UP*5.,width,pigment,"patinated")
			rig.bar(p-Vector3.UP*5.,p+Vector3(0.,-5.,4.),width,pigment,"patinated")
	for i in 2:
		var direction := Vector3.BACK*(2.32-i*4.64)
		for j in 21:
			var p := east.lerp(west,j/21.)+direction-Vector3.UP*.54
			var q := east.lerp(west,(j+1)/21.)+direction-Vector3.UP*.54
			rig.bar(p,q,.19,IRON)
			rig.bar(p+Vector3.UP*1.61,q+Vector3.UP*1.61,.164,IRON)
			rig.bar(p+Vector3.UP*1.61*(j%2),q+Vector3.UP*1.61*(1-j%2),.144,RED)


func headers(p: Vector3) -> void:
	rig.base(p+Vector3.UP*.51,Vector3(9.4,2.7,11.65),GREY)
	for side: float in [-1.,1.]:
		var v := p+Vector3(2.24*side,1.84,.32)
		rig.bar(v,v+Vector3.UP*5.7,3.6,BLUE if side>0 else RED,"patinated")
		for height: float in [.47,3.68,5.23]:
			var u: Vector3 = v+Vector3.UP*height
			rig.bar(u,u+Vector3.UP*.24,3.83,PALE,"patinated")
		rig.bar(v+Vector3.UP*5.7,v+Vector3.UP*6.7,.72,GREY,"patinated")
		rig.bar(v+Vector3.UP*6.7,v+Vector3(0.,6.7,6.93),.72,RED,"patinated")
	rig.base(p+Vector3(0.,3.2,8.4),Vector3(11.4,8.2,5.1),RED,"steel")
	for j in 8:
		var window := p+Vector3(j*1.33-4.55,5.9,5.75)
		art.place("steel",window,Vector3(1.18,1.75,.161),"212529")
		art.place("steel",window-Vector3.UP*.096,Vector3(1.21,.061,.241),GREY)
	for j in 17:
		var q := p+Vector3(j*.84-6.56,7.62,8.27)
		var b := Basis(Vector3.RIGHT,-.17 if j in [13,14] else .086)
		art.place("steel",q,Vector3(.85,.15,7.98),GREY if j%5 else IRON,b)
		for k in range(-2,3):
			art.place("steel",q+b*Vector3(k*.165,.077,0.),Vector3(.061,.079,7.93),IRON,b)
	var mast := p+Vector3(2.,15.77,8.)
	rig.bar(mast-Vector3.UP*8.8,mast,.21,IRON)
	for j in 6:
		var hanger := mast-Vector3.UP*j*.68
		rig.bar(hanger-Vector3.BACK*1.3,hanger+Vector3.BACK*1.3,.073,RED)
	var anchor: Vector3 = rig.foot(-31.,-60.)+Vector3.UP*20.42
	rig.cable(mast,anchor,5.21,.099)
	uprights(mast)
	var signpost := p+Vector3(5.88,5.44,8.27)
	art.place("steel",signpost,Vector3(.26,2.76,4.34),BLUE)
	var signboard := Label3D.new()
	signboard.position = signpost+Vector3.RIGHT*.16
	signboard.rotation.y = PI*.5
	signboard.text = "P   /   03"
	signboard.font_size = 91
	signboard.pixel_size = .009
	signboard.visibility_range_end = 114.
	signboard.modulate = Color("f8d489")
	site.root.add_child(signboard)


func lattice(x: float,z: float,h: float,ruined: bool) -> Vector3:
	var p: Vector3 = rig.foot(x,z)
	var tilt := Vector3(-7.2,0.,-1.3) if ruined else Vector3.ZERO
	var top := p+Vector3.UP*h+tilt
	for i in 4:
		var turn := Basis(Vector3.UP,PI*i*.5)
		var start := turn*Vector3(1.,0.,1.)
		var end := turn*Vector3(-1.,0.,1.)
		for j in 9:
			var u := j/9.
			var v := (j+1)/9.
			var t := p.lerp(top,u)-Vector3.UP*.85
			var s := p.lerp(top,v)-Vector3.UP*.85
			var a := t+start*(4.2-u*3.08)
			var b := s+start*(4.2-v*3.08)
			rig.bar(a,b,.356,IRON)
			rig.bar(a,t+end*(4.2-u*3.08),.27,RED)
			if ruined and j>4 and rng.randf()<.48:
				continue
			rig.bar(a,s+end*(4.2-v*3.08),.134,GOLD)
			rig.bar(b,t+end*(4.2-u*3.08),.142,IRON)
		rig.base(p+start*4.2,Vector3(1.27,3.65,1.27),GREY)
	if not ruined:
		art.place("steel",top-Vector3.UP*.91,Vector3(5.86,.51,5.86),RED)
		for side: float in [-1.,1.]:
			rig.bar(top-Vector3.UP*1.1+Vector3.RIGHT*side,top+Vector3.UP*2.6+Vector3.RIGHT*side,.17,GREY)
		rig.bar(top+Vector3(-1.,2.4,0.),top+Vector3(1.,2.4,0.),.41,IRON)
		rig.bar(top+Vector3.UP*2.4,p,.11,IRON)
	return top


func windbreak() -> void:
	# A torn-up security screen between the transfer house and tankers.
	for i in 32:
		var z := -34.+i*1.41
		var p: Vector3 = rig.foot(25.+sin(i*.4)*.29,z)
		if i in [6,7,8,9,14,27]:
			continue
		var slant := rng.randf_range(-.24,.24)
		var turn := Basis(Vector3.BACK,.81 if i==15 else slant)
		var h := rng.randf_range(1.88,3.58)
		var center := p+turn.y*(h*.44)
		for j in range(-5,6):
			var b := turn*Basis(Vector3.UP,.34 if j%2 else -.34)
			art.place("steel",center+Vector3.BACK*j*.129,Vector3(.051,h,.145),RED if i%4 else GREY,b)
		if i%3==0:
			rig.bar(p-Vector3.UP*1.1,p+turn.y*3.57,.19,IRON)


func uprights(mast: Vector3) -> void:
	# The old ceramic insulators survive along the driveway. One pair
	# of lines sags to ground beyond the broken end pole.
	var prev := mast
	var footings := [Vector2(35.,-53.),Vector2(42.,-76.),Vector2(57.,-122.)]
	for i in footings.size():
		var footing: Vector2 = footings[i]
		var bot: Vector3 = rig.foot(footing.x,footing.y)
		var axis := Vector3(.081+.25*float(i==2),1.,-.042).normalized()
		var head := bot+axis*(10.7 if i!=2 else 4.37)
		rig.bar(bot-axis*1.68,head+axis*.54,.31,IRON,"patinated")
		var across := Vector3(2.34,-.13,.45)
		rig.bar(head-across,head+across,.22,IRON)
		for j in [-.92,0.,.92]:
			var v: Vector3 = across*j
			var top: Vector3 = head+v+axis*.38
			rig.bar(head+v,top,.141,GREY,"patinated")
			var start := prev
			if i:
				start += v+Vector3.UP*.38
			if i==2 and j!=0.:
				top = rig.foot(45.+j*2.,-98.)+Vector3.UP*.11
			rig.cable(start,top,1.9 if i<2 else 2.53,.054)
		if i==1:
			rig.bar(bot+axis*6.,bot+axis*7.5,.83,BLUE,"patinated")
		prev = head
