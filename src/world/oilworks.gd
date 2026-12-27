extends RefCounted

# All geometry is batched per recoverable object. The original save keys,
# collision hulls, mounting points and interaction verbs are unchanged.
const TYPES := ["refinery_tower","oil_tank","catwalk","flare_stack","pumpjack_rusted","pump_beam"]
const IRON := "352f2c"
const RUST := "914129"
const ZINC := "95877a"
const GOLD := "d59037"
const BONE := "ccc0a0"
const RED := "9b3324"
var kit
var rng := RandomNumberGenerator.new()


func part(pos: Vector3, size: Vector3, color: String, kind := "stone", axis := Basis.IDENTITY) -> void:
	kit.place(kind,pos,size,color,axis)


func post(p: Vector3, q: Vector3, r: float, tint := IRON, shape := "drum") -> void:
	var y := p.direction_to(q)
	var z := (Vector3.RIGHT if absf(y.z)>.96 else Vector3.BACK).cross(y).normalized()
	part((p+q)*.5,Vector3(r,p.distance_to(q),r),tint,shape,Basis(y.cross(z),y,z))


func rack(a: Vector3,b: Vector3,r: float,tint := RUST) -> void:
	post(a,b,r,tint,"stone")


func build(owner, kind: String, size: Vector3) -> void:
	kit = owner
	rng.seed = kit.slot.hash()
	match kind:
		"refinery_tower": column(size.y)
		"catwalk": gallery(size.x*.5)
		"oil_tank": tank()
		"flare_stack": stack(size.y)
		"pumpjack_rusted": derrick(int(kit.slot.right(2))+1)
		"pump_beam": horsehead(int(kit.slot.right(2)))


func column(height: float) -> void:
	var finish: String = [ZINC,"8c533c",BONE,"727773"][rng.randi()%4]
	var radius := rng.randf_range(1.56,2.23)
	part(Vector3.UP*.6,Vector3(7,3.2,7),"746b5f")
	post(Vector3.UP*1.2,Vector3.UP*(height-1.),radius*2.,finish)
	for y in [1.4,height-.9]:
		part(Vector3.UP*y,Vector3(2,1.36,2)*radius,finish,"round")
	for level in range(3,int(height)-2,3):
		post(Vector3.UP*level,Vector3.UP*(level+.14),radius*2.+.22,IRON)
		if (level-3)%9==0:
			platform(level,radius+1.24)
	for i in 8:
		var angle := i*TAU/8.
		var axis := Vector3(cos(angle),0,sin(angle))
		var at := axis*(radius+rng.randf_range(.36,.79))
		var top := (height-3.1)*rng.randf_range(.48,1.)
		var color: String = [RUST,IRON,ZINC,GOLD][rng.randi()%4]
		var width := rng.randf_range(.14,.43)
		post(at,at+Vector3.UP*top,width,color)
		post(at+Vector3.UP*top,axis*radius+Vector3.UP*top,width,color)
		for j in range(2,int(top),6):
			post(at+Vector3.UP*j,at+Vector3.UP*(j+.2),width+.11,IRON)
	for side in [-1.,1.]:
		post(Vector3(.35*side,0,3.15),Vector3(.35*side,height,3.15),.09)
	for j in int(height*2):
		var p := Vector3(0,j*.5,3.15)
		rack(p-Vector3.RIGHT*.36,p+Vector3.RIGHT*.36,.064,GOLD)
	post(Vector3.UP*(height-.6),Vector3.UP*(height+1.7),.64,IRON)
	part(Vector3.UP*(height+1.86),Vector3.ONE*.34,"fc4a18","beacon")


func platform(y: float, radius: float) -> void:
	post(Vector3.UP*y,Vector3.UP*(y+.22),radius*2.,IRON)
	for i in 12:
		var p := Vector3(sin(i*TAU/12.),0,cos(i*TAU/12.))*radius+Vector3.UP*y
		var q := p.rotated(Vector3.UP,TAU/12.)
		rack(p,p+Vector3.UP*1.25,.081,GOLD)
		for h in [.72,1.25]:
			rack(p+Vector3.UP*h,q+Vector3.UP*h,.067,GOLD)


func stack(h: float) -> void:
	post(Vector3.DOWN,Vector3.UP*h,1.27,IRON)
	for i in 9:
		var y := h*(i/9.)
		post(Vector3.UP*y,Vector3.UP*(y+4.5),1.35,BONE if i%2 else RED)
		for side in 4:
			var a := Vector3(1.4,y,1.4).rotated(Vector3.UP,side*PI*.5)
			var b := a.rotated(Vector3.UP,PI*.5)
			rack(a,a+Vector3.UP*4.84,.17,IRON)
			rack(a,b+Vector3.UP*4.84,.12)
			rack(a,b,.15,IRON)
	platform(h-4.,1.9)
	post(Vector3.UP*(h-.12),Vector3.UP*(h+.45),1.57,"ff6a14","beacon")


func gallery(extent: float) -> void:
	part(Vector3.UP*.4,Vector3(extent*2,.8,4),IRON)
	for side in [-1.,1.]:
		var v := Vector3(0,0,side*1.94)
		for y in [1.31,1.93]:
			rack(v+Vector3(-extent,y,0),v+Vector3(extent,y,0),.11,GOLD)
		for j in range(-int(extent),int(extent)+1,3):
			var at := v+Vector3.RIGHT*j
			rack(at,at+Vector3.UP*1.93,.1,GOLD)
			if j%12==0:
				rack(at-Vector3.UP*16,at,.42,IRON)
				for d in [-1.,1.]:
					rack(at-Vector3.UP*4,at+Vector3.RIGHT*d*3,.27)
		post(Vector3(-extent,-.61,side),Vector3(extent,-.61,side),.93,RUST)


func tank() -> void:
	post(Vector3(0,1.65,-2.8),Vector3(0,1.65,2.8),2.62,BONE)
	for side in [-1.,1.]:
		var p := Vector3(0,1.65,side*2.7)
		part(p,Vector3(2.61,2.61,.94),RUST,"round")
		part(Vector3(0,.22,side*1.95),Vector3(2.9,1.,.55),IRON)
		post(p*.69+Vector3.UP*.51,p*.74+Vector3.UP*.43,2.71,IRON)
	post(Vector3.UP*2.91,Vector3.UP*3.22,.65,RUST)


func beam_angle(number: int) -> float:
	return sin(float(number)*2.11)*(.38 if number%7==0 else .21)


func derrick(head: int) -> void:
	var tilt := Basis(Vector3.BACK,beam_angle(head))
	var fulcrum := Vector3.UP*6.13
	part(Vector3(0,.12,0),Vector3(3.5,1.16,2.52),IRON)
	var coat: String = [RED,RUST,"516761","75664c"][rng.randi()%4]
	for s in [-1.,1.]:
		var top := Vector3(0,6,s*.56)
		for x in [-1.,1.]:
			rack(Vector3(x*1.52,.24,s*1.01),top,.29,IRON)
		for y in [1.,2.5,4.]:
			var x: float = 1.55-y*.24
			rack(Vector3(-x,y,s*(1.-y*.07)),Vector3(x,y,s*(1.-y*.07)),.16)
		post(Vector3(2.8,1.82,s*.37),Vector3(2.8,1.82,s*.92),2.16,coat,"patinated")
		var crank := Vector3(3.47,1.25,s*.82)
		rack(crank,fulcrum+tilt*Vector3(3.05,0.,s*.82),.18,ZINC)
		post(crank,crank+Vector3.BACK*s*.31,.36,IRON)
	part(Vector3(2.8,1.08,0),Vector3(2.1,2.,1.52),"665b46")
	var bridle := fulcrum-tilt.x*4.65
	var well := Vector3(-4.5,1.,0.)
	post(well,bridle,.16,ZINC)
	post(well-Vector3.UP*2.,well+Vector3.UP*.22,.44,IRON)
	post(well-Vector3.UP*.61,well-Vector3.UP*.39,.78,coat)
	if head%3==1:
		for i in range(-3,4):
			part(Vector3(.54*i,2.18,1.03),Vector3(.48,2.6,.14),coat,"steel")


func horsehead(number: int) -> void:
	var angle := beam_angle(number)
	var axis := Basis(Vector3.BACK,angle)
	var pivot := Vector3.UP*.13
	for y in [-.28,.28]:
		part(pivot+axis*Vector3(-.55,y,0),Vector3(8.4,.14,1.4),IRON,"stone",axis)
	var paint: String = [RUST,GOLD,"686256","71412d","46645f"][number%5]
	part(pivot-axis.x*.55,Vector3(8.3,.56,.69),paint,"steel",axis)
	for i in 7:
		var t := -.4+i*.11
		var offset := Vector3(-4.65*cos(t),4.65*sin(t),0)
		part(pivot+axis*offset,Vector3(.86,.61,1.22),GOLD if i==6 else RUST,"stone",axis*Basis(Vector3.BACK,-t))
		for side in [-1.,1.]:
			part(pivot+axis*offset+Vector3.BACK*side*.63,Vector3(.97,.61,.09),IRON,"stone",axis*Basis(Vector3.BACK,-t))
