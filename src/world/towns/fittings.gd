extends RefCounted

# Metres relative to a replaceable sector slot. Only numeric placement data is
# assembled on the worker. Civic publishes the batches on the main thread.
const IRON := "58534b"
const BLACK := "252523"
const BLUE := "416f73"
const GLASS := "254047"
const RUST := "9e4f32"
const BONE := "d9c59d"
const SAND := "ad875f"
const STEEL := "958777"
const GOLD := "e7a34a"
const LAMP := "ffb253"
const RED := "b73924"
var k
var s: Vector3
var number: int
var rng := RandomNumberGenerator.new()


func start(kit,size: Vector3) -> void:
	k = kit
	s = size
	number = int(str(k.slot).get_slice("_",str(k.slot).count("_")))
	rng.seed = str(k.slot).hash()


func box(x: float,y: float,z: float,w: float,h: float,d: float,tint: String,style := "stone",axis := Basis.IDENTITY) -> void:
	k.place(style,Vector3(x,y,z),Vector3(w,h,d),tint,axis)


func beam(a: Vector3,b: Vector3,width: float,tint := IRON,style := "steel",depth := 0.) -> void:
	var length := a.distance_to(b)
	if length<.0001:
		return
	k.place(style,(a+b)*.5,Vector3(width,length,depth if depth>0 else width),tint,
		Basis(Quaternion(Vector3.UP,a.direction_to(b))))


func wire(a: Vector3,b: Vector3,droop: float,dia := .037,lights := false) -> void:
	var last := a
	for i in range(1,13):
		var t := float(i)/12.
		var p := a.lerp(b,t)-Vector3.UP*(4.*droop*t*(1.-t))
		beam(last,p,dia,BLACK,"stone")
		if lights and i<12:
			beam(p,p+Vector3.DOWN*.18,.06,IRON)
			k.place("beacon" if i%3 else "round",p+Vector3.DOWN*.26,Vector3(.135,.194,.135),LAMP)
		last = p


func label(at: Vector3,height: float,caption: String,ink := "ffe3a6",yaw := 0.) -> void:
	k.labels.append([at,height/80.,80,Color(ink),caption,yaw])


func gantry(a: Vector3,b: Vector3,rise: float,count: int,width := .12,tint := IRON) -> void:
	var up := Vector3.UP*rise
	beam(a,b,width,tint)
	beam(a+up,b+up,width,tint)
	for i in count:
		var p := a.lerp(b,float(i)/count)
		var q := a.lerp(b,float(i+1)/count)
		beam(p,p+up,width*.68,tint)
		beam(p+up*(i%2),q+up*((i+1)%2),width*.65,tint)
	beam(b,b+up,width*.68,tint)


func guard(a: Vector3,b: Vector3,bays: int,paint := RUST) -> void:
	for i in range(0,bays+1):
		var p := a.lerp(b,float(i)/bays)
		beam(p-Vector3.UP*.1,p+Vector3.UP*1.02,.083,paint)
	for h in [.51,1.02]:
		beam(a+Vector3.UP*h,b+Vector3.UP*h,.073,paint)


func cooler(at: Vector3,r: float) -> void:
	var p := at
	k.place("steel",p+Vector3.UP*.61*r,Vector3(2.25,1.3,1.95)*r,STEEL)
	k.place("steel",p+Vector3.UP*1.28*r,Vector3(2.36,.16,2.06)*r,BONE)
	k.place("patinated",p+Vector3.UP*1.45*r,Vector3(1.5,.23,1.5)*r,IRON)
	k.place("drum",p+Vector3.UP*1.58*r,Vector3(1.28,.04,1.28)*r,BLACK)
	for i in 6:
		k.place("steel",p+Vector3.UP*1.613*r,Vector3(1.3,.055,.12)*r,STEEL,Basis(Vector3.UP,i*PI/6.))
		k.place("stone",p+Vector3(0,.19+i*.16,1.)*r,Vector3(1.92,.088,.061)*r,BLACK)


func ladder(x: float,z: float,start_y: float,end_y: float) -> void:
	for side: float in [-.37,.37]:
		beam(Vector3(x+side,start_y,z),Vector3(x+side,end_y+.77,z),.076,IRON)
		beam(Vector3(x+side,end_y+.74,z),Vector3(x+side,end_y+.74,z-.59),.077,IRON)
	for i in ceili((end_y-start_y)/.35):
		box(x,start_y+i*.35,z,.79,.054,.076,STEEL,"steel")


func shutter(p: Vector3,w: float,h: float,paint: String,lift := .1) -> void:
	k.place("stone",p+Vector3.UP*h*.5,Vector3(w,h,.16),BLACK)
	var courses := maxi(2,int((h-lift)/.32))
	var pitch := (h-lift)/courses
	for j in courses:
		var q := p+Vector3(0,lift+(j+.5)*pitch,.138)
		k.place("steel",q,Vector3(w-.18,pitch*.95,.14),paint)
		if j%4==1:
			k.place("steel",q+Vector3.BACK*.08,Vector3(w-.1,.046,.083),IRON)
	for side: int in [-1,1]:
		k.place("steel",p+Vector3(side*w*.5,h*.5,.145),Vector3(.23,h,.39),IRON)
		k.place("steel",p+Vector3(side*(w*.5+.34),.53,.56),Vector3(.2,1.34,.21),GOLD)
	k.place("steel",p+Vector3(0,h+.15,.24),Vector3(w+.87,.32,.7),BONE)
	k.place("lamp",p+Vector3(0,h+.06,.61),Vector3(1.34,.093,.075),LAMP)
