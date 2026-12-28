extends RefCounted

# Bolted assemblies sit on their own foundations. Power equipment shares the
# weathered steel, curved parts and lamps of the surrounding civic structures.
const Cast = preload("res://world/population/cast.gd")
const ASH := "393636"
const PAINT := "4e6760"
const RUST := "8a4124"


static func pump(s) -> void:
	var root: Vector3 = s.at(-2.41,-1.78)
	var outlet := root+Vector3(0,.48,0)
	s.beam(root+Vector3.UP*5.31,outlet,.284,s.PIPE,"drum")
	s.beam(outlet,outlet+Vector3(1.07,0,0),.28,s.PIPE,"drum")
	for h: float in [.58,1.11,1.34,3.7,3.89,4.83]:
		s.part("drum",root+Vector3.UP*h,Vector3(.38,.105,.38),ASH)
	var end := outlet+Vector3(1.06,0,0)
	s.part("steel",end,Vector3(.58,.48,.58),PAINT,Basis.IDENTITY,true)
	s.beam(end,end+Vector3.UP*.692,.089,s.IRON,"drum")
	var handle := end+Vector3.UP*.667
	s.beam(handle-Vector3.FORWARD*.41,handle+Vector3.FORWARD*.41,.082,RUST)
	s.beam(handle-Vector3.RIGHT*.37,handle+Vector3.RIGHT*.37,.082,RUST)
	s.piece("slabs_west",s.at(-7.68,.31)-Vector3.UP*.09,3.51,.29)
	s.rubble(-6.66,-4.63,2.43,9)
	s.dust.gather(s,-4.46,3.6,2.79,64)
	s.dust.gather(s,5.51,-3.81,2.3,47)


static func regulator(s,x: float,z: float,yaw: float) -> void:
	var g: Vector3 = s.at(x,z)
	var b := Basis(Vector3.UP,yaw)
	s.part("stone",g+Vector3.UP*.033,Vector3(3.142,.456,2.68),"6a6054",b,true)
	s.part("steel",g+Vector3.UP*1.23,Vector3(2.37,1.95,1.93),PAINT,b,true)
	for i in 12:
		var fin := Vector3((i-5.5)*.182,1.103,1.046)
		s.part("steel",g+b*fin,Vector3(.057,1.492,.248),ASH,b)
	for h: float in [.288,1.92,2.196]:
		s.part("steel",g+Vector3.UP*h,Vector3(2.59,.104,2.11),s.IRON,b)
	for col in 3:
		var pin := g+b*Vector3((col-1)*.826,2.26,-.026)
		if not Cast.place(s.body,"coil",pin,yaw,1.26,167.):
			s.part("drum",pin+Vector3.UP*.41,Vector3(.153,.92,.153),s.CREAM)
		s.wire(pin+Vector3.UP*.951,g+b*Vector3(.65*col-1.,6.48,-2.5),1.29,.039)
	s.plank_sign(g+b*Vector3(0,1.41,1.231),"13   KV",1.31,RUST,yaw,.47)
	var rod := g+b*Vector3(-.34,6.49,-2.51)
	s.beam(rod-Vector3.UP*6.84,rod,.127,s.PIPE)
	s.beam(rod-b.x*1.56,rod+b.x*1.56,.098,s.IRON)
	s.dust.gather(s,x,z,3.12,57)


static func winding(s) -> void:
	var g: Vector3 = s.at(3.82,-4.48)
	var b := Basis(Vector3.BACK,PI*.5)
	s.part("stone",g+Vector3.UP*.07,Vector3(6.36,.49,3.51),"716355",Basis.IDENTITY,true)
	for offset: float in [-2.38,-1.98,1.98,2.38]:
		s.part("steel",g+Vector3(offset,.759,0),Vector3(.3,1.01,2.18),ASH)
	var axis := g+Vector3.UP*1.595
	s.part("drum",axis,Vector3(2.32,5.44,2.32),PAINT,b,true)
	s.part("drum",axis,Vector3(.62,6.35,.62),s.PIPE,b)
	for i in 19:
		var end := i==0 or i==18 or i==2 or i==16
		var width := 2.752 if end else 2.445
		s.part("drum",axis+Vector3.RIGHT*(i-9)*.294,Vector3(width,.147,width),ASH if end else RUST,b)
	s.beam(g+Vector3(-1.98,2.22,0),g+Vector3(-1.98,4.24,0),.14,s.PIPE,"drum")
	s.beam(g+Vector3(2.18,2.28,0),g+Vector3(2.18,4.24,0),.14,s.PIPE,"drum")
	s.beam(g+Vector3(-2.04,4.21,0),g+Vector3(2.24,4.21,0),.128,s.PIPE,"drum")
	s.wire(g+Vector3(-1.94,4.13,0),g+Vector3(2.17,4.13,0),.61)
	s.lamp(g+Vector3(0,4.025,.19))
	s.rail(Vector2(.22,-2.33),Vector2(7.54,-2.33),true,.98)
	s.plank_sign(s.at(4.75,-2.24)+Vector3.UP*1.12,"ROTOR   04",2.61,PAINT,0.,.59)
	s.dust.gather(s,6.24,-2.12,3.64,52)


static func test_well(s) -> void:
	var foot: Vector3 = s.at(-2.22,-2.07)
	s.part("stone",foot+Vector3.UP*.062,Vector3(3.73,.55,3.72),"766b5e",Basis.IDENTITY,true)
	s.part("drum",foot+Vector3.UP*1.27,Vector3(2.68,2.01,2.68),RUST,Basis.IDENTITY,true)
	for y: float in [.4,1.06,2.31]:
		s.part("drum",foot+Vector3.UP*y,Vector3(2.88,.12,2.88),ASH)
	for i in 3:
		var b := Basis(Vector3.UP,i*TAU/3.)
		var a := foot+b*Vector3(1.73,.04,0)
		var upper := foot+b*Vector3(.65,5.73,0)
		s.beam(a,upper,.15,s.PIPE)
		s.beam(a,foot+(upper-foot).rotated(Vector3.UP,TAU/3.),.071,ASH)
		s.beam(foot+Vector3.UP*5.71,upper,.178,RUST)
	s.beam(foot+Vector3.UP*1.68,foot+Vector3.UP*5.86,.117,ASH,"drum")
	s.lamp(foot+Vector3.UP*6.1)
	s.dust.gather(s,-3.74,1.62,3.42,52)
